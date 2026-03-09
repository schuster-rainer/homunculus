/// Dart-API-level tests for NukataEngine.
///
/// Tests the Dart interface: initialization, defineFunction, define,
/// apply, getEnvironment, reset, and error handling that requires
/// Dart-side constructs. Pure Lisp language tests live in
/// test/lisp_testing/language_tests.lisp.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';

void main() {
  late NukataEngine engine;

  setUp(() async {
    engine = NukataEngine();
    await engine.ensureInitialized();
  });

  // ── Properties ──────────────────────────────────────────────────────

  group('NukataEngine properties', () {
    test('name returns "nukata"', () {
      expect(engine.name, equals('nukata'));
    });

    test('systemPromptFragment is non-empty', () {
      expect(engine.systemPromptFragment, isNotEmpty);
      expect(engine.systemPromptFragment, contains('Nukata Lisp'));
    });
  });

  // ── Initialization ──────────────────────────────────────────────────

  group('NukataEngine initialization', () {
    test('ensureInitialized is idempotent', () async {
      await engine.ensureInitialized();
      await engine.ensureInitialized();
      expect(await engine.eval('(+ 1 1)'), equals(2));
    });

    test('eval auto-initializes if not initialized', () async {
      final fresh = NukataEngine();
      final result = await fresh.eval('(+ 1 1)');
      expect(result, equals(2));
    });

    test('defineFunction throws if not initialized', () {
      final fresh = NukataEngine();
      expect(
        () => fresh.defineFunction('foo', (args) => null),
        throwsA(isA<StateError>()),
      );
    });

    test('define throws if not initialized', () {
      final fresh = NukataEngine();
      expect(
        () => fresh.define('foo', 1),
        throwsA(isA<StateError>()),
      );
    });

    test('getEnvironment throws if not initialized', () {
      final fresh = NukataEngine();
      expect(
        () => fresh.getEnvironment(),
        throwsA(isA<StateError>()),
      );
    });

    test('apply throws if not initialized', () {
      final fresh = NukataEngine();
      expect(
        () => fresh.apply('anything', []),
        throwsA(isA<StateError>()),
      );
    });
  });

  // ── LispEngine.defineFunction ──────────────────────────────────────

  group('defineFunction', () {
    test('zero args', () async {
      engine.defineFunction('get-42', (args) => 42);
      expect(await engine.eval('(get-42)'), equals(42));
    });

    test('single arg', () async {
      engine.defineFunction('double', (args) => (args[0] as int) * 2);
      expect(await engine.eval('(double 5)'), equals(10));
    });

    test('multiple args', () async {
      engine.defineFunction('sum3', (args) {
        return (args[0] as int) + (args[1] as int) + (args[2] as int);
      });
      expect(await engine.eval('(sum3 1 2 3)'), equals(6));
    });

    test('string args', () async {
      engine.defineFunction('greet', (args) => 'Hello, ${args[0]}!');
      expect(
        await engine.eval('(greet "World")'),
        equals('Hello, World!'),
      );
    });

    test('returns list consumed by Lisp', () async {
      engine.defineFunction('make-pair', (args) => [args[0], args[1]]);
      final result = await engine.eval('(make-pair 1 2)');
      expect(result, equals([1, 2]));
    });

    test('receives evaluated args', () async {
      engine.defineFunction('check', (args) => args[0]);
      expect(await engine.eval('(check (+ 1 2))'), equals(3));
    });

    test('can throw and propagate', () async {
      engine.defineFunction('fail', (args) => throw StateError('boom'));
      expect(
        () => engine.eval('(fail)'),
        throwsA(isA<Exception>()),
      );
    });

    test('can be called from Lisp-defined functions', () async {
      engine.defineFunction(
          'dart-add', (args) => (args[0] as int) + (args[1] as int));
      await engine.eval('(defun add-via-dart (a b) (dart-add a b))');
      expect(await engine.eval('(add-via-dart 10 20)'), equals(30));
    });

    test('overrides existing binding', () async {
      engine.defineFunction('my-fn', (args) => 1);
      expect(await engine.eval('(my-fn)'), equals(1));
      engine.defineFunction('my-fn', (args) => 2);
      expect(await engine.eval('(my-fn)'), equals(2));
    });
  });

  // ── LispEngine.define ──────────────────────────────────────────────

  group('define', () {
    test('integer value', () async {
      engine.define('my-int', 42);
      expect(await engine.eval('my-int'), equals(42));
    });

    test('string value', () async {
      engine.define('my-str', 'hello');
      expect(await engine.eval('my-str'), equals('hello'));
    });

    test('null value removes from globals', () async {
      engine.define('my-nil', 42);
      expect(await engine.eval('my-nil'), equals(42));
      engine.define('my-nil', null);
      expect(() => engine.eval('my-nil'), throwsA(isA<Exception>()));
    });

    test('overrides existing', () async {
      engine.define('x', 1);
      engine.define('x', 2);
      expect(await engine.eval('x'), equals(2));
    });

    test('Dart object', () async {
      engine.define('my-list', [1, 2, 3]);
      final result = await engine.eval('my-list');
      expect(result, equals([1, 2, 3]));
    });

    test('accessible from Lisp functions', () async {
      engine.define('base', 100);
      await engine.eval('(defun add-base (x) (+ base x))');
      expect(await engine.eval('(add-base 5)'), equals(105));
    });
  });

  // ── LispEngine.apply ──────────────────────────────────────────────

  group('apply (Dart → Lisp)', () {
    test('apply Lisp lambda', () async {
      final lambda = await engine.eval('(lambda (x) (* x x))');
      final result = engine.apply(lambda, [7]);
      expect(result, equals(49));
    });

    test('apply Lisp closure', () async {
      await engine.eval('(defun make-adder (n) (lambda (x) (+ x n)))');
      final add10 = await engine.eval('(make-adder 10)');
      expect(engine.apply(add10, [5]), equals(15));
    });

    test('apply with multiple args', () async {
      final fn = await engine.eval('(lambda (a b c) (+ a b c))');
      expect(engine.apply(fn, [1, 2, 3]), equals(6));
    });

    test('apply with zero args', () async {
      final fn = await engine.eval('(lambda () 42)');
      expect(engine.apply(fn, []), equals(42));
    });

    test('apply with string arg', () async {
      engine.defineFunction(
          'str-len', (args) => (args[0] as String).length);
      final fn = await engine.eval('(lambda (s) (str-len s))');
      expect(engine.apply(fn, ['hello']), equals(5));
    });

    test('apply with nil arg', () async {
      final fn = await engine.eval('(lambda (x) (null x))');
      expect(engine.apply(fn, [null]), isTrue);
    });
  });

  // ── LispEngine.getEnvironment ──────────────────────────────────────

  group('getEnvironment', () {
    test('includes builtins', () {
      final env = engine.getEnvironment();
      expect(env.containsKey('+'), isTrue);
      expect(env.containsKey('car'), isTrue);
      expect(env.containsKey('defun'), isTrue);
    });

    test('includes user-defined', () async {
      await engine.eval('(defun my-fn (x) x)');
      final env = engine.getEnvironment();
      expect(env.containsKey('my-fn'), isTrue);
    });

    test('includes setq values', () async {
      await engine.eval('(setq my-var 123)');
      final env = engine.getEnvironment();
      expect(env['my-var'], equals('123'));
    });

    test('includes define values', () {
      engine.define('dart-val', 'test');
      final env = engine.getEnvironment();
      expect(env['dart-val'], equals('"test"'));
    });
  });

  // ── LispEngine.reset ──────────────────────────────────────────────

  group('reset', () {
    test('clears user-defined globals', () async {
      await engine.eval('(setq foo 1)');
      engine.reset();
      await engine.ensureInitialized();
      expect(
        () => engine.eval('foo'),
        throwsA(isA<Exception>()),
      );
    });

    test('clears defineFunction bindings', () async {
      engine.defineFunction('my-fn', (args) => 99);
      engine.reset();
      await engine.ensureInitialized();
      expect(
        () => engine.eval('(my-fn)'),
        throwsA(isA<Exception>()),
      );
    });

    test('preserves prelude after re-init', () async {
      engine.reset();
      await engine.ensureInitialized();
      await engine.eval('(defun sq (x) (* x x))');
      expect(await engine.eval('(sq 4)'), equals(16));
    });

    test('multiple reset cycles', () async {
      for (int i = 0; i < 3; i++) {
        engine.reset();
        await engine.ensureInitialized();
        expect(await engine.eval('(+ 1 1)'), equals(2));
      }
    });
  });

  // ── Error Handling (Dart-side) ────────────────────────────────────

  group('error handling', () {
    test('undefined variable throws', () async {
      expect(
        () => engine.eval('undefined-var'),
        throwsA(isA<Exception>()),
      );
    });

    test('undefined function throws', () async {
      expect(
        () => engine.eval('(no-such-function 1)'),
        throwsA(isA<Exception>()),
      );
    });

    test('arity mismatch throws', () async {
      await engine.eval('(defun one-arg (x) x)');
      expect(
        () => engine.eval('(one-arg 1 2 3)'),
        throwsA(isA<Exception>()),
      );
    });

    test('car of non-list throws', () async {
      expect(
        () => engine.eval('(car 42)'),
        throwsA(isA<Exception>()),
      );
    });

    test('syntax error throws', () async {
      expect(
        () => engine.eval('(+ 1'),
        throwsA(anything),
      );
    });

    test('division by zero returns infinity', () async {
      final result = await engine.eval('(/ 1.0 0)');
      expect(result, isA<double>());
      expect((result as double).isInfinite, isTrue);
    });

    test('nested macro definition throws', () async {
      // Defining a macro inside a lambda (non-null env) triggers line 629
      expect(
        () => engine.eval('(lambda () (macro (x) x))'),
        throwsA(isA<Exception>()),
      );
    });
  });
}
