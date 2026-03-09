/// PersistentVector tests — ported from Clojure's data_structures.clj
///
/// Tests the 32-way trie implementation with tail optimization.
/// TDD: these tests are written BEFORE the implementation.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/persistent_vector.dart';

void main() {
  // ═══════════════════════════════════════════════════════════════════
  // Construction
  // ═══════════════════════════════════════════════════════════════════

  group('construction', () {
    test('empty vector', () {
      final v = PersistentVector.empty();
      expect(v.length, 0);
      expect(v.isEmpty, true);
    });

    test('from list', () {
      final v = PersistentVector.from([1, 2, 3]);
      expect(v.length, 3);
      expect(v[0], 1);
      expect(v[1], 2);
      expect(v[2], 3);
    });

    test('from empty list', () {
      final v = PersistentVector.from([]);
      expect(v.length, 0);
      expect(v.isEmpty, true);
    });

    test('from large list (exercises trie depth)', () {
      final items = List.generate(1000, (i) => i);
      final v = PersistentVector.from(items);
      expect(v.length, 1000);
      for (var i = 0; i < 1000; i++) {
        expect(v[i], i);
      }
    });

    test('from very large list (depth > 2)', () {
      final items = List.generate(10000, (i) => i);
      final v = PersistentVector.from(items);
      expect(v.length, 10000);
      expect(v[0], 0);
      expect(v[9999], 9999);
      expect(v[5000], 5000);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // conj (from Clojure test-conj)
  // ═══════════════════════════════════════════════════════════════════

  group('conj', () {
    test('conj on empty', () {
      final v = PersistentVector.empty().conj(1);
      expect(v.length, 1);
      expect(v[0], 1);
    });

    test('conj multiple', () {
      var v = PersistentVector.empty();
      v = v.conj(1).conj(2);
      expect(v.length, 2);
      expect(v[0], 1);
      expect(v[1], 2);
    });

    test('conj on existing', () {
      final v = PersistentVector.from([2, 3]).conj(1);
      expect(v.length, 3);
      expect(v[0], 2);
      expect(v[1], 3);
      expect(v[2], 1);
    });

    test('conj nil', () {
      final v = PersistentVector.empty().conj(null);
      expect(v.length, 1);
      expect(v[0], null);
    });

    test('conj nested vector', () {
      final inner = PersistentVector.empty();
      final v = PersistentVector.empty().conj(inner);
      expect(v.length, 1);
      expect(v[0], isA<PersistentVector>());
    });

    test('conj 33 elements (triggers tail push)', () {
      var v = PersistentVector.empty();
      for (var i = 0; i < 33; i++) {
        v = v.conj(i);
      }
      expect(v.length, 33);
      for (var i = 0; i < 33; i++) {
        expect(v[i], i);
      }
    });

    test('conj 1000 elements (exercises multiple trie levels)', () {
      var v = PersistentVector.empty();
      for (var i = 0; i < 1000; i++) {
        v = v.conj(i);
      }
      expect(v.length, 1000);
      for (var i = 0; i < 1000; i++) {
        expect(v[i], i);
      }
    });

    test('conj preserves original (structural sharing)', () {
      final v1 = PersistentVector.from([1, 2, 3]);
      final v2 = v1.conj(4);
      expect(v1.length, 3);
      expect(v2.length, 4);
      expect(v1[2], 3);
      expect(v2[3], 4);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // nth / indexing
  // ═══════════════════════════════════════════════════════════════════

  group('nth', () {
    test('nth in bounds', () {
      final v = PersistentVector.from([10, 20, 30]);
      expect(v[0], 10);
      expect(v[1], 20);
      expect(v[2], 30);
    });

    test('nth out of bounds throws', () {
      final v = PersistentVector.from([1, 2, 3]);
      expect(() => v[3], throwsA(anything));
      expect(() => v[-1], throwsA(anything));
    });

    test('nth on empty throws', () {
      final v = PersistentVector.empty();
      expect(() => v[0], throwsA(anything));
    });

    test('nth with default', () {
      final v = PersistentVector.from([1, 2, 3]);
      expect(v.nth(1, 'default'), 2);
      expect(v.nth(5, 'default'), 'default');
      expect(v.nth(-1, 'default'), 'default');
    });

    test('nth large vector (exercises trie traversal)', () {
      final v = PersistentVector.from(List.generate(2000, (i) => i * 10));
      expect(v[0], 0);
      expect(v[31], 310);
      expect(v[32], 320);
      expect(v[1023], 10230);
      expect(v[1999], 19990);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // assoc
  // ═══════════════════════════════════════════════════════════════════

  group('assoc', () {
    test('assoc update existing', () {
      final v = PersistentVector.from([1, 2, 3]);
      final v2 = v.assoc(1, 99);
      expect(v2[1], 99);
      expect(v[1], 2); // original unchanged
    });

    test('assoc at count (append)', () {
      final v = PersistentVector.from([1, 2, 3]);
      final v2 = v.assoc(3, 4);
      expect(v2.length, 4);
      expect(v2[3], 4);
    });

    test('assoc out of bounds throws', () {
      final v = PersistentVector.from([1, 2, 3]);
      expect(() => v.assoc(4, 99), throwsA(anything));
      expect(() => v.assoc(-1, 99), throwsA(anything));
    });

    test('assoc on large vector', () {
      final v = PersistentVector.from(List.generate(1000, (i) => i));
      final v2 = v.assoc(500, 'replaced');
      expect(v2[500], 'replaced');
      expect(v[500], 500); // original unchanged
      expect(v2[499], 499);
      expect(v2[501], 501);
    });

    test('assoc preserves structural sharing', () {
      final v = PersistentVector.from(List.generate(100, (i) => i));
      final v2 = v.assoc(50, 'x');
      // Only the path to element 50 should be copied
      expect(v.length, v2.length);
      for (var i = 0; i < 100; i++) {
        if (i == 50) {
          expect(v2[i], 'x');
        } else {
          expect(v2[i], v[i]);
        }
      }
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // peek (from Clojure test-peek)
  // ═══════════════════════════════════════════════════════════════════

  group('peek', () {
    test('peek empty returns null', () {
      expect(PersistentVector.empty().peek(), null);
    });

    test('peek single', () {
      expect(PersistentVector.from([1]).peek(), 1);
    });

    test('peek returns last', () {
      expect(PersistentVector.from([1, 2, 3]).peek(), 3);
    });

    test('peek nil element', () {
      expect(PersistentVector.from([null]).peek(), null);
      expect(PersistentVector.from([1, null]).peek(), null);
      expect(PersistentVector.from([null, 2]).peek(), 2);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // pop (from Clojure test-pop)
  // ═══════════════════════════════════════════════════════════════════

  group('pop', () {
    test('pop empty throws', () {
      expect(() => PersistentVector.empty().pop(), throwsA(anything));
    });

    test('pop single returns empty', () {
      final v = PersistentVector.from([1]).pop();
      expect(v.length, 0);
      expect(v.isEmpty, true);
    });

    test('pop removes last', () {
      final v = PersistentVector.from([1, 2, 3]).pop();
      expect(v.length, 2);
      expect(v[0], 1);
      expect(v[1], 2);
    });

    test('pop nil element', () {
      final v = PersistentVector.from([null]).pop();
      expect(v.length, 0);
    });

    test('pop preserves original', () {
      final v1 = PersistentVector.from([1, 2, 3]);
      final v2 = v1.pop();
      expect(v1.length, 3);
      expect(v2.length, 2);
    });

    test('pop 33-element vector (triggers tail swap)', () {
      var v = PersistentVector.from(List.generate(33, (i) => i));
      v = v.pop();
      expect(v.length, 32);
      for (var i = 0; i < 32; i++) {
        expect(v[i], i);
      }
    });

    test('pop all elements', () {
      var v = PersistentVector.from([1, 2, 3, 4, 5]);
      for (var i = 5; i > 0; i--) {
        expect(v.length, i);
        v = v.pop();
      }
      expect(v.length, 0);
    });

    test('pop large vector', () {
      var v = PersistentVector.from(List.generate(1000, (i) => i));
      for (var i = 0; i < 500; i++) {
        v = v.pop();
      }
      expect(v.length, 500);
      for (var i = 0; i < 500; i++) {
        expect(v[i], i);
      }
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // subvec
  // ═══════════════════════════════════════════════════════════════════

  group('subvec', () {
    test('subvec full range', () {
      final v = PersistentVector.from([1, 2, 3, 4, 5]);
      final s = v.subvec(0, 5);
      expect(s.length, 5);
    });

    test('subvec partial', () {
      final v = PersistentVector.from([1, 2, 3, 4, 5]);
      final s = v.subvec(1, 4);
      expect(s.length, 3);
      expect(s[0], 2);
      expect(s[1], 3);
      expect(s[2], 4);
    });

    test('subvec empty range', () {
      final v = PersistentVector.from([1, 2, 3]);
      final s = v.subvec(1, 1);
      expect(s.length, 0);
    });

    test('subvec out of bounds throws', () {
      final v = PersistentVector.from([1, 2, 3]);
      expect(() => v.subvec(-1, 2), throwsA(anything));
      expect(() => v.subvec(0, 4), throwsA(anything));
      expect(() => v.subvec(2, 1), throwsA(anything));
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Equality (from Clojure test-equality)
  // ═══════════════════════════════════════════════════════════════════

  group('equality', () {
    test('equal vectors', () {
      final v1 = PersistentVector.from([1, 2, 3]);
      final v2 = PersistentVector.from([1, 2, 3]);
      expect(v1, equals(v2));
      expect(v1.hashCode, v2.hashCode);
    });

    test('unequal vectors', () {
      final v1 = PersistentVector.from([1, 2, 3]);
      final v2 = PersistentVector.from([1, 2, 4]);
      expect(v1 == v2, false);
    });

    test('different length vectors', () {
      final v1 = PersistentVector.from([1, 2]);
      final v2 = PersistentVector.from([1, 2, 3]);
      expect(v1 == v2, false);
    });

    test('empty vectors are equal', () {
      expect(PersistentVector.empty(), equals(PersistentVector.empty()));
    });

    test('vector with nils', () {
      final v1 = PersistentVector.from([null, 1, null]);
      final v2 = PersistentVector.from([null, 1, null]);
      expect(v1, equals(v2));
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Iterator
  // ═══════════════════════════════════════════════════════════════════

  group('iterator', () {
    test('iterate empty', () {
      final items = <Object?>[];
      for (final item in PersistentVector.empty()) {
        items.add(item);
      }
      expect(items, isEmpty);
    });

    test('iterate small', () {
      final items = <Object?>[];
      for (final item in PersistentVector.from([1, 2, 3])) {
        items.add(item);
      }
      expect(items, [1, 2, 3]);
    });

    test('iterate large', () {
      final source = List.generate(1000, (i) => i);
      final v = PersistentVector.from(source);
      final items = <Object?>[];
      for (final item in v) {
        items.add(item);
      }
      expect(items, source);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // toList
  // ═══════════════════════════════════════════════════════════════════

  group('toList', () {
    test('toList empty', () {
      expect(PersistentVector.empty().toList(), []);
    });

    test('toList preserves order', () {
      expect(PersistentVector.from([3, 1, 2]).toList(), [3, 1, 2]);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Structural sharing verification
  // ═══════════════════════════════════════════════════════════════════

  group('structural sharing', () {
    test('conj shares root for small vectors', () {
      final v1 = PersistentVector.from(List.generate(100, (i) => i));
      final v2 = v1.conj(100);
      // v1 and v2 should share the same root node
      expect(identical(v1.root, v2.root), true);
    });

    test('assoc shares unaffected subtrees', () {
      final v1 = PersistentVector.from(List.generate(1000, (i) => i));
      final v2 = v1.assoc(0, 'changed');
      // Different roots (path was copied) but same length
      expect(v1.length, v2.length);
      // Element 0 changed, rest same
      expect(v2[0], 'changed');
      expect(v2[999], 999);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Coverage gaps
  // ═══════════════════════════════════════════════════════════════════

  group('coverage', () {
    test('isNotEmpty', () {
      expect(PersistentVector.empty().isNotEmpty, false);
      expect(PersistentVector.from([1]).isNotEmpty, true);
    });

    test('toString', () {
      expect(PersistentVector.empty().toString(), '[]');
      expect(PersistentVector.from([1, 2, 3]).toString(), '[1 2 3]');
      expect(PersistentVector.from([null]).toString(), '[null]');
    });

    test('pop large vector triggers shift collapse', () {
      // Build a vector with exactly 33 elements (1 trie node + 1 tail)
      // then pop down to 32 — triggers the shift > _bits && root[1]==null branch
      var v = PersistentVector.from(List.generate(33, (i) => i));
      v = v.pop();
      expect(v.length, 32);
      for (var i = 0; i < 32; i++) {
        expect(v[i], i);
      }
    });

    test('pop 1057-element vector triggers deep _popTail and shift collapse', () {
      // Shift grows to 10 at count=1057 (32*32 leaves + overflow)
      // Pop fires _popTail(level=10, ...) → recursive case (lines 192-196)
      // AND shift collapse (lines 183-184) when root.array[1] becomes null
      var v = PersistentVector.from(List.generate(1057, (i) => i));
      v = v.pop();
      expect(v.length, 1056);
      expect(v[0], 0);
      expect(v[1055], 1055);
    });

    test('pop 1057 all the way down', () {
      var v = PersistentVector.from(List.generate(1057, (i) => i));
      for (var i = 1057; i > 1; i--) {
        v = v.pop();
      }
      expect(v.length, 1);
      expect(v[0], 0);
    });
  });
}
