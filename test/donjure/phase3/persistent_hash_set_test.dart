/// PersistentHashSet tests — thin wrapper over PersistentHashMap.
/// TDD: tests written BEFORE implementation.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/persistent_hash_set.dart';

void main() {
  group('construction', () {
    test('empty set', () {
      final s = PersistentHashSet.empty();
      expect(s.length, 0);
      expect(s.isEmpty, true);
    });

    test('from iterable', () {
      final s = PersistentHashSet.from([1, 2, 3]);
      expect(s.length, 3);
      expect(s.contains(1), true);
      expect(s.contains(2), true);
      expect(s.contains(3), true);
    });

    test('from iterable with duplicates', () {
      final s = PersistentHashSet.from([1, 2, 2, 3, 3, 3]);
      expect(s.length, 3);
    });

    test('from empty iterable', () {
      final s = PersistentHashSet.from([]);
      expect(s.length, 0);
    });
  });

  group('conj', () {
    test('conj on empty', () {
      final s = PersistentHashSet.empty().conj(1);
      expect(s.length, 1);
      expect(s.contains(1), true);
    });

    test('conj multiple', () {
      final s = PersistentHashSet.empty().conj(1).conj(2).conj(3);
      expect(s.length, 3);
    });

    test('conj duplicate is no-op', () {
      final s = PersistentHashSet.empty().conj(1).conj(1);
      expect(s.length, 1);
    });

    test('conj null', () {
      final s = PersistentHashSet.empty().conj(null);
      expect(s.length, 1);
      expect(s.contains(null), true);
    });

    test('conj preserves original', () {
      final s1 = PersistentHashSet.from([1, 2]);
      final s2 = s1.conj(3);
      expect(s1.length, 2);
      expect(s2.length, 3);
    });
  });

  group('disj', () {
    test('disj existing', () {
      final s = PersistentHashSet.from([1, 2, 3]).disj(2);
      expect(s.length, 2);
      expect(s.contains(2), false);
    });

    test('disj missing is no-op', () {
      final s = PersistentHashSet.from([1, 2]).disj(99);
      expect(s.length, 2);
    });

    test('disj to empty', () {
      final s = PersistentHashSet.from([1]).disj(1);
      expect(s.length, 0);
      expect(s.isEmpty, true);
    });

    test('disj null', () {
      final s = PersistentHashSet.empty().conj(null).disj(null);
      expect(s.length, 0);
      expect(s.contains(null), false);
    });

    test('disj preserves original', () {
      final s1 = PersistentHashSet.from([1, 2, 3]);
      final s2 = s1.disj(2);
      expect(s1.length, 3);
      expect(s2.length, 2);
    });
  });

  group('contains', () {
    test('contains present', () {
      final s = PersistentHashSet.from([1, 2, 3]);
      expect(s.contains(1), true);
      expect(s.contains(3), true);
    });

    test('contains absent', () {
      final s = PersistentHashSet.from([1, 2]);
      expect(s.contains(99), false);
    });

    test('contains null', () {
      expect(PersistentHashSet.empty().contains(null), false);
      expect(PersistentHashSet.empty().conj(null).contains(null), true);
    });

    test('contains on empty', () {
      expect(PersistentHashSet.empty().contains(1), false);
    });
  });

  group('equality', () {
    test('equal sets', () {
      final s1 = PersistentHashSet.from([1, 2, 3]);
      final s2 = PersistentHashSet.from([3, 2, 1]);
      expect(s1, equals(s2));
      expect(s1.hashCode, s2.hashCode);
    });

    test('unequal sets', () {
      final s1 = PersistentHashSet.from([1, 2]);
      final s2 = PersistentHashSet.from([1, 3]);
      expect(s1 == s2, false);
    });

    test('different length sets', () {
      final s1 = PersistentHashSet.from([1, 2]);
      final s2 = PersistentHashSet.from([1, 2, 3]);
      expect(s1 == s2, false);
    });

    test('empty sets are equal', () {
      expect(PersistentHashSet.empty(), equals(PersistentHashSet.empty()));
    });
  });

  group('iterator', () {
    test('iterate empty', () {
      expect(PersistentHashSet.empty().toSet(), isEmpty);
    });

    test('iterate collects all elements', () {
      final s = PersistentHashSet.from([1, 2, 3]);
      expect(s.toSet(), {1, 2, 3});
    });
  });

  group('toSet / toList', () {
    test('toSet', () {
      final s = PersistentHashSet.from([3, 1, 2]);
      expect(s.toSet(), {1, 2, 3});
    });

    test('toList', () {
      final s = PersistentHashSet.from([1, 2, 3]);
      final l = s.toList();
      expect(l.length, 3);
      expect(l.toSet(), {1, 2, 3});
    });
  });

  group('coverage', () {
    test('isNotEmpty', () {
      expect(PersistentHashSet.empty().isNotEmpty, false);
      expect(PersistentHashSet.from([1]).isNotEmpty, true);
    });

    test('toString', () {
      expect(PersistentHashSet.empty().toString(), '#{}');
      final s = PersistentHashSet.from([1]);
      expect(s.toString(), contains('1'));
      expect(s.toString(), startsWith('#{'));
      expect(s.toString(), endsWith('}'));
    });

    test('toString with multiple elements', () {
      final s = PersistentHashSet.from([1, 2, 3]);
      final str = s.toString();
      expect(str, contains(' ')); // space separator
    });

    test('elements iterable', () {
      final s = PersistentHashSet.from([1, 2, 3]);
      final elems = s.elements.toSet();
      expect(elems, {1, 2, 3});
    });
  });
}
