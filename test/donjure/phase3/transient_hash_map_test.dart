/// TransientHashMap tests — mutable builder for PersistentHashMap.
/// TDD: tests written BEFORE implementation.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/persistent_hash_map.dart';

void main() {
  group('construction', () {
    test('transient from empty map', () {
      final tm = PersistentHashMap.empty().asTransient();
      expect(tm.length, 0);
    });

    test('transient from non-empty map', () {
      final phm = PersistentHashMap.empty().assoc('a', 1).assoc('b', 2);
      final tm = phm.asTransient();
      expect(tm.length, 2);
      expect(tm.get('a'), 1);
      expect(tm.get('b'), 2);
    });
  });

  group('assoc', () {
    test('assoc on empty', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('x', 42);
      expect(tm.length, 1);
      expect(tm.get('x'), 42);
    });

    test('assoc multiple', () {
      final tm = PersistentHashMap.empty().asTransient();
      for (var i = 0; i < 100; i++) {
        tm.assoc('key$i', i);
      }
      expect(tm.length, 100);
      for (var i = 0; i < 100; i++) {
        expect(tm.get('key$i'), i);
      }
    });

    test('assoc returns this for chaining', () {
      final tm = PersistentHashMap.empty().asTransient();
      final result = tm.assoc('a', 1);
      expect(identical(result, tm), true);
    });

    test('assoc overwrite', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      tm.assoc('a', 2);
      expect(tm.length, 1);
      expect(tm.get('a'), 2);
    });

    test('assoc null key', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc(null, 'nilval');
      expect(tm.length, 1);
      expect(tm.get(null), 'nilval');
    });

    test('assoc null key overwrite', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc(null, 1);
      tm.assoc(null, 2);
      expect(tm.length, 1);
      expect(tm.get(null), 2);
    });

    test('assoc null value', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', null);
      expect(tm.length, 1);
      expect(tm.get('a'), null);
    });
  });

  group('without', () {
    test('without existing', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      tm.assoc('b', 2);
      tm.without('a');
      expect(tm.length, 1);
      expect(tm.get('a'), null);
      expect(tm.get('b'), 2);
    });

    test('without missing is no-op', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      tm.without('b');
      expect(tm.length, 1);
    });

    test('without on empty', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.without('x');
      expect(tm.length, 0);
    });

    test('without null key', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc(null, 'val');
      tm.without(null);
      expect(tm.length, 0);
      expect(tm.get(null), null);
    });

    test('without returns this for chaining', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      final result = tm.without('a');
      expect(identical(result, tm), true);
    });
  });

  group('get', () {
    test('get existing', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      expect(tm.get('a'), 1);
    });

    test('get missing returns null', () {
      final tm = PersistentHashMap.empty().asTransient();
      expect(tm.get('x'), null);
    });

    test('get with default', () {
      final tm = PersistentHashMap.empty().asTransient();
      expect(tm.get('x', 42), 42);
    });

    test('get null key', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc(null, 'found');
      expect(tm.get(null), 'found');
    });
  });

  group('containsKey', () {
    test('containsKey present', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      expect(tm.containsKey('a'), true);
    });

    test('containsKey absent', () {
      final tm = PersistentHashMap.empty().asTransient();
      expect(tm.containsKey('x'), false);
    });

    test('containsKey null', () {
      final tm = PersistentHashMap.empty().asTransient();
      expect(tm.containsKey(null), false);
      tm.assoc(null, 1);
      expect(tm.containsKey(null), true);
    });
  });

  group('persistent', () {
    test('persistent returns immutable map', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      tm.assoc('b', 2);
      final phm = tm.persistent();
      expect(phm.length, 2);
      expect(phm.get('a'), 1);
      expect(phm.get('b'), 2);
    });

    test('persistent from empty', () {
      final tm = PersistentHashMap.empty().asTransient();
      final phm = tm.persistent();
      expect(phm.length, 0);
      expect(phm.isEmpty, true);
    });

    test('mutations after persistent throw', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      tm.persistent();
      expect(() => tm.assoc('b', 2), throwsA(isA<StateError>()));
      expect(() => tm.without('a'), throwsA(isA<StateError>()));
      expect(() => tm.persistent(), throwsA(isA<StateError>()));
    });

    test('original persistent map unchanged', () {
      final phm = PersistentHashMap.empty().assoc('a', 1);
      final tm = phm.asTransient();
      tm.assoc('b', 2);
      tm.assoc('c', 3);
      tm.persistent();
      expect(phm.length, 1); // Original unchanged
    });
  });

  group('bulk operations', () {
    test('build large map via transient', () {
      final tm = PersistentHashMap.empty().asTransient();
      for (var i = 0; i < 10000; i++) {
        tm.assoc('key$i', i);
      }
      final phm = tm.persistent();
      expect(phm.length, 10000);
      expect(phm.get('key0'), 0);
      expect(phm.get('key9999'), 9999);
    });

    test('assoc then without sequence', () {
      final tm = PersistentHashMap.empty().asTransient();
      for (var i = 0; i < 50; i++) {
        tm.assoc('key$i', i);
      }
      for (var i = 0; i < 20; i++) {
        tm.without('key$i');
      }
      final phm = tm.persistent();
      expect(phm.length, 30);
      for (var i = 20; i < 50; i++) {
        expect(phm.get('key$i'), i);
      }
    });

    test('mixed assoc and without', () {
      final tm = PersistentHashMap.empty().asTransient();
      tm.assoc('a', 1);
      tm.assoc('b', 2);
      tm.without('a');
      tm.assoc('c', 3);
      final phm = tm.persistent();
      expect(phm.length, 2);
      expect(phm.get('b'), 2);
      expect(phm.get('c'), 3);
    });
  });
}
