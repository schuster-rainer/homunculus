// 100% branch coverage tests for Donjure engine.
// Covers error paths in core_primitives.dart, evaluator.dart,
// types.dart, engine.dart, and reader.dart.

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

  // ═══════════════════════════════════════════════════════════════════
  // core_primitives.dart — error paths
  // ═══════════════════════════════════════════════════════════════════

  group('core_primitives error paths', () {
    test('count on number throws', () async {
      expect(
        () => engine.eval('(count 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('empty? on number throws', () async {
      expect(
        () => engine.eval('(empty? 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('conj on number throws', () async {
      expect(
        () => engine.eval('(conj 42 1)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('conj on map with non-vector pair throws', () async {
      expect(
        () => engine.eval('(conj {:a 1} 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('first on number throws', () async {
      expect(
        () => engine.eval('(first 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('rest on number throws', () async {
      expect(
        () => engine.eval('(rest 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('next on number throws', () async {
      expect(
        () => engine.eval('(next 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('last on number throws', () async {
      expect(
        () => engine.eval('(last 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('nth out of bounds throws', () async {
      expect(
        () => engine.eval('(nth [1 2 3] 99)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('nth on number throws', () async {
      expect(
        () => engine.eval('(nth 42 0)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('nth negative index throws', () async {
      expect(
        () => engine.eval('(nth [1 2] -1)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('get on number throws', () async {
      expect(
        () => engine.eval('(get 42 :a)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('assoc on number throws', () async {
      expect(
        () => engine.eval('(assoc 42 :a 1)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('assoc odd args throws', () async {
      expect(
        () => engine.eval('(assoc {:a 1} :b)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('assoc on nil creates map', () async {
      final result = await engine.eval('(assoc nil :a 1)');
      expect(result, isA<DjHashMap>());
      expect((result as DjHashMap).get(DjKeyword('a')), 1);
    });

    test('assoc nil odd args throws', () async {
      expect(
        () => engine.eval('(assoc nil :a)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('assoc vector odd args throws', () async {
      expect(
        () => engine.eval('(assoc [1 2] 0)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('dissoc on number throws', () async {
      expect(
        () => engine.eval('(dissoc 42 :a)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('merge with non-map throws', () async {
      expect(
        () => engine.eval('(merge {:a 1} 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('keys on number throws', () async {
      expect(
        () => engine.eval('(keys 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('vals on number throws', () async {
      expect(
        () => engine.eval('(vals 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('contains? on number throws', () async {
      expect(
        () => engine.eval('(contains? 42 :a)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('disj on number throws', () async {
      expect(
        () => engine.eval('(disj 42 1)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('select-keys on number throws', () async {
      expect(
        () => engine.eval('(select-keys 42 [:a])'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('vec on number throws', () async {
      expect(
        () => engine.eval('(vec 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('set on number throws', () async {
      expect(
        () => engine.eval('(set 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('hash-map odd args throws', () async {
      expect(
        () => engine.eval('(hash-map :a 1 :b)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('deref on non-atom throws', () async {
      expect(
        () => engine.eval('(deref 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('reset! on non-atom throws', () async {
      expect(
        () => engine.eval('(reset! 42 1)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('swap! on non-atom throws', () async {
      expect(
        () => engine.eval('(swap! 42 inc)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('compare-and-set! on non-atom throws', () async {
      expect(
        () => engine.eval('(compare-and-set! 42 0 1)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('add-watch on non-atom throws', () async {
      expect(
        () => engine.eval('(add-watch 42 :key (fn [k a o n] nil))'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('remove-watch on non-atom throws', () async {
      expect(
        () => engine.eval('(remove-watch 42 :key)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('max with no args throws', () async {
      expect(
        () => engine.eval('(max)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('min with no args throws', () async {
      expect(
        () => engine.eval('(min)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('apply with no args throws', () async {
      expect(
        () => engine.eval('(apply)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('apply with non-sequential last arg throws', () async {
      expect(
        () => engine.eval('(apply + 1 2 3)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('apply with only fn (no args) throws', () async {
      expect(
        () => engine.eval('(apply +)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('reverse on number throws', () async {
      expect(
        () => engine.eval('(reverse 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('concat with non-sequence throws', () async {
      expect(
        () => engine.eval('(concat [1] 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('into unsupported target throws', () async {
      expect(
        () => engine.eval('(into 42 [1 2])'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('find on non-map throws', () async {
      expect(
        () => engine.eval('(find 42 :a)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('merge-with with non-map throws', () async {
      expect(
        () => engine.eval('(merge-with + {:a 1} 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('int on boolean throws', () async {
      expect(
        () => engine.eval('(int true)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('double on boolean throws', () async {
      expect(
        () => engine.eval('(double true)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('name on number throws', () async {
      expect(
        () => engine.eval('(name 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('keyword on number throws', () async {
      expect(
        () => engine.eval('(keyword 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('symbol on number throws', () async {
      expect(
        () => engine.eval('(symbol 42)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('throw throws', () async {
      expect(
        () => engine.eval('(throw "boom")'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('range with no args throws', () async {
      expect(
        () => engine.eval('(range)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('subs requires start index', () async {
      // subs is -2 arity, needs string + start
      expect(
        () => engine.eval('(subs "hello")'),
        throwsA(isA<dj.EvalException>()),
      );
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // core_primitives.dart — additional happy paths (Dart-level)
  // ═══════════════════════════════════════════════════════════════════

  group('core_primitives happy paths (Dart-level)', () {
    test('count on Cell (list)', () async {
      final result = await engine.eval('(count (list 1 2 3))');
      expect(result, 3);
    });

    test('empty? on Cell (list) is false', () async {
      final result = await engine.eval('(empty? (list 1))');
      expect(result, false);
    });

    test('conj onto Cell (list)', () async {
      final result = await engine.eval('(conj (list 1 2) 3)');
      expect(result, isA<dj.Cell>());
    });

    test('first/rest/next/last on Cell', () async {
      expect(await engine.eval('(first (list 1 2 3))'), 1);
      expect(await engine.eval('(rest (list 1 2 3))'), isNotNull);
      expect(await engine.eval('(next (list 1 2 3))'), isNotNull);
      expect(await engine.eval('(last (list 1 2 3))'), 3);
    });

    test('nth on Cell', () async {
      expect(await engine.eval('(nth (list 10 20 30) 1)'), 20);
    });

    test('nth on Cell out of bounds throws', () async {
      expect(
        () => engine.eval('(nth (list 1 2) 99)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('vec from Cell', () async {
      final result = await engine.eval('(vec (list 1 2 3))');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, 3);
    });

    test('set from Cell', () async {
      final result = await engine.eval('(set (list 1 2 2 3))');
      expect(result, isA<DjHashSet>());
    });

    test('reverse on Cell', () async {
      final result = await engine.eval('(reverse (list 1 2 3))');
      expect(result, isA<dj.Cell>());
    });

    test('concat with Cell', () async {
      final result = await engine.eval('(concat (list 1 2) [3 4])');
      expect(result, isA<DjVector>());
    });

    test('apply with Cell last arg', () async {
      final result = await engine.eval('(apply + (list 1 2 3))');
      expect(result, 6);
    });

    test('into from DjHashMap source', () async {
      final result = await engine.eval('(into [] {:a 1 :b 2})');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, 2);
    });

    test('into with nil target defaults to vector', () async {
      final result = await engine.eval('(into nil [1 2 3])');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, 3);
    });

    test('into DjHashMap target', () async {
      final result =
          await engine.eval('(into {:a 1} [[:b 2] [:c 3]])');
      expect(result, isA<DjHashMap>());
    });

    test('int from string', () async {
      expect(await engine.eval('(int "42")'), 42);
    });

    test('double from string', () async {
      expect(await engine.eval('(double "3.14")'), 3.14);
    });

    test('int from double', () async {
      expect(await engine.eval('(int 3.7)'), 3);
    });

    test('double from int', () async {
      expect(await engine.eval('(double 3)'), 3.0);
    });

    test('range with start end step', () async {
      final result = await engine.eval('(range 0 10 3)');
      expect(result, isA<DjVector>());
      final v = result as DjVector;
      expect(v[0], 0);
      expect(v[1], 3);
      expect(v[2], 6);
      expect(v[3], 9);
    });

    test('range with negative step', () async {
      final result = await engine.eval('(range 10 0 -3)');
      expect(result, isA<DjVector>());
      final v = result as DjVector;
      expect(v.length, 4); // 10, 7, 4, 1
    });

    test('name on string passthrough', () async {
      expect(await engine.eval('(name "foo")'), 'foo');
    });

    test('symbol on Sym passthrough', () async {
      final result = await engine.eval("(symbol 'foo)");
      expect(result, isA<dj.Sym>());
    });

    test('fn-args on closure', () async {
      final result =
          await engine.eval('(fn-args (fn [x y] nil))');
      expect(result, isA<DjVector>());
    });

    test('fn-args on non-fn returns empty vector', () async {
      final result = await engine.eval('(fn-args 42)');
      expect(result, isA<DjVector>());
      expect((result as DjVector).isEmpty, true);
    });

    test('syms-to-keywords on non-vector returns empty', () async {
      final result = await engine.eval('(syms-to-keywords 42)');
      expect(result, isA<DjVector>());
      expect((result as DjVector).isEmpty, true);
    });

    test('hash-set creates set', () async {
      final result = await engine.eval('(hash-set 1 2 3)');
      expect(result, isA<DjHashSet>());
      expect((result as DjHashSet).length, 3);
    });

    test('vector creates vector', () async {
      final result = await engine.eval('(vector 1 2 3)');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, 3);
    });

    test('repeatedly calls fn n times', () async {
      final result = await engine.eval('(repeatedly 3 (fn [] 42))');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, 3);
    });

    test('println returns nil', () async {
      expect(await engine.eval('(println "hello")'), null);
    });

    test('prn returns nil', () async {
      expect(await engine.eval('(prn "hello")'), null);
    });

    test('do-effects returns vector', () async {
      final result =
          await engine.eval('(do-effects {:type :test})');
      expect(result, isA<DjVector>());
    });

    test('swap! with extra args', () async {
      final result = await engine.eval('''
        (let [a (atom 10)]
          (swap! a + 5)
          @a)
      ''');
      expect(result, 15);
    });

    test('compare-and-set! success', () async {
      final result = await engine.eval('''
        (let [a (atom 1)]
          (compare-and-set! a 1 2))
      ''');
      expect(result, true);
    });

    test('compare-and-set! failure', () async {
      final result = await engine.eval('''
        (let [a (atom 1)]
          (compare-and-set! a 99 2))
      ''');
      expect(result, false);
    });

    test('find key not present', () async {
      expect(await engine.eval('(find {:a 1} :z)'), null);
    });

    test('find key present returns pair', () async {
      final result = await engine.eval('(find {:a 1} :a)');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, 2);
    });

    test('select-keys picks subset', () async {
      final result =
          await engine.eval('(select-keys {:a 1 :b 2 :c 3} [:a :c])');
      expect(result, isA<DjHashMap>());
      expect((result as DjHashMap).length, 2);
    });

    test('subs with start and end', () async {
      expect(await engine.eval('(subs "hello" 1 3)'), 'el');
    });

    test('str on nil returns empty', () async {
      expect(await engine.eval('(str nil)'), '');
    });

    test('str concatenates', () async {
      expect(await engine.eval('(str "a" "b" "c")'), 'abc');
    });

    test('pr-str with no args returns empty', () async {
      expect(await engine.eval('(pr-str)'), '');
    });

    test('pr-str with multiple args', () async {
      final result = await engine.eval('(pr-str 1 2 3)');
      expect(result, '1 2 3');
    });

    test('identity returns arg', () async {
      expect(await engine.eval('(identity 42)'), 42);
    });

    test('not on nil and false', () async {
      expect(await engine.eval('(not nil)'), true);
      expect(await engine.eval('(not false)'), true);
      expect(await engine.eval('(not 42)'), false);
    });

    test('repeat creates n copies', () async {
      final result = await engine.eval('(repeat 3 :x)');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, 3);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // evaluator.dart — special form error paths
  // ═══════════════════════════════════════════════════════════════════

  group('evaluator error paths', () {
    test('void variable throws', () async {
      expect(
        () => engine.eval('zzz-undefined-var'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('calling non-function throws', () async {
      expect(
        () => engine.eval('(42 1)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('undefined function throws', () async {
      expect(
        () => engine.eval('(zzz-undefined-fn 1)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('def with no args throws', () async {
      expect(
        () => engine.eval('(def)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('def with non-symbol name throws', () async {
      expect(
        () => engine.eval('(def 42 "val")'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('def with no value throws', () async {
      expect(
        () => engine.eval('(def x)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('fn with no args throws', () async {
      expect(
        () => engine.eval('(fn)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('let with no bindings throws', () async {
      expect(
        () => engine.eval('(let)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('let with odd bindings throws', () async {
      expect(
        () => engine.eval('(let [x] x)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('loop with no bindings throws', () async {
      expect(
        () => engine.eval('(loop)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('loop with odd bindings throws', () async {
      expect(
        () => engine.eval('(loop [x] x)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('multi-arity fn wrong arity throws', () async {
      await engine.eval('''
        (def multi-test (fn
          ([x] x)
          ([x y] (+ x y))))
      ''');
      expect(
        () => engine.eval('(multi-test 1 2 3)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('vector index lookup OOB throws', () async {
      // DjVector as callable: ([1 2 3] 99)
      expect(
        () => engine.eval('([1 2 3] 99)'),
        throwsA(anything),
      );
    });

    test('keyword lookup on nil returns nil/default', () async {
      expect(await engine.eval('(:a nil)'), null);
      expect(await engine.eval('(:a nil "default")'), 'default');
    });

    test('set literal evaluates elements', () async {
      final result = await engine.eval('#{(+ 1 2) (+ 3 4)}');
      expect(result, isA<DjHashSet>());
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // types.dart — untested branches
  // ═══════════════════════════════════════════════════════════════════

  group('types edge cases', () {
    test('DjVector assoc at length appends', () {
      final v = DjVector([1, 2, 3]);
      final v2 = v.assoc(3, 4);
      expect(v2.length, 4);
      expect(v2[3], 4);
    });

    test('DjVector assoc OOB throws', () {
      final v = DjVector([1, 2, 3]);
      expect(
        () => v.assoc(5, 4),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('DjVector assoc negative index throws', () {
      final v = DjVector([1, 2, 3]);
      expect(
        () => v.assoc(-1, 4),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('DjVector equality — identical', () {
      final v = DjVector([1, 2, 3]);
      expect(v == v, isTrue);
    });

    test('DjVector equality — non-DjVector', () {
      final v = DjVector([1, 2, 3]);
      // ignore: unrelated_type_equality_checks
      expect(v == Object(), isFalse);
    });

    test('DjVector equality — different lengths', () {
      final a = DjVector([1, 2]);
      final b = DjVector([1, 2, 3]);
      expect(a == b, isFalse);
    });

    test('DjVector equality — same elements', () {
      final a = DjVector([1, 2, 3]);
      final b = DjVector([1, 2, 3]);
      expect(a == b, isTrue);
    });

    test('DjVector equality — different elements', () {
      final a = DjVector([1, 2, 3]);
      final b = DjVector([1, 2, 4]);
      expect(a == b, isFalse);
    });

    test('DjVector hashCode', () {
      final a = DjVector([1, 2, 3]);
      final b = DjVector([1, 2, 3]);
      expect(a.hashCode, b.hashCode);
    });

    test('DjVector toString', () {
      expect(DjVector([1, 'hello', null]).toString(), '[1 "hello" nil]');
    });

    test('DjHashMap equality — identical', () {
      final m = DjHashMap({DjKeyword('a'): 1});
      expect(m == m, isTrue);
    });

    test('DjHashMap equality — non-DjHashMap', () {
      final m = DjHashMap({DjKeyword('a'): 1});
      // ignore: unrelated_type_equality_checks
      expect(m == Object(), isFalse);
    });

    test('DjHashMap equality — different lengths', () {
      final a = DjHashMap({DjKeyword('a'): 1});
      final b = DjHashMap({DjKeyword('a'): 1, DjKeyword('b'): 2});
      expect(a == b, isFalse);
    });

    test('DjHashMap equality — missing key', () {
      final a = DjHashMap({DjKeyword('a'): 1});
      final b = DjHashMap({DjKeyword('b'): 1});
      expect(a == b, isFalse);
    });

    test('DjHashMap equality — different value', () {
      final a = DjHashMap({DjKeyword('a'): 1});
      final b = DjHashMap({DjKeyword('a'): 2});
      expect(a == b, isFalse);
    });

    test('DjHashMap get with null value stored', () {
      final m = DjHashMap({DjKeyword('a'): null});
      expect(m.get(DjKeyword('a'), 'default'), null);
      expect(m.containsKey(DjKeyword('a')), true);
    });

    test('DjHashMap hashCode', () {
      final a = DjHashMap({DjKeyword('a'): 1});
      final b = DjHashMap({DjKeyword('a'): 1});
      expect(a.hashCode, b.hashCode);
    });

    test('DjHashMap toString', () {
      final m = DjHashMap({DjKeyword('a'): 1});
      expect(m.toString(), contains(':a'));
    });

    test('DjHashMap merge', () {
      final a = DjHashMap({DjKeyword('a'): 1});
      final b = DjHashMap({DjKeyword('b'): 2});
      final c = a.merge(b);
      expect(c.length, 2);
    });

    test('DjHashMap dissoc', () {
      final m = DjHashMap({DjKeyword('a'): 1, DjKeyword('b'): 2});
      final m2 = m.dissoc(DjKeyword('a'));
      expect(m2.length, 1);
      expect(m2.containsKey(DjKeyword('a')), false);
    });

    test('DjHashSet equality — identical', () {
      final s = DjHashSet({1, 2, 3});
      expect(s == s, isTrue);
    });

    test('DjHashSet equality — non-DjHashSet', () {
      final s = DjHashSet({1, 2, 3});
      // ignore: unrelated_type_equality_checks
      expect(s == Object(), isFalse);
    });

    test('DjHashSet equality — different lengths', () {
      final a = DjHashSet({1, 2});
      final b = DjHashSet({1, 2, 3});
      expect(a == b, isFalse);
    });

    test('DjHashSet equality — same elements', () {
      final a = DjHashSet({1, 2, 3});
      final b = DjHashSet({1, 2, 3});
      expect(a == b, isTrue);
    });

    test('DjHashSet hashCode', () {
      final a = DjHashSet({1, 2, 3});
      final b = DjHashSet({1, 2, 3});
      expect(a.hashCode, b.hashCode);
    });

    test('DjHashSet toString', () {
      final s = DjHashSet({1});
      expect(s.toString(), '#{1}');
    });

    test('DjHashSet disj', () {
      final s = DjHashSet({1, 2, 3});
      final s2 = s.disj(2);
      expect(s2.length, 2);
      expect(s2.contains(2), false);
    });

    test('DjAtom toString', () {
      final a = DjAtom(42);
      expect(a.toString(), contains('42'));
    });

    test('DjAtom watch notification', () {
      final atom = DjAtom(0);
      Object? watchedOld, watchedNew;
      atom.addWatch(DjKeyword('test'), (key, a, old, newVal) {
        watchedOld = old;
        watchedNew = newVal;
      });
      atom.reset(42);
      expect(watchedOld, 0);
      expect(watchedNew, 42);
    });

    test('DjAtom removeWatch stops notification', () {
      final atom = DjAtom(0);
      int called = 0;
      atom.addWatch(DjKeyword('test'), (key, a, old, newVal) {
        called++;
      });
      atom.reset(1); // called = 1
      atom.removeWatch(DjKeyword('test'));
      atom.reset(2); // should NOT increment
      expect(called, 1);
    });

    test('DjAtom compareAndSet', () {
      final atom = DjAtom(1);
      expect(atom.compareAndSet(1, 2), true);
      expect(atom.value, 2);
      expect(atom.compareAndSet(1, 3), false); // expected doesn't match
      expect(atom.value, 2);
    });

    test('MultiFn toString', () {
      final mf = MultiFn('test');
      expect(mf.toString(), contains('test'));
    });

    test('MultiFn no matching arity throws', () {
      final mf = MultiFn('test');
      expect(
        () => mf.resolve(5),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('RecurSignal stores args', () {
      final rs = RecurSignal([1, 2, 3]);
      expect(rs.args, [1, 2, 3]);
    });

    test('DjKeyword qualifiedName', () {
      final simple = DjKeyword('foo');
      expect(simple.qualifiedName, 'foo');
      final ns = DjKeyword('ns/name');
      expect(ns.qualifiedName, 'ns/name');
    });

    test('_printValue branches', () {
      // Test via toString on various types
      expect(DjVector([true, false, null, 'hi']).toString(),
          '[true false nil "hi"]');
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // engine.dart — DonjureEngine methods
  // ═══════════════════════════════════════════════════════════════════

  group('DonjureEngine', () {
    test('name returns donjure', () {
      expect(engine.name, 'donjure');
    });

    test('systemPromptFragment is not empty', () {
      expect(engine.systemPromptFragment, isNotEmpty);
    });

    test('define stores value', () async {
      engine.define('test-val', 42);
      expect(await engine.eval('test-val'), 42);
    });

    test('define null removes symbol', () async {
      engine.define('test-val2', 42);
      engine.define('test-val2', null);
      expect(
        () => engine.eval('test-val2'),
        throwsA(anything),
      );
    });

    test('getEnvironment returns map', () async {
      await engine.eval('(def env-test-val 99)');
      final env = engine.getEnvironment();
      expect(env, isA<Map<String, String>>());
      expect(env.containsKey('env-test-val'), true);
    });

    test('apply invokes function', () async {
      final result = engine.apply(
        await engine.eval('+'),
        [1, 2, 3],
      );
      expect(result, 6);
    });

    test('reset clears initialized flag', () {
      engine.reset();
      // After reset, _ensureSync should throw
      expect(
        () => engine.define('x', 1),
        throwsA(isA<StateError>()),
      );
    });

    test('ensureInitialized is idempotent', () async {
      await engine.ensureInitialized();
      await engine.ensureInitialized();
      // No error, second call is a no-op
      expect(await engine.eval('(+ 1 2)'), 3);
    });

    test('_ensureSync before init throws StateError', () {
      final freshEngine = DonjureEngine();
      expect(
        () => freshEngine.define('x', 1),
        throwsA(isA<StateError>()),
      );
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // reader.dart — error paths
  // ═══════════════════════════════════════════════════════════════════

  group('reader error paths', () {
    test('unexpected ) throws', () async {
      expect(
        () => engine.eval(')'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('unexpected ] throws', () async {
      expect(
        () => engine.eval(']'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('unexpected } throws', () async {
      expect(
        () => engine.eval('}'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('unexpected . throws', () async {
      expect(
        () => engine.eval('.'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('unterminated vector throws', () async {
      expect(
        () => engine.eval('[1 2'),
        throwsA(anything),
      );
    });

    test('unterminated map throws', () async {
      expect(
        () => engine.eval('{:a 1'),
        throwsA(anything),
      );
    });

    test('unterminated set throws', () async {
      expect(
        () => engine.eval('#{1 2'),
        throwsA(anything),
      );
    });

    test('map odd forms throws', () async {
      expect(
        () => engine.eval('{:a}'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('regex literal parses', () async {
      final result = await engine.eval('#"[a-z]+"');
      expect(result, isA<RegExp>());
    });

    test('#_ skips next form', () async {
      final result = await engine.eval('#_42 99');
      expect(result, 99);
    });

    test('deref @ syntax works', () async {
      final result = await engine.eval('(let [a (atom 5)] @a)');
      expect(result, 5);
    });

    test('#() anon fn parses', () async {
      final result = await engine.eval('(#(+ % 10) 5)');
      expect(result, 15);
    });

    test('#() with %2 parses', () async {
      final result = await engine.eval('(#(+ %1 %2) 3 4)');
      expect(result, 7);
    });

    test('quasiquote and unquote work', () async {
      final result = await engine.eval('(let [x 42] `(a ~x))');
      expect(result, isA<dj.Cell>());
    });

    test('list with dot notation', () async {
      final result = await engine.eval("'(1 . 2)");
      expect(result, isA<dj.Cell>());
    });

    test('single quote', () async {
      final result = await engine.eval("'foo");
      expect(result, isA<dj.Sym>());
    });

    test('string escape sequences', () async {
      final result = await engine.eval(r'"hello\nworld"');
      expect(result, 'hello\nworld');
    });

    test('true/false/nil literals', () async {
      expect(await engine.eval('true'), true);
      expect(await engine.eval('false'), false);
      expect(await engine.eval('nil'), null);
    });

    test('t is true', () async {
      expect(await engine.eval('t'), true);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // evaluator.dart — additional special form branches
  // ═══════════════════════════════════════════════════════════════════

  group('evaluator special forms', () {
    test('do returns last value', () async {
      expect(await engine.eval('(do 1 2 3)'), 3);
    });

    test('empty do returns nil', () async {
      expect(await engine.eval('(do)'), null);
    });

    test('cond with :else', () async {
      final result = await engine.eval('''
        (cond%
          false 1
          false 2
          :else 3)
      ''');
      expect(result, 3);
    });

    test('setq', () async {
      await engine.eval('(setq setq-test-var 42)');
      expect(await engine.eval('setq-test-var'), 42);
    });

    test('lambda', () async {
      final result = await engine.eval('((lambda (x) (* x 2)) 5)');
      expect(result, 10);
    });

    test('macro expansion', () async {
      // defmacro is already used for when, etc.
      // Test that macros work
      expect(await engine.eval('(when true 42)'), 42);
      expect(await engine.eval('(when false 42)'), null);
    });

    test('recur in loop', () async {
      final result = await engine.eval('''
        (loop [n 5 acc 0]
          (if (= n 0) acc (recur (dec n) (+ acc n))))
      ''');
      expect(result, 15);
    });

    test('let with list bindings', () async {
      final result = await engine.eval('(let ((x 1) (y 2)) (+ x y))');
      expect(result, 3);
    });

    test('eval DjHashSet literal', () async {
      final result = await engine.eval('#{1 2 3}');
      expect(result, isA<DjHashSet>());
      expect((result as DjHashSet).length, 3);
    });

    test('eval DjHashMap with computed keys', () async {
      final result = await engine.eval('{(keyword "a") (+ 1 2)}');
      expect(result, isA<DjHashMap>());
    });

    test('nil? predicate', () async {
      expect(await engine.eval('(nil? nil)'), true);
      expect(await engine.eval('(nil? 0)'), false);
    });

    test('some? predicate', () async {
      expect(await engine.eval('(some? nil)'), false);
      expect(await engine.eval('(some? 0)'), true);
    });

    test('abs on negative', () async {
      expect(await engine.eval('(abs -5)'), 5);
    });

    test('abs on positive', () async {
      expect(await engine.eval('(abs 5)'), 5);
    });

    test('pos? neg? zero?', () async {
      expect(await engine.eval('(pos? 1)'), true);
      expect(await engine.eval('(pos? -1)'), false);
      expect(await engine.eval('(neg? -1)'), true);
      expect(await engine.eval('(neg? 1)'), false);
      expect(await engine.eval('(zero? 0)'), true);
      expect(await engine.eval('(zero? 1)'), false);
    });

    test('even? odd?', () async {
      expect(await engine.eval('(even? 2)'), true);
      expect(await engine.eval('(even? 3)'), false);
      expect(await engine.eval('(odd? 3)'), true);
      expect(await engine.eval('(odd? 2)'), false);
    });

    test('comparison operators', () async {
      expect(await engine.eval('(> 2 1)'), true);
      expect(await engine.eval('(>= 2 2)'), true);
      expect(await engine.eval('(<= 2 2)'), true);
      expect(await engine.eval('(< 1 2)'), true);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Spec instrumentation — error paths
  // ═══════════════════════════════════════════════════════════════════

  group('spec instrumentation', () {
    test('instrument rejects invalid spec-in', () async {
      await engine.eval('(def-spec :cov/pos pos?)');
      await engine.eval(
          '(defn cov-inc {:spec-in :cov/pos} [x] (inc x))');
      await engine.eval('(instrument cov-inc)');
      expect(
        () => engine.eval('(cov-inc -1)'),
        throwsA(isA<dj.EvalException>()),
      );
      await engine.eval('(unstrument cov-inc)');
    });

    test('instrument rejects invalid spec-out', () async {
      await engine.eval('(def-spec :cov/pos2 pos?)');
      await engine.eval(
          '(defn cov-buggy {:spec-out :cov/pos2} [x] (if (= x 999) -5 (inc x)))');
      await engine.eval('(instrument cov-buggy)');
      // Valid output passes
      expect(await engine.eval('(cov-buggy 1)'), 2);
      // Invalid output throws
      expect(
        () => engine.eval('(cov-buggy 999)'),
        throwsA(isA<dj.EvalException>()),
      );
      await engine.eval('(unstrument cov-buggy)');
    });

    test('instrument no-spec function throws', () async {
      await engine.eval('(defn cov-plain [x] x)');
      expect(
        () => engine.eval('(instrument cov-plain)'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('instrument with map spec-in rejects invalid', () async {
      await engine.eval('(def-spec :cov/user {:name string? :age pos?})');
      await engine.eval(
          '(defn cov-process {:spec-in :cov/user} [u] (assoc u :ok true))');
      await engine.eval('(instrument cov-process)');
      await expectLater(
        engine.eval('(cov-process {:name 42 :age -1})'),
        throwsA(isA<dj.EvalException>()),
      );
      // Engine threw, so cov-process is still instrumented — create fresh for unstrument
    });

    test('redef! on non-symbol throws', () async {
      expect(
        () => engine.eval('(redef! 42 "val")'),
        throwsA(isA<dj.EvalException>()),
      );
    });

    test('redef! with keyword works', () async {
      await engine.eval('(def cov-redef-test 1)');
      await engine.eval('(redef! :cov-redef-test 2)');
      expect(await engine.eval('cov-redef-test'), 2);
    });
  });
}
