import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';
import 'package:flutterlisp/persistence/session_store.dart';

void main() {
  late SessionStore store;
  late NukataEngine engine;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('flutterlisp_test_');
    store = SessionStore();
    await store.init(tempDir.path);
    engine = NukataEngine();
    await engine.ensureInitialized();
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  group('SessionStore', () {
    test('record and exportDefinitions skips transient expressions', () {
      store.record('(def! "x" 1)', kind: ExprKind.definition);
      store.record('(+ 1 2)', kind: ExprKind.expression);
      store.record('(scaffold :body (text "hi"))', kind: ExprKind.ui);

      final exported = store.exportDefinitions();
      expect(exported, contains('(def! "x" 1)'));
      expect(exported, contains('(scaffold :body (text "hi"))'));
      expect(exported, isNot(contains('(+ 1 2)')));
    });

    test('autoSave writes current.lisp', () async {
      store.record('(def! "counter" 0)', kind: ExprKind.definition);
      await store.autoSave();

      final file = File('${tempDir.path}/current.lisp');
      expect(await file.exists(), isTrue);
      final content = await file.readAsString();
      expect(content, contains('(def! "counter" 0)'));
    });

    test('saveAs creates named session file', () async {
      store.record('(defun square (x) (* x x))', kind: ExprKind.definition);
      final path = await store.saveAs('my-session');
      expect(path, contains('my-session.lisp'));
      expect(await File(path).exists(), isTrue);
    });

    test('listSaved returns saved session names', () async {
      store.record('(def! "x" 1)', kind: ExprKind.definition);
      await store.saveAs('session-a');
      await store.saveAs('session-b');

      final sessions = await store.listSaved();
      expect(sessions, containsAll(['session-a', 'session-b']));
    });

    test('replay evaluates expressions from file', () async {
      final file = File('${tempDir.path}/test.lisp');
      await file.writeAsString('(+ 10 20)');

      final results = await store.replay(file.path, engine);
      expect(results.length, equals(1));
      expect(results.first.succeeded, isTrue);
      expect(results.first.result, equals(30));
    });

    test('boot replays prelude then current', () async {
      await File('${tempDir.path}/prelude_user.lisp')
          .writeAsString('(defun double (x) (* x 2))');
      await File('${tempDir.path}/current.lisp')
          .writeAsString('(double 21)');

      final results = await store.boot(engine);
      expect(results.length, equals(2));
      expect(results.last.result, equals(42));
    });

    test('boot works with no files present', () async {
      final results = await store.boot(engine);
      expect(results, isEmpty);
    });

    test('saveToPrelude appends to prelude_user.lisp', () async {
      await store.saveToPrelude('(defun inc (x) (+ x 1))');
      await store.saveToPrelude('(defun dec (x) (- x 1))');

      final content =
          await File('${tempDir.path}/prelude_user.lisp').readAsString();
      expect(content, contains('(defun inc (x) (+ x 1))'));
      expect(content, contains('(defun dec (x) (- x 1))'));
    });

    test('clearHistory empties in-memory history', () {
      store.record('(def! "x" 1)', kind: ExprKind.definition);
      store.clearHistory();
      expect(store.exportDefinitions(), isEmpty);
    });

    test('replay nonexistent file returns empty', () async {
      final results = await store.replay('/nonexistent/file.lisp', engine);
      expect(results, isEmpty);
    });

    test('replay bad code records error', () async {
      final file = File('${tempDir.path}/bad.lisp');
      await file.writeAsString('(undefined-fn 1 2 3)');

      final results = await store.replay(file.path, engine);
      expect(results.length, 1);
      expect(results.first.succeeded, isFalse);
      expect(results.first.error, isNotNull);
    });

    test('ensureInit throws if not initialized', () {
      final uninit = SessionStore();
      expect(() => uninit.autoSave(), throwsA(isA<StateError>()));
    });

    test('listSaved on empty saved dir returns empty', () async {
      final sessions = await store.listSaved();
      expect(sessions, isEmpty);
    });
  });
}
