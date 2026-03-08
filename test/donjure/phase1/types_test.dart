import 'package:flutter_test/flutter_test.dart';

import 'package:flutterlisp/engine/donjure/types.dart';

void main() {
  group('DjKeyword', () {
    test('simple keyword', () {
      final kw = DjKeyword('foo');
      expect(kw.name, equals('foo'));
      expect(kw.namespace, isNull);
      expect(kw.toString(), equals(':foo'));
    });

    test('namespaced keyword', () {
      final kw = DjKeyword('ns/name');
      expect(kw.namespace, equals('ns'));
      expect(kw.name, equals('name'));
      expect(kw.toString(), equals(':ns/name'));
    });

    test('interning', () {
      final a = DjKeyword('foo');
      final b = DjKeyword('foo');
      expect(identical(a, b), isTrue);
    });

    test('different keywords are not identical', () {
      final a = DjKeyword('foo');
      final b = DjKeyword('bar');
      expect(identical(a, b), isFalse);
      expect(a == b, isFalse);
    });

    test('equality is identity-based', () {
      final a = DjKeyword('x');
      final b = DjKeyword('x');
      expect(a == b, isTrue); // same object via interning
    });
  });

  group('DjVector', () {
    test('empty vector', () {
      final v = DjVector.empty();
      expect(v.length, equals(0));
      expect(v.isEmpty, isTrue);
      expect(v.toString(), equals('[]'));
    });

    test('vector with elements', () {
      final v = DjVector([1, 2, 3]);
      expect(v.length, equals(3));
      expect(v[0], equals(1));
      expect(v[2], equals(3));
    });

    test('conj appends', () {
      final v = DjVector([1, 2]);
      final v2 = v.conj(3);
      expect(v.length, equals(2)); // original unchanged
      expect(v2.length, equals(3));
      expect(v2[2], equals(3));
    });

    test('assoc replaces', () {
      final v = DjVector([1, 2, 3]);
      final v2 = v.assoc(1, 99);
      expect(v[1], equals(2)); // original unchanged
      expect(v2[1], equals(99));
    });

    test('subvec', () {
      final v = DjVector([1, 2, 3, 4, 5]);
      final s = v.subvec(1, 4);
      expect(s.length, equals(3));
      expect(s[0], equals(2));
    });

    test('equality', () {
      final a = DjVector([1, 2, 3]);
      final b = DjVector([1, 2, 3]);
      expect(a == b, isTrue);
      expect(a == DjVector([1, 2]), isFalse);
    });

    test('toString', () {
      final v = DjVector([1, 'hello', DjKeyword('x')]);
      expect(v.toString(), equals('[1 "hello" :x]'));
    });
  });

  group('DjHashMap', () {
    test('empty map', () {
      final m = DjHashMap.empty();
      expect(m.length, equals(0));
      expect(m.isEmpty, isTrue);
    });

    test('get and containsKey', () {
      final m = DjHashMap({DjKeyword('a'): 1, DjKeyword('b'): 2});
      expect(m.get(DjKeyword('a')), equals(1));
      expect(m.containsKey(DjKeyword('b')), isTrue);
      expect(m.containsKey(DjKeyword('c')), isFalse);
    });

    test('get with default', () {
      final m = DjHashMap({DjKeyword('a'): 1});
      expect(m.get(DjKeyword('z'), 99), equals(99));
    });

    test('assoc creates new map', () {
      final m = DjHashMap({DjKeyword('a'): 1});
      final m2 = m.assoc(DjKeyword('b'), 2);
      expect(m.length, equals(1)); // original unchanged
      expect(m2.length, equals(2));
      expect(m2.get(DjKeyword('b')), equals(2));
    });

    test('dissoc removes key', () {
      final m = DjHashMap({DjKeyword('a'): 1, DjKeyword('b'): 2});
      final m2 = m.dissoc(DjKeyword('a'));
      expect(m2.length, equals(1));
      expect(m2.containsKey(DjKeyword('a')), isFalse);
    });

    test('equality', () {
      final a = DjHashMap({DjKeyword('x'): 1});
      final b = DjHashMap({DjKeyword('x'): 1});
      expect(a == b, isTrue);
    });
  });

  group('DjHashSet', () {
    test('empty set', () {
      final s = DjHashSet.empty();
      expect(s.length, equals(0));
      expect(s.isEmpty, isTrue);
    });

    test('contains', () {
      final s = DjHashSet({1, 2, 3});
      expect(s.contains(1), isTrue);
      expect(s.contains(4), isFalse);
    });

    test('conj adds element', () {
      final s = DjHashSet({1, 2});
      final s2 = s.conj(3);
      expect(s.length, equals(2)); // original unchanged
      expect(s2.length, equals(3));
      expect(s2.contains(3), isTrue);
    });

    test('disj removes element', () {
      final s = DjHashSet({1, 2, 3});
      final s2 = s.disj(2);
      expect(s2.length, equals(2));
      expect(s2.contains(2), isFalse);
    });

    test('equality', () {
      final a = DjHashSet({1, 2, 3});
      final b = DjHashSet({3, 2, 1});
      expect(a == b, isTrue);
    });

    test('toString', () {
      final s = DjHashSet({1});
      expect(s.toString(), equals('#{1}'));
    });
  });
}
