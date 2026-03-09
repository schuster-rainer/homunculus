// Phase 2 bootstrap tests — verifies evaluator special forms work.
// These are the minimal Dart tests; the bulk of testing is in .dnj files.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/engine.dart';
import 'package:flutterlisp/engine/donjure/evaluator.dart' as dj;
import 'package:flutterlisp/engine/donjure/types.dart';

void main() {
  late DonjureEngine engine;

  setUp(() async {
    engine = DonjureEngine();
    await engine.ensureInitialized();
  });

  group('Clojure truthiness', () {
    test('nil is falsy', () async {
      expect(await engine.eval('(if nil "yes" "no")'), 'no');
    });

    test('false is falsy', () async {
      expect(await engine.eval('(if false "yes" "no")'), 'no');
    });

    test('0 is truthy', () async {
      expect(await engine.eval('(if 0 "yes" "no")'), 'yes');
    });

    test('empty string is truthy', () async {
      expect(await engine.eval('(if "" "yes" "no")'), 'yes');
    });

    test('empty vector is truthy', () async {
      expect(await engine.eval('(if [] "yes" "no")'), 'yes');
    });
  });

  group('def special form', () {
    test('binds value in globals', () async {
      expect(await engine.eval('(def x 42)'), 42);
      expect(await engine.eval('x'), 42);
    });

    test('binds expression result', () async {
      expect(await engine.eval('(def y (+ 1 2))'), 3);
      expect(await engine.eval('y'), 3);
    });

    test('rebinds existing name', () async {
      await engine.eval('(def z 1)');
      await engine.eval('(def z 2)');
      expect(await engine.eval('z'), 2);
    });
  });

  group('do special form', () {
    test('evaluates body in order, returns last', () async {
      await engine.eval('(def side-effect 0)');
      final result = await engine.eval(
        '(do (def side-effect 1) (def side-effect 2) (+ 10 20))',
      );
      expect(result, 30);
      expect(await engine.eval('side-effect'), 2);
    });

    test('empty do returns nil', () async {
      expect(await engine.eval('(do)'), null);
    });
  });

  group('fn special form', () {
    test('single arity with DjVector args', () async {
      final result = await engine.eval('((fn [x y] (+ x y)) 3 4)');
      expect(result, 7);
    });

    test('zero-arity fn', () async {
      final result = await engine.eval('((fn [] 42))');
      expect(result, 42);
    });

    test('fn with rest args', () async {
      // & rest captures remaining args
      await engine.eval('(def my-list (fn [& args] args))');
      final result = await engine.eval('(my-list 1 2 3)');
      // Rest args should be a list
      expect(result, isNotNull);
    });

    test('multi-arity fn', () async {
      await engine.eval('''
        (def add-multi (fn
          ([x] (+ x 10))
          ([x y] (+ x y))
          ([x y z] (+ x y z))))
      ''');
      expect(await engine.eval('(add-multi 5)'), 15);
      expect(await engine.eval('(add-multi 3 4)'), 7);
      expect(await engine.eval('(add-multi 1 2 3)'), 6);
    });

    test('def + fn = named function', () async {
      await engine.eval('(def double (fn [x] (* x 2)))');
      expect(await engine.eval('(double 21)'), 42);
    });
  });

  group('let special form', () {
    test('basic DjVector bindings', () async {
      expect(await engine.eval('(let [x 10] x)'), 10);
    });

    test('sequential binding', () async {
      expect(await engine.eval('(let [x 1 y (+ x 1)] y)'), 2);
    });

    test('multiple body forms', () async {
      final result = await engine.eval('(let [x 5] (def temp x) (+ x 1))');
      expect(result, 6);
    });

    test('nested let', () async {
      expect(
        await engine.eval('(let [x 1] (let [y (+ x 10)] y))'),
        11,
      );
    });

    test('let does not leak bindings', () async {
      await engine.eval('(let [secret 42] secret)');
      expect(
        () async => await engine.eval('secret'),
        throwsA(anything),
      );
    });
  });

  group('loop/recur', () {
    test('basic loop with recur', () async {
      final result = await engine.eval('''
        (loop [i 0 sum 0]
          (if (= i 5)
            sum
            (recur (+ i 1) (+ sum i))))
      ''');
      expect(result, 10); // 0+1+2+3+4
    });

    test('loop counts down', () async {
      final result = await engine.eval('''
        (loop [n 10]
          (if (= n 0)
            "done"
            (recur (- n 1))))
      ''');
      expect(result, 'done');
    });
  });

  group('callable dispatch', () {
    test('keyword as map lookup', () async {
      // (:key {:key "value"}) => "value"
      final result = await engine.eval('(:name {:name "Alice" :age 30})');
      expect(result, 'Alice');
    });

    test('keyword with default', () async {
      final result = await engine.eval('(:missing {:name "Alice"} "default")');
      expect(result, 'default');
    });

    test('map as function', () async {
      final result = await engine.eval('({:a 1 :b 2} :a)');
      expect(result, 1);
    });

    test('vector as index lookup', () async {
      final result = await engine.eval('([10 20 30] 1)');
      expect(result, 20);
    });
  });

  group('Donjure types in eval', () {
    test('vector literal evaluates to DjVector', () async {
      final result = await engine.eval('[1 2 3]');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, 3);
    });

    test('map literal evaluates to DjHashMap', () async {
      final result = await engine.eval('{:a 1 :b 2}');
      expect(result, isA<DjHashMap>());
    });

    test('keyword evaluates to itself', () async {
      final result = await engine.eval(':foo');
      expect(result, isA<DjKeyword>());
      expect(result.toString(), ':foo');
    });
  });

  group('list-all-docs', () {
    test('returns vector and can be displayed', () async {
      final result = await engine.eval('(list-all-docs)');
      expect(result, isA<DjVector>());
      final display = '$result';
      expect(display, isNotEmpty);
      // Also test Lisp-level str/pr-str
      expect(await engine.eval('(str (list-all-docs))'), isA<String>());
      expect(await engine.eval('(pr-str (list-all-docs))'), isA<String>());
    });

    test('list-modules returns map and can be displayed', () async {
      final result = await engine.eval('(list-modules)');
      expect(result, isA<DjHashMap>());
      final display = '$result';
      expect(display, isNotEmpty);
    });

    test('every global function/macro has docs', () async {
      // Get all global names via dump
      final globals = await engine.eval('(dump)');
      // Get all doc registry keys
      final docKeys = await engine.eval('(keys (deref *doc-registry*))');

      // Build sets for comparison
      final globalSet = <String>{};
      var cell = globals;
      while (cell != null && cell is dj.Cell) {
        final name = cell.car.toString();
        globalSet.add(name);
        cell = cell.cdr;
      }

      final docSet = <String>{};
      if (docKeys is DjVector) {
        for (int i = 0; i < docKeys.length; i++) {
          docSet.add(docKeys[i].toString());
        }
      }

      // Skip only nukata-inherited globals (defined in evaluator.dart prelude)
      final skip = {
        // nukata built-in constants
        '*version*', 'true', 'false',
        // nukata Lisp primitives (car/cdr family, cons cells)
        'car', 'cdr', 'cons', 'caar', 'cadr', 'cdar', 'cddr',
        'caaar', 'caadr', 'cadar', 'caddr', 'cdaar', 'cdadr', 'cddar', 'cdddr',
        'consp', 'listp', 'null', 'list', 'length',
        'rplaca', 'rplacd', 'setcar', 'setcdr',
        'append', '_append', 'nconc', 'nreverse', '_nreverse',
        // nukata Lisp functions
        'eq', 'eql', 'equal', 'assq', 'mapcar', 'member', 'memq',
        'numberp', 'stringp',
        'prin1', 'princ', 'print', 'terpri',
        'mod', 'rem', '/=', 'truncate',
        // nukata macros/special forms
        'defun', 'defmacro', 'while', 'dolist', 'letrec', 'and', 'or',
      };
      final undocumented = globalSet.difference(docSet).difference(skip);

      if (undocumented.isNotEmpty) {
        fail('Undocumented globals: ${undocumented.toList()..sort()}');
      }
    });
  });
}
