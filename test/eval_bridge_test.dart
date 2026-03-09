import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutterlisp/engine/lisp_engine.dart';
import 'package:flutterlisp/eval_bridge.dart';
import 'package:flutterlisp/persistence/session_store.dart';

class MockLispEngine extends Mock implements LispEngine {}

class MockSessionStore extends Mock implements SessionStore {}

void main() {
  late MockLispEngine engine;
  late EvalBridge bridge;

  setUpAll(() {
    registerFallbackValue(MockLispEngine());
    registerFallbackValue(ExprKind.expression);
  });

  setUp(() {
    engine = MockLispEngine();
    bridge = EvalBridge(engine);
  });

  group('EvalEntry', () {
    test('isWidget true for widget result', () {
      final entry = EvalEntry('(text "hi")', result: const SizedBox());
      expect(entry.isWidget, true);
      expect(entry.isError, false);
      expect(entry.displayResult, startsWith('Widget: SizedBox'));
    });

    test('isError true when error set', () {
      final entry = EvalEntry('bad', error: 'boom');
      expect(entry.isError, true);
      expect(entry.isWidget, false);
      expect(entry.displayResult, 'boom');
    });

    test('displayResult for plain value', () {
      final entry = EvalEntry('(+ 1 2)', result: 3);
      expect(entry.displayResult, '3');
    });

    test('default source is repl', () {
      final entry = EvalEntry('x');
      expect(entry.source, 'repl');
    });

    test('custom source', () {
      final entry = EvalEntry('x', source: 'mcp');
      expect(entry.source, 'mcp');
    });
  });

  group('EvalBridge.eval', () {
    test('success path adds to history and notifies', () async {
      when(() => engine.eval('(+ 1 2)')).thenAnswer((_) async => 3);

      var notified = false;
      bridge.addListener(() => notified = true);

      final entry = await bridge.eval('(+ 1 2)');
      expect(entry.result, 3);
      expect(entry.isError, false);
      expect(bridge.history.length, 1);
      expect(notified, true);
    });

    test('widget result sets currentWidget', () async {
      const widget = SizedBox();
      when(() => engine.eval('(text "hi")')).thenAnswer((_) async => widget);

      final entry = await bridge.eval('(text "hi")');
      expect(entry.isWidget, true);
      expect(bridge.currentWidget, widget);
      expect(bridge.lastError, isNull);
    });

    test('error path sets lastError', () async {
      when(() => engine.eval('bad')).thenThrow(Exception('parse error'));

      final entry = await bridge.eval('bad');
      expect(entry.isError, true);
      expect(entry.error, contains('parse error'));
      expect(bridge.lastError, contains('parse error'));
      expect(bridge.history.length, 1);
    });

    test('custom source propagated', () async {
      when(() => engine.eval('x')).thenAnswer((_) async => 42);

      final entry = await bridge.eval('x', source: 'mcp');
      expect(entry.source, 'mcp');
    });

    test('records to session store when attached', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => engine.eval('(def! x 1)')).thenAnswer((_) async => 1);

      await bridge.eval('(def! x 1)');
      verify(() => store.record('(def! x 1)', kind: ExprKind.definition))
          .called(1);
    });

    test('records defun as definition', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => engine.eval('(defun foo () 1)')).thenAnswer((_) async => null);

      await bridge.eval('(defun foo () 1)');
      verify(() => store.record('(defun foo () 1)', kind: ExprKind.definition))
          .called(1);
    });

    test('records setq as definition', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => engine.eval('(setq x 2)')).thenAnswer((_) async => 2);

      await bridge.eval('(setq x 2)');
      verify(() => store.record('(setq x 2)', kind: ExprKind.definition))
          .called(1);
    });

    test('records widget result as ui', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => engine.eval('(text "hi")'))
          .thenAnswer((_) async => const SizedBox());

      await bridge.eval('(text "hi")');
      verify(() => store.record('(text "hi")', kind: ExprKind.ui)).called(1);
    });

    test('records plain result as expression', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => engine.eval('(+ 1 2)')).thenAnswer((_) async => 3);

      await bridge.eval('(+ 1 2)');
      verify(() => store.record('(+ 1 2)', kind: ExprKind.expression))
          .called(1);
    });

    test('does not record on error', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => engine.eval('bad')).thenThrow(Exception('fail'));

      await bridge.eval('bad');
      verifyNever(() => store.record(any(), kind: any(named: 'kind')));
    });
  });

  group('EvalBridge.replayBoot', () {
    test('no store → does nothing', () async {
      await bridge.replayBoot();
      expect(bridge.history, isEmpty);
    });

    test('empty results → no notification', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => store.boot(engine)).thenAnswer((_) async => []);

      var notified = false;
      bridge.addListener(() => notified = true);

      await bridge.replayBoot();
      expect(bridge.history, isEmpty);
      expect(notified, false);
    });

    test('successful replay adds to history', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => store.boot(engine)).thenAnswer((_) async => [
            ReplayResult('(def! x 1)', 1, null),
          ]);

      var notified = false;
      bridge.addListener(() => notified = true);

      await bridge.replayBoot();
      expect(bridge.history.length, 1);
      expect(bridge.history.first.result, 1);
      expect(bridge.history.first.source, 'replay');
      expect(notified, true);
    });

    test('failed replay records error', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      when(() => store.boot(engine)).thenAnswer((_) async => [
            ReplayResult('bad', null, Exception('boom')),
          ]);

      await bridge.replayBoot();
      expect(bridge.history.length, 1);
      expect(bridge.history.first.isError, true);
    });

    test('widget replay sets currentWidget', () async {
      final store = MockSessionStore();
      bridge.attachStore(store);
      const widget = SizedBox();
      when(() => store.boot(engine)).thenAnswer((_) async => [
            ReplayResult('(text)', widget, null),
          ]);

      await bridge.replayBoot();
      expect(bridge.currentWidget, widget);
      expect(bridge.lastError, isNull);
    });
  });
}
