/// Tests for ast.dart — shared AST types extracted from evaluator.dart.
/// Verifies that all types, sentinel symbols, utility functions, and
/// arithmetic work correctly when imported from the new module.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/ast.dart';
import 'package:flutterlisp/engine/donjure/types.dart';

void main() {
  // ═══════════════════════════════════════════════════════════════════════
  // SourceLoc
  // ═══════════════════════════════════════════════════════════════════════
  group('SourceLoc', () {
    test('stores file and line', () {
      final loc = SourceLoc('foo.dnj', 42);
      expect(loc.file, 'foo.dnj');
      expect(loc.line, 42);
    });
    test('toString', () {
      expect(SourceLoc('bar.dnj', 7).toString(), 'bar.dnj:7');
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // Cell
  // ═══════════════════════════════════════════════════════════════════════
  group('Cell', () {
    test('stores car and cdr', () {
      final c = Cell(1, 2);
      expect(c.car, 1);
      expect(c.cdr, 2);
    });
    test('with SourceLoc', () {
      final loc = SourceLoc('test.dnj', 1);
      final c = Cell('a', null, loc);
      expect(c.loc, loc);
    });
    test('toString', () {
      expect(Cell(1, 2).toString(), '(1 . 2)');
    });
    test('length of proper list', () {
      final list = Cell(1, Cell(2, Cell(3, null)));
      expect(list.length, 3);
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // cdrCell, mapcar, foldl
  // ═══════════════════════════════════════════════════════════════════════
  group('Cell utilities', () {
    test('cdrCell returns cdr as Cell?', () {
      final list = Cell(1, Cell(2, null));
      expect(cdrCell(list), isA<Cell>());
      expect(cdrCell(list)!.car, 2);
      expect(cdrCell(cdrCell(list)!), isNull);
    });

    test('cdrCell throws on improper list', () {
      final dotted = Cell(1, 2);
      expect(() => cdrCell(dotted), throwsA(isA<EvalException>()));
    });

    test('mapcar transforms elements', () {
      final list = Cell(1, Cell(2, Cell(3, null)));
      final result = mapcar(list, (x) => (x as int) * 10);
      expect(result!.car, 10);
      expect(cdrCell(result)!.car, 20);
      expect(cdrCell(cdrCell(result)!)!.car, 30);
    });

    test('mapcar on null returns null', () {
      expect(mapcar(null, (x) => x), isNull);
    });

    test('foldl accumulates', () {
      final list = Cell(1, Cell(2, Cell(3, null)));
      expect(foldl(0, list, (acc, x) => acc + x), 6);
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // Sym and Keyword
  // ═══════════════════════════════════════════════════════════════════════
  group('Sym', () {
    test('interning returns same instance', () {
      final a = Sym('test-sym-1');
      final b = Sym('test-sym-1');
      expect(identical(a, b), isTrue);
    });
    test('isInterned', () {
      final s = Sym('test-interned');
      expect(s.isInterned, isTrue);
    });
    test('Sym.internal is not interned', () {
      final s = Sym.internal('not-interned');
      expect(s.isInterned, isFalse);
    });
    test('toString returns name', () {
      expect(Sym('hello').toString(), 'hello');
    });
  });

  group('Keyword (special form marker)', () {
    test('Keyword is a Sym', () {
      final k = Keyword('test-kw');
      expect(k, isA<Sym>());
    });
    test('factory returns interned keyword', () {
      final k = Keyword('test-kw-2');
      expect(Sym('test-kw-2'), same(k));
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // Sentinel symbols
  // ═══════════════════════════════════════════════════════════════════════
  group('Sentinel symbols', () {
    test('reader symbols are interned', () {
      expect(quoteSym.isInterned, isTrue);
      expect(backQuoteSym.isInterned, isTrue);
      expect(commaSym.isInterned, isTrue);
      expect(commaAtSym.isInterned, isTrue);
      expect(singleQuoteSym.isInterned, isTrue);
      expect(leftParenSym.isInterned, isTrue);
      expect(rightParenSym.isInterned, isTrue);
      expect(dotSym.isInterned, isTrue);
    });

    test('quasiquote symbols are interned', () {
      expect(unquoteSym.isInterned, isTrue);
      expect(unquoteSplicingSym.isInterned, isTrue);
      expect(quasiquoteSym.isInterned, isTrue);
      expect(appendSym.isInterned, isTrue);
      expect(consSym.isInterned, isTrue);
      expect(listSym.isInterned, isTrue);
      expect(restSym.isInterned, isTrue);
    });

    test('special form symbols are Keywords', () {
      expect(condSym, isA<Keyword>());
      expect(lambdaSym, isA<Keyword>());
      expect(macroSym, isA<Keyword>());
      expect(prognSym, isA<Keyword>());
      expect(quoteSym, isA<Keyword>());
      expect(setqSym, isA<Keyword>());
      expect(defSym, isA<Keyword>());
      expect(doSym, isA<Keyword>());
      expect(fnSym, isA<Keyword>());
      expect(letSym, isA<Keyword>());
      expect(loopSym, isA<Keyword>());
      expect(recurSym, isA<Keyword>());
      expect(trySym, isA<Keyword>());
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // Func hierarchy
  // ═══════════════════════════════════════════════════════════════════════
  group('Func hierarchy', () {
    test('BuiltInFunc basic properties', () {
      final f = BuiltInFunc('test', 2, (List a) => a[0]);
      expect(f.name, 'test');
      expect(f.arity, 2);
      expect(f.carity, 2);
      expect(f.hasRest, isFalse);
      expect(f.fixedArgs, 2);
    });

    test('BuiltInFunc with rest args', () {
      final f = BuiltInFunc('test-rest', -3, (List a) => a[0]);
      expect(f.arity, 3);
      expect(f.hasRest, isTrue);
      expect(f.fixedArgs, 2);
    });

    test('Lambda toString', () {
      final body = Cell(Sym('+'), Cell(1, Cell(2, null)));
      final l = Lambda(2, body);
      expect(l.toString(), contains('lambda'));
    });

    test('Macro make', () {
      final body = Cell(Sym('x'), null);
      final m = Macro.make(1, body, null);
      expect(m, isA<Macro>());
    });

    test('Closure.from creates from Lambda', () {
      final body = Cell(Sym('+'), null);
      final l = Lambda(1, body);
      final env = Cell([42], null);
      final c = Closure.from(l, env);
      expect(c.carity, 1);
      expect(c.env, same(env));
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // Arg
  // ═══════════════════════════════════════════════════════════════════════
  group('Arg', () {
    test('getValue from env', () {
      final env = Cell([10, 20, 30], null);
      final arg = Arg(0, 1, Sym('x'));
      expect(arg.getValue(env), 20);
    });

    test('setValue in env', () {
      final env = Cell([10, 20, 30], null);
      final arg = Arg(0, 1, Sym('x'));
      arg.setValue(99, env);
      expect(env.car[1], 99);
    });

    test('nested level access', () {
      final inner = Cell([100], Cell([200], null));
      final arg = Arg(1, 0, Sym('y'));
      expect(arg.getValue(inner), 200);
    });

    test('toString', () {
      expect(Arg(1, 2, Sym('z')).toString(), '#1:2:z');
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // Exceptions
  // ═══════════════════════════════════════════════════════════════════════
  group('Exceptions', () {
    test('EvalException message and trace', () {
      final e = EvalException('test error', 42);
      expect(e.message, contains('test error'));
      expect(e.message, contains('42'));
      expect(e.trace, isEmpty);
    });

    test('EvalException toString with trace', () {
      final e = EvalException('bad', 'x');
      e.trace.add('at foo:1');
      expect(e.toString(), contains('EvalException'));
      expect(e.toString(), contains('at foo:1'));
    });

    test('NotVariableException', () {
      final e = NotVariableException(42);
      expect(e.message, contains('variable expected'));
    });

    test('UserThrowException preserves value', () {
      final e = UserThrowException('boom');
      expect(e.thrownValue, 'boom');
      expect(e.message, contains('throw'));
    });

    test('UserThrowException with null', () {
      final e = UserThrowException(null);
      expect(e.thrownValue, isNull);
      expect(e.message, contains('nil'));
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // Arithmetic
  // ═══════════════════════════════════════════════════════════════════════
  group('Arithmetic', () {
    test('add int+int', () => expect(add(2, 3), 5));
    test('add int+double', () => expect(add(2, 3.5), 5.5));
    test('add double+int', () => expect(add(2.5, 3), 5.5));
    test('add BigInt+int', () {
      expect(add(BigInt.from(10), 5), 15);
    });
    test('subtract', () => expect(subtract(10, 3), 7));
    test('multiply', () => expect(multiply(4, 5), 20));
    test('divide', () => expect(divide(10, 4), 2.5));
    test('quotient', () => expect(quotient(10, 3), 3));
    test('remainder', () => expect(remainder(10, 3), 1));
    test('compare', () {
      expect(compare(1, 2), lessThan(0));
      expect(compare(2, 2), 0);
      expect(compare(3, 2), greaterThan(0));
    });
    test('isNumber', () {
      expect(isNumber(42), isTrue);
      expect(isNumber(3.14), isTrue);
      expect(isNumber(BigInt.from(99)), isTrue);
      expect(isNumber('hello'), isFalse);
    });
    test('normalize BigInt to int', () {
      expect(normalize(BigInt.from(42)), isA<int>());
      expect(normalize(BigInt.from(42)), 42);
    });
    test('tryParse int', () => expect(tryParse('42'), 42));
    test('tryParse double', () => expect(tryParse('3.14'), 3.14));
    test('tryParse invalid', () => expect(tryParse('abc'), isNull));
  });

  // ═══════════════════════════════════════════════════════════════════════
  // str function
  // ═══════════════════════════════════════════════════════════════════════
  group('str', () {
    test('nil', () => expect(str(null), 'nil'));
    test('true', () => expect(str(true), 't'));
    test('int', () => expect(str(42), '42'));
    test('string quoted', () => expect(str('hello'), '"hello"'));
    test('string unquoted', () => expect(str('hello', false), 'hello'));
    test('symbol', () => expect(str(Sym('foo')), 'foo'));
    test('uninterned symbol', () {
      expect(str(Sym.internal('gen__1')), contains('#:'));
    });
    test('list', () {
      final list = Cell(1, Cell(2, Cell(3, null)));
      expect(str(list), '(1 2 3)');
    });
    test('dotted pair', () {
      expect(str(Cell(1, 2)), '(1 . 2)');
    });
    test('quoted form', () {
      final quoted = Cell(quoteSym, Cell(Sym('x'), null));
      expect(str(quoted), "'x");
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // Quasiquote
  // ═══════════════════════════════════════════════════════════════════════
  group('qqQuote', () {
    test('quotes symbols', () {
      final result = qqQuote(Sym('x'));
      expect(result, isA<Cell>());
      expect((result as Cell).car, same(quoteSym));
    });
    test('quotes cells', () {
      final result = qqQuote(Cell(1, null));
      expect(result, isA<Cell>());
    });
    test('quotes DjVector', () {
      final result = qqQuote(DjVector([1, 2]));
      expect(result, isA<Cell>());
    });
    test('passes through numbers', () {
      expect(qqQuote(42), 42);
    });
    test('passes through strings', () {
      expect(qqQuote('hello'), 'hello');
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // run function
  // ═══════════════════════════════════════════════════════════════════════
  group('run', () {
    test('is exported from ast.dart', () {
      // Just verify the function is accessible
      expect(run, isA<Function>());
    });
  });
}
