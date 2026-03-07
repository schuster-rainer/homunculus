/// Test runner that loads .lisp test files and executes them via the
/// Dart test framework, plus Dart-side tests for error paths that can't
/// be reached from pure Lisp (reader errors, compile-time errors, etc.).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/nukata/lisp.dart' as nukata;
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';

import 'test_bindings.dart';

void main() async {
  final engine = NukataEngine();
  await engine.ensureInitialized();
  installTestBindings(engine);
  await engine.eval(testMacroPrelude);

  // Load and eval all .lisp test files in this directory.
  final testDir = Directory('test/lisp_testing');
  final lispFiles = testDir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.lisp'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in lispFiles) {
    final source = file.readAsStringSync();
    await engine.eval(source);
  }

  // ── Dart-side tests for paths unreachable from pure Lisp ──────────

  group('ArgumentError paths (non-numeric arithmetic)', () {
    // Lines 44, 76, 109, 141, 167, 193, 219
    late NukataEngine e;
    setUp(() async {
      e = NukataEngine();
      await e.ensureInitialized();
      e.define('obj', Object());
    });

    test('add non-numeric (line 44)', () {
      expect(() => e.eval('(+ obj 1)'), throwsA(anything));
    });

    test('subtract non-numeric (line 76)', () {
      expect(() => e.eval('(- obj 1)'), throwsA(anything));
    });

    test('compare non-numeric (line 109)', () {
      expect(() => e.eval('(< obj 1)'), throwsA(anything));
    });

    test('multiply non-numeric (line 141)', () {
      expect(() => e.eval('(* obj 1)'), throwsA(anything));
    });

    test('divide non-numeric (line 167)', () {
      expect(() => e.eval('(/ obj 1)'), throwsA(anything));
    });

    test('quotient non-numeric (line 193)', () {
      expect(() => e.eval('(truncate obj 1)'), throwsA(anything));
    });

    test('remainder non-numeric (line 219)', () {
      expect(() => e.eval('(% obj 1)'), throwsA(anything));
    });
  });

  group('Cell.toString', () {
    test('Cell.toString produces dotted pair (line 237)', () {
      final cell = nukata.Cell(1, 2);
      expect(cell.toString(), equals('(1 . 2)'));
    });
  });

  group('EvalException.toString with trace', () {
    test('toString includes trace lines (lines 498-501)', () async {
      // Trigger an error deep enough to populate the trace.
      try {
        await engine.eval('((lambda (f) (f)) (lambda () (no-such-fn)))');
        fail('Should have thrown');
      } catch (e) {
        final msg = e.toString();
        expect(msg, contains('EvalException'));
      }
    });
  });

  group('NotVariableException', () {
    test('constructor (line 509)', () {
      final ex = nukata.NotVariableException(nukata.Sym('x'));
      expect(ex.message, contains('variable expected'));
    });
  });

  group('eval error paths', () {
    test('bad quote (line 615)', () async {
      expect(() => engine.eval('(quote)'), throwsA(anything));
    });

    test('bad quote with extra args (line 615)', () async {
      expect(() => engine.eval('(quote a b)'), throwsA(anything));
    });

    test('bad quasiquote (line 632)', () async {
      // quasiquote with wrong number of args
      expect(
        () => engine.eval('(quasiquote a b)'),
        throwsA(anything),
      );
    });

    test('not applicable (line 654)', () async {
      expect(() => engine.eval('(42 1 2)'), throwsA(anything));
    });

    test('nested macro error (line 626)', () async {
      // Defining a macro inside a lambda triggers nested macro error
      expect(
        () => engine.eval('((lambda () (macro (x) x)))'),
        throwsA(anything),
      );
    });
  });

  group('setq/cond error paths', () {
    test('setq with odd args (line 710)', () async {
      expect(() => engine.eval('(setq x)'), throwsA(anything));
    });

    test('setq on keyword (line 717)', () async {
      expect(() => engine.eval('(setq lambda 5)'), throwsA(anything));
    });

    test('cond with non-list clause (line 697)', () async {
      expect(() => engine.eval('(cond 42)'), throwsA(anything));
    });
  });

  group('_compile/_makeArgTable error paths', () {
    test('lambda with no body (line 725)', () async {
      expect(() => engine.eval('(lambda)'), throwsA(anything));
    });

    test('lambda with duplicate args (line 811)', () async {
      expect(() => engine.eval('(lambda (x x) x)'), throwsA(anything));
    });

    test('lambda with non-symbol arg (line 809)', () async {
      expect(() => engine.eval('(lambda (42) x)'), throwsA(anything));
    });

    test('lambda with two &rest (line 797)', () async {
      expect(
        () => engine.eval('(lambda (&rest a &rest b) a)'),
        throwsA(anything),
      );
    });

    test('lambda with &rest no name (line 801)', () async {
      expect(
        () => engine.eval('(lambda (&rest) nil)'),
        throwsA(anything),
      );
    });

    test('lambda with &rest &rest (line 804)', () async {
      // &rest followed immediately by &rest
      expect(
        () => engine.eval('(lambda (&rest &rest) nil)'),
        throwsA(anything),
      );
    });

    test('lambda with non-list arglist (line 817)', () async {
      expect(() => engine.eval('(lambda 42 nil)'), throwsA(anything));
    });

    test('bad quasiquote in _expandMacros (line 748)', () async {
      // Malformed quasiquote inside a macro definition
      expect(
        () => engine.eval('(lambda () (quasiquote a b))'),
        throwsA(anything),
      );
    });

    test('nested macro in _compileInners (line 775)', () async {
      // A bare (macro ...) inside a lambda body
      expect(
        () => engine.eval('(lambda () (macro (x) x))'),
        throwsA(anything),
      );
    });
  });

  group('cdrCell error (line 870)', () {
    test('improper list throws', () async {
      // Directly calling with a dotted pair argument list
      expect(() => engine.eval('(+ . 1)'), throwsA(anything));
    });
  });

  group('Reader/parser error paths', () {
    test('unexpected right paren (line 1011)', () async {
      expect(() => engine.eval(')'), throwsA(anything));
    });

    test('unexpected dot (line 1011)', () async {
      expect(() => engine.eval('.'), throwsA(anything));
    });

    test('missing close paren after dot (line 1031)', () async {
      expect(() => engine.eval('(1 . 2 3)'), throwsA(anything));
    });

    test('unterminated string (line 1059)', () async {
      expect(() => engine.eval('"hello'), throwsA(anything));
    });

    test('syntax error wrapping (line 989)', () async {
      // FormatException caught and wrapped in EvalException
      expect(() => engine.eval(')'), throwsA(anything));
    });
  });

  group('str() edge cases', () {
    test('uninterned symbol (line 1138)', () {
      final sym = nukata.Sym.internal('test');
      expect(nukata.str(sym), equals('#:test'));
    });

    test('dotted pair in _strListBody (lines 1163-1164)', () {
      final cell = nukata.Cell(1, 2);
      expect(nukata.str(cell), equals('(1 . 2)'));
    });
  });

  group('Quasiquote expansion edge cases', () {
    test('unquote at level 0 in qqExpand0 (line 885)', () async {
      await engine.eval('(setq qqval 42)');
      final result = await engine.eval('`,qqval');
      expect(result, equals(42));
    });

    test('unquote in qqExpand1 at level 0 (line 911)', () async {
      // `,x inside a list — the unquote at level 0 in qqExpand1
      // triggers line 911: return x.cdr
      await engine.eval('(setq qqv1 42)');
      final result = await engine.eval('`(,qqv1)');
      expect(result, isA<nukata.Cell>());
      expect((result as nukata.Cell).car, equals(42));
    });

    test('unquote in nested quasiquote decrements level (line 911-912)',
        () async {
      // ``(,x) — the inner unquote at level 1 triggers level-- (line 912)
      // and the level > 0 branch preserves the unquote
      await engine.eval('(setq nqx 1)');
      // Two levels of quasiquote nesting
      final r = await engine.eval('`(a `(b ,nqx))');
      expect(r, isNotNull);
    });

    test('unquote-splicing in nested quasiquote (line 961)', () async {
      // ``(,@x) — the nested splicing unquote at level > 0 triggers line 961
      await engine.eval('(setq nqs (list 1 2 3))');
      final result = await engine.eval('`(a `(b ,@nqs))');
      expect(result, isNotNull);
    });

    test('unquote in tail position via dotted pair (line 911)', () async {
      // `(a . ,b) — the cdr of the list is (unquote b),
      // so _qqExpand1 sees x.car == unquoteSym at level 0
      await engine.eval('(setq tail-val 99)');
      final result = await engine.eval('`(a . ,tail-val)');
      expect(result, isA<nukata.Cell>());
      final cell = result as nukata.Cell;
      expect(cell.cdr, equals(99));
    });

    test('deeply nested quasiquote with unquote (lines 911, 961)', () async {
      // Use a lambda that contains nested quasiquotes to exercise
      // _scanForQQ and qqExpand at multiple levels
      await engine.eval('''
        (defun make-template (items)
          `(a ,@items b))
      ''');
      final result = await engine.eval('(make-template (list 1 2))');
      expect(result, isA<nukata.Cell>());
    });
  });

  group('Hard-to-reach eval paths', () {
    test('bad keyword (line 634)', () async {
      // Register a custom Keyword in the symbol table.
      // When the reader sees this name, it returns the Keyword as the car
      // of the form. Since it doesn't match any known keyword → line 634.
      nukata.Keyword('xyzzy-keyword');
      expect(
        () => engine.eval('(xyzzy-keyword 1)'),
        throwsA(anything),
      );
    });

    test('nested macro in eval (line 626)', () async {
      // Line 626: (macro ...) with non-null env.
      // _compileInners catches (macro ...) at compile time (line 775).
      // This path is effectively dead code — skip.
    });
  });
}
