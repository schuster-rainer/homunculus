/// TransientVector tests — mutable builder for PersistentVector.
/// TDD: tests written BEFORE implementation.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/persistent_vector.dart';

void main() {
  group('construction', () {
    test('transient from empty vector', () {
      final tv = PersistentVector.empty().asTransient();
      expect(tv.length, 0);
    });

    test('transient from non-empty vector', () {
      final pv = PersistentVector.from([1, 2, 3]);
      final tv = pv.asTransient();
      expect(tv.length, 3);
      expect(tv[0], 1);
      expect(tv[1], 2);
      expect(tv[2], 3);
    });
  });

  group('conj', () {
    test('conj on empty', () {
      final tv = PersistentVector.empty().asTransient();
      tv.conj(42);
      expect(tv.length, 1);
      expect(tv[0], 42);
    });

    test('conj multiple', () {
      final tv = PersistentVector.empty().asTransient();
      for (var i = 0; i < 100; i++) {
        tv.conj(i);
      }
      expect(tv.length, 100);
      for (var i = 0; i < 100; i++) {
        expect(tv[i], i);
      }
    });

    test('conj returns this for chaining', () {
      final tv = PersistentVector.empty().asTransient();
      final result = tv.conj(1);
      expect(identical(result, tv), true);
    });

    test('conj nil', () {
      final tv = PersistentVector.empty().asTransient();
      tv.conj(null);
      expect(tv.length, 1);
      expect(tv[0], null);
    });

    test('conj past tail into trie', () {
      // 33 elements forces a tail push
      final tv = PersistentVector.empty().asTransient();
      for (var i = 0; i < 33; i++) {
        tv.conj(i);
      }
      expect(tv.length, 33);
      expect(tv[0], 0);
      expect(tv[32], 32);
    });

    test('conj 1000+ elements exercises trie depth', () {
      final tv = PersistentVector.empty().asTransient();
      for (var i = 0; i < 1100; i++) {
        tv.conj(i);
      }
      expect(tv.length, 1100);
      for (var i = 0; i < 1100; i++) {
        expect(tv[i], i);
      }
    });
  });

  group('assocN', () {
    test('update existing element', () {
      final tv = PersistentVector.from([1, 2, 3]).asTransient();
      tv.assocN(1, 99);
      expect(tv[1], 99);
    });

    test('append at count', () {
      final tv = PersistentVector.from([1, 2]).asTransient();
      tv.assocN(2, 3);
      expect(tv.length, 3);
      expect(tv[2], 3);
    });

    test('update in trie (not tail)', () {
      final tv = PersistentVector.from(List.generate(100, (i) => i)).asTransient();
      tv.assocN(5, -5);
      expect(tv[5], -5);
      // Other elements unchanged
      expect(tv[4], 4);
      expect(tv[6], 6);
    });

    test('returns this for chaining', () {
      final tv = PersistentVector.from([1]).asTransient();
      final result = tv.assocN(0, 2);
      expect(identical(result, tv), true);
    });

    test('out of bounds throws', () {
      final tv = PersistentVector.from([1, 2]).asTransient();
      expect(() => tv.assocN(-1, 0), throwsA(isA<RangeError>()));
      expect(() => tv.assocN(3, 0), throwsA(isA<RangeError>()));
    });
  });

  group('pop', () {
    test('pop single element', () {
      final tv = PersistentVector.from([1]).asTransient();
      tv.pop();
      expect(tv.length, 0);
    });

    test('pop from tail', () {
      final tv = PersistentVector.from([1, 2, 3]).asTransient();
      tv.pop();
      expect(tv.length, 2);
      expect(tv[0], 1);
      expect(tv[1], 2);
    });

    test('pop at trie boundary', () {
      // 33 elements = 32 in trie + 1 in tail, pop removes tail
      final tv = PersistentVector.from(List.generate(33, (i) => i)).asTransient();
      tv.pop();
      expect(tv.length, 32);
      expect(tv[31], 31);
    });

    test('pop empty throws', () {
      final tv = PersistentVector.empty().asTransient();
      expect(() => tv.pop(), throwsA(isA<StateError>()));
    });

    test('returns this for chaining', () {
      final tv = PersistentVector.from([1, 2]).asTransient();
      final result = tv.pop();
      expect(identical(result, tv), true);
    });
  });

  group('persistent', () {
    test('persistent returns immutable vector', () {
      final tv = PersistentVector.empty().asTransient();
      tv.conj(1);
      tv.conj(2);
      tv.conj(3);
      final pv = tv.persistent();
      expect(pv.length, 3);
      expect(pv[0], 1);
      expect(pv[1], 2);
      expect(pv[2], 3);
    });

    test('persistent from empty', () {
      final tv = PersistentVector.empty().asTransient();
      final pv = tv.persistent();
      expect(pv.length, 0);
      expect(pv.isEmpty, true);
    });

    test('mutations after persistent throw', () {
      final tv = PersistentVector.empty().asTransient();
      tv.conj(1);
      tv.persistent();
      expect(() => tv.conj(2), throwsA(isA<StateError>()));
      expect(() => tv.assocN(0, 0), throwsA(isA<StateError>()));
      expect(() => tv.pop(), throwsA(isA<StateError>()));
      expect(() => tv.persistent(), throwsA(isA<StateError>()));
    });

    test('original persistent vector unchanged', () {
      final pv = PersistentVector.from([1, 2, 3]);
      final tv = pv.asTransient();
      tv.conj(4);
      tv.conj(5);
      tv.persistent();
      expect(pv.length, 3); // Original unchanged
    });
  });

  group('nth', () {
    test('nth in bounds', () {
      final tv = PersistentVector.from([10, 20, 30]).asTransient();
      expect(tv[0], 10);
      expect(tv[2], 30);
    });

    test('nth out of bounds throws', () {
      final tv = PersistentVector.from([1]).asTransient();
      expect(() => tv[-1], throwsA(isA<RangeError>()));
      expect(() => tv[1], throwsA(isA<RangeError>()));
    });
  });

  group('bulk operations', () {
    test('build large vector via transient is faster', () {
      // Just a correctness test — benchmark_test.dart handles timing
      final tv = PersistentVector.empty().asTransient();
      for (var i = 0; i < 10000; i++) {
        tv.conj(i);
      }
      final pv = tv.persistent();
      expect(pv.length, 10000);
      expect(pv[0], 0);
      expect(pv[9999], 9999);
    });

    test('conj then pop sequence', () {
      final tv = PersistentVector.empty().asTransient();
      for (var i = 0; i < 50; i++) {
        tv.conj(i);
      }
      for (var i = 0; i < 20; i++) {
        tv.pop();
      }
      final pv = tv.persistent();
      expect(pv.length, 30);
      for (var i = 0; i < 30; i++) {
        expect(pv[i], i);
      }
    });

    test('mixed conj and assocN', () {
      final tv = PersistentVector.empty().asTransient();
      tv.conj(1);
      tv.conj(2);
      tv.conj(3);
      tv.assocN(1, 20);
      tv.conj(4);
      final pv = tv.persistent();
      expect(pv.toList(), [1, 20, 3, 4]);
    });
  });
}
