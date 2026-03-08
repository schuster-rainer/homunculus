import 'package:flutter_test/flutter_test.dart';

import 'package:flutterlisp/engine/donjure/engine.dart';

void main() {
  late DonjureEngine engine;

  setUp(() async {
    engine = DonjureEngine();
    await engine.ensureInitialized();
  });

  group('DonjureEngine basic (nukata compat)', () {
    test('arithmetic', () async {
      expect(await engine.eval('(+ 1 2)'), equals(3));
      expect(await engine.eval('(* 3 4)'), equals(12));
      expect(await engine.eval('(- 10 3)'), equals(7));
    });

    test('string', () async {
      expect(await engine.eval('"hello"'), equals('hello'));
    });

    test('defun and call', () async {
      await engine.eval('(defun square (x) (* x x))');
      expect(await engine.eval('(square 5)'), equals(25));
    });

    test('lambda', () async {
      expect(await engine.eval('((lambda (x) (* x x)) 7)'), equals(49));
    });

    test('setq and lookup', () async {
      await engine.eval('(setq foo 42)');
      expect(await engine.eval('foo'), equals(42));
    });

    test('list operations', () async {
      expect(await engine.eval('(car (list 1 2 3))'), equals(1));
    });

    test('conditional', () async {
      expect(await engine.eval('(if t 1 2)'), equals(1));
      expect(await engine.eval('(if nil 1 2)'), equals(2));
    });

    test('defineFunction from Dart', () async {
      engine.defineFunction('add-ten', (args) => (args[0] as int) + 10);
      expect(await engine.eval('(add-ten 5)'), equals(15));
    });

    test('name is donjure', () {
      expect(engine.name, equals('donjure'));
    });

    test('keywords are self-evaluating', () async {
      final result = await engine.eval(':foo');
      expect(result.toString(), equals(':foo'));
    });
  });
}
