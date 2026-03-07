/// Lisp bindings that bridge to Dart's test framework.
///
/// Registers low-level functions (`dart-group`, `dart-test`, `dart-expect-eq`,
/// etc.) into a [NukataEngine], plus a Lisp macro prelude that wraps them
/// into ergonomic `(test-group ...)`, `(test-case ...)`, `(expect-eq ...)` forms.
///
/// Usage:
///   1. Create & initialize a NukataEngine.
///   2. Call [installTestBindings] to register the Dart-side functions.
///   3. Eval [testMacroPrelude] to install the Lisp-side macros.
///   4. Eval a .lisp test file — its `(test-group ...)` / `(test-case ...)`
///      calls register tests with the Dart test framework.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';

/// Installs low-level test-framework functions into [engine].
///
/// These are the "dart-*" primitives that the Lisp macros call:
///   - `(dart-group name thunk)`  → `group(name, () => engine.apply(thunk, []))`
///   - `(dart-test  name thunk)`  → `test(name, () => engine.apply(thunk, []))`
///   - `(expect-eq actual expected)` → `expect(actual, equals(expected))`
///   - `(expect-true value)`      → `expect(value, isNot(isNull))`
///   - `(expect-nil value)`       → `expect(value, isNull)`
///   - `(dart-expect-throws thunk)` → `expect(() => engine.apply(thunk, []), throwsA(anything))`
///   - `(expect-close-to actual expected delta)` → `expect(actual, closeTo(expected, delta))`
///   - `(expect-match actual pattern)` → `expect(actual.toString(), contains(pattern))`
void installTestBindings(NukataEngine engine) {
  // ── Structure ──────────────────────────────────────────────────────

  engine.defineFunction('dart-group', (args) {
    final name = args[0].toString();
    final thunk = args[1]; // Lisp closure
    group(name, () {
      engine.apply(thunk, []);
    });
    return true;
  });

  engine.defineFunction('dart-test', (args) {
    final name = args[0].toString();
    final thunk = args[1]; // Lisp closure
    test(name, () {
      engine.apply(thunk, []);
    });
    return true;
  });

  // ── Assertions ─────────────────────────────────────────────────────

  engine.defineFunction('expect-eq', (args) {
    expect(args[0], equals(args[1]));
    return true;
  });

  engine.defineFunction('expect-true', (args) {
    // In nukata, nil is null, t is true, everything else is truthy.
    expect(args[0], isNotNull);
    return true;
  });

  engine.defineFunction('expect-nil', (args) {
    expect(args[0], isNull);
    return true;
  });

  engine.defineFunction('dart-expect-throws', (args) {
    final thunk = args[0]; // Lisp closure
    expect(() => engine.apply(thunk, []), throwsA(anything));
    return true;
  });

  engine.defineFunction('expect-close-to', (args) {
    final actual = (args[0] as num).toDouble();
    final expected = (args[1] as num).toDouble();
    final delta = args.length > 2 ? (args[2] as num).toDouble() : 0.001;
    expect(actual, closeTo(expected, delta));
    return true;
  });

  engine.defineFunction('expect-match', (args) {
    final actual = args[0].toString();
    final pattern = args[1].toString();
    expect(actual, contains(pattern));
    return true;
  });

  engine.defineFunction('expect-type', (args) {
    final value = args[0];
    final typeName = args[1].toString();
    switch (typeName) {
      case 'int':
        expect(value, isA<int>());
      case 'double':
        expect(value, isA<double>());
      case 'string':
        expect(value, isA<String>());
      case 'bigint':
        expect(value, isA<BigInt>());
      case 'number':
        expect(value is num || value is BigInt, isTrue,
            reason: 'Expected a number, got ${value.runtimeType}');
      default:
        fail('Unknown type: $typeName');
    }
    return true;
  });
}

/// Lisp macro prelude that wraps the dart-* primitives into ergonomic forms.
///
/// After eval-ing this, the following macros are available:
///   (test-group "name" body...)  — wraps body in a lambda, calls dart-group
///   (test-case  "name" body...)  — wraps body in a lambda, calls dart-test
///   (expect-throws body...)      — wraps body in a lambda, calls dart-expect-throws
const String testMacroPrelude = r"""
(defmacro test-group (name &rest body)
  `(dart-group ,name (lambda () ,@body)))

(defmacro test-case (name &rest body)
  `(dart-test ,name (lambda () ,@body)))

(defmacro expect-throws (&rest body)
  `(dart-expect-throws (lambda () ,@body)))
""";
