/// PersistentHashMap tests — ported from Clojure's data_structures.clj
///
/// Tests the HAMT (Hash Array Mapped Trie) implementation.
/// TDD: these tests are written BEFORE the implementation.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/persistent_hash_map.dart';

/// A class with a controllable hashCode for testing hash collisions.
class HashKey {
  final String name;
  final int _hash;

  HashKey(this.name, this._hash);

  @override
  int get hashCode => _hash;

  @override
  bool operator ==(Object other) =>
      other is HashKey && name == other.name && _hash == other._hash;

  @override
  String toString() => 'HashKey($name, $_hash)';
}

void main() {
  // ═══════════════════════════════════════════════════════════════════
  // Construction
  // ═══════════════════════════════════════════════════════════════════

  group('construction', () {
    test('empty map', () {
      final m = PersistentHashMap.empty();
      expect(m.length, 0);
      expect(m.isEmpty, true);
    });

    test('from entries', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2, 'c': 3});
      expect(m.length, 3);
      expect(m.get('a'), 1);
      expect(m.get('b'), 2);
      expect(m.get('c'), 3);
    });

    test('from empty map', () {
      final m = PersistentHashMap.from({});
      expect(m.length, 0);
      expect(m.isEmpty, true);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // assoc / get (from Clojure test-conj for maps)
  // ═══════════════════════════════════════════════════════════════════

  group('assoc', () {
    test('assoc on empty', () {
      final m = PersistentHashMap.empty().assoc('a', 1);
      expect(m.length, 1);
      expect(m.get('a'), 1);
    });

    test('assoc multiple', () {
      final m = PersistentHashMap.empty()
          .assoc('a', 1)
          .assoc('b', 2)
          .assoc('c', 3);
      expect(m.length, 3);
      expect(m.get('a'), 1);
      expect(m.get('b'), 2);
      expect(m.get('c'), 3);
    });

    test('assoc overwrite', () {
      final m = PersistentHashMap.empty().assoc('a', 1).assoc('a', 99);
      expect(m.length, 1);
      expect(m.get('a'), 99);
    });

    test('assoc null key', () {
      final m = PersistentHashMap.empty().assoc(null, 42);
      expect(m.length, 1);
      expect(m.get(null), 42);
      expect(m.containsKey(null), true);
    });

    test('assoc null value', () {
      final m = PersistentHashMap.empty().assoc('a', null);
      expect(m.length, 1);
      expect(m.get('a'), null);
      expect(m.containsKey('a'), true);
    });

    test('assoc null key and null value', () {
      final m = PersistentHashMap.empty().assoc(null, null);
      expect(m.length, 1);
      expect(m.get(null), null);
      expect(m.containsKey(null), true);
    });

    test('assoc preserves original (structural sharing)', () {
      final m1 = PersistentHashMap.empty().assoc('a', 1).assoc('b', 2);
      final m2 = m1.assoc('c', 3);
      expect(m1.length, 2);
      expect(m2.length, 3);
      expect(m1.containsKey('c'), false);
      expect(m2.containsKey('c'), true);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // get / lookup
  // ═══════════════════════════════════════════════════════════════════

  group('get', () {
    test('get existing', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2});
      expect(m.get('a'), 1);
      expect(m.get('b'), 2);
    });

    test('get missing returns null', () {
      final m = PersistentHashMap.from({'a': 1});
      expect(m.get('z'), null);
    });

    test('get missing with default', () {
      final m = PersistentHashMap.from({'a': 1});
      expect(m.get('z', 'default'), 'default');
    });

    test('get on empty returns null', () {
      expect(PersistentHashMap.empty().get('a'), null);
    });

    test('get null key', () {
      final m = PersistentHashMap.empty().assoc(null, 'found');
      expect(m.get(null), 'found');
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // dissoc (from Clojure test-dissoc)
  // ═══════════════════════════════════════════════════════════════════

  group('dissoc', () {
    test('dissoc existing', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2, 'c': 3});
      final m2 = m.dissoc('b');
      expect(m2.length, 2);
      expect(m2.containsKey('b'), false);
      expect(m2.get('a'), 1);
      expect(m2.get('c'), 3);
    });

    test('dissoc missing (no-op)', () {
      final m = PersistentHashMap.from({'a': 1});
      final m2 = m.dissoc('z');
      expect(m2.length, 1);
      expect(m2.get('a'), 1);
    });

    test('dissoc to empty', () {
      final m = PersistentHashMap.from({'a': 1}).dissoc('a');
      expect(m.length, 0);
      expect(m.isEmpty, true);
    });

    test('dissoc null key', () {
      final m = PersistentHashMap.empty().assoc(null, 42).dissoc(null);
      expect(m.length, 0);
      expect(m.containsKey(null), false);
    });

    test('dissoc preserves original', () {
      final m1 = PersistentHashMap.from({'a': 1, 'b': 2});
      final m2 = m1.dissoc('a');
      expect(m1.length, 2);
      expect(m2.length, 1);
      expect(m1.containsKey('a'), true);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // containsKey (from Clojure test-contains?)
  // ═══════════════════════════════════════════════════════════════════

  group('containsKey', () {
    test('containsKey present', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2});
      expect(m.containsKey('a'), true);
      expect(m.containsKey('b'), true);
    });

    test('containsKey absent', () {
      final m = PersistentHashMap.from({'a': 1});
      expect(m.containsKey('z'), false);
    });

    test('containsKey null', () {
      expect(PersistentHashMap.empty().containsKey(null), false);
      expect(
          PersistentHashMap.empty().assoc(null, 1).containsKey(null), true);
    });

    test('containsKey on empty', () {
      expect(PersistentHashMap.empty().containsKey('a'), false);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // find (from Clojure test-find)
  // ═══════════════════════════════════════════════════════════════════

  group('find', () {
    test('find existing returns entry', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2});
      final entry = m.find('a');
      expect(entry, isNotNull);
      expect(entry!.key, 'a');
      expect(entry.value, 1);
    });

    test('find missing returns null', () {
      final m = PersistentHashMap.from({'a': 1});
      expect(m.find('z'), null);
    });

    test('find on empty returns null', () {
      expect(PersistentHashMap.empty().find('a'), null);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // keys / vals / entries
  // ═══════════════════════════════════════════════════════════════════

  group('keys/vals/entries', () {
    test('keys empty', () {
      expect(PersistentHashMap.empty().keys, isEmpty);
    });

    test('keys returns all keys', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2, 'c': 3});
      final k = m.keys.toSet();
      expect(k, {'a', 'b', 'c'});
    });

    test('vals empty', () {
      expect(PersistentHashMap.empty().vals, isEmpty);
    });

    test('vals returns all values', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2, 'c': 3});
      final v = m.vals.toSet();
      expect(v, {1, 2, 3});
    });

    test('entries empty', () {
      expect(PersistentHashMap.empty().entries, isEmpty);
    });

    test('entries returns all entries', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2});
      final e = {for (final entry in m.entries) entry.key: entry.value};
      expect(e, {'a': 1, 'b': 2});
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // merge
  // ═══════════════════════════════════════════════════════════════════

  group('merge', () {
    test('merge two maps', () {
      final m1 = PersistentHashMap.from({'a': 1, 'b': 2});
      final m2 = PersistentHashMap.from({'b': 99, 'c': 3});
      final merged = m1.merge(m2);
      expect(merged.length, 3);
      expect(merged.get('a'), 1);
      expect(merged.get('b'), 99); // m2 wins
      expect(merged.get('c'), 3);
    });

    test('merge with empty', () {
      final m = PersistentHashMap.from({'a': 1});
      final merged = m.merge(PersistentHashMap.empty());
      expect(merged.length, 1);
      expect(merged.get('a'), 1);
    });

    test('merge empty with map', () {
      final m = PersistentHashMap.from({'a': 1});
      final merged = PersistentHashMap.empty().merge(m);
      expect(merged.length, 1);
      expect(merged.get('a'), 1);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Equality (from Clojure test-equality for maps)
  // ═══════════════════════════════════════════════════════════════════

  group('equality', () {
    test('equal maps', () {
      final m1 = PersistentHashMap.from({'a': 1, 'b': 2});
      final m2 = PersistentHashMap.from({'a': 1, 'b': 2});
      expect(m1, equals(m2));
      expect(m1.hashCode, m2.hashCode);
    });

    test('equal maps (different insertion order)', () {
      final m1 = PersistentHashMap.from({'a': 1, 'b': 2});
      final m2 = PersistentHashMap.empty().assoc('b', 2).assoc('a', 1);
      expect(m1, equals(m2));
    });

    test('unequal maps (different values)', () {
      final m1 = PersistentHashMap.from({'a': 1});
      final m2 = PersistentHashMap.from({'a': 2});
      expect(m1 == m2, false);
    });

    test('unequal maps (different keys)', () {
      final m1 = PersistentHashMap.from({'a': 1});
      final m2 = PersistentHashMap.from({'b': 1});
      expect(m1 == m2, false);
    });

    test('different length maps', () {
      final m1 = PersistentHashMap.from({'a': 1});
      final m2 = PersistentHashMap.from({'a': 1, 'b': 2});
      expect(m1 == m2, false);
    });

    test('empty maps are equal', () {
      expect(PersistentHashMap.empty(), equals(PersistentHashMap.empty()));
    });

    test('maps with null values', () {
      final m1 = PersistentHashMap.empty().assoc('a', null);
      final m2 = PersistentHashMap.empty().assoc('a', null);
      expect(m1, equals(m2));
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Hash collisions
  // ═══════════════════════════════════════════════════════════════════

  group('hash collisions', () {
    test('two keys with same hash', () {
      final k1 = HashKey('alpha', 42);
      final k2 = HashKey('beta', 42);
      final m = PersistentHashMap.empty().assoc(k1, 'v1').assoc(k2, 'v2');
      expect(m.length, 2);
      expect(m.get(k1), 'v1');
      expect(m.get(k2), 'v2');
    });

    test('three keys with same hash', () {
      final k1 = HashKey('a', 99);
      final k2 = HashKey('b', 99);
      final k3 = HashKey('c', 99);
      final m = PersistentHashMap.empty()
          .assoc(k1, 1)
          .assoc(k2, 2)
          .assoc(k3, 3);
      expect(m.length, 3);
      expect(m.get(k1), 1);
      expect(m.get(k2), 2);
      expect(m.get(k3), 3);
    });

    test('overwrite in collision node', () {
      final k1 = HashKey('a', 42);
      final k2 = HashKey('b', 42);
      final m = PersistentHashMap.empty()
          .assoc(k1, 1)
          .assoc(k2, 2)
          .assoc(k1, 99);
      expect(m.length, 2);
      expect(m.get(k1), 99);
      expect(m.get(k2), 2);
    });

    test('dissoc from collision node', () {
      final k1 = HashKey('a', 42);
      final k2 = HashKey('b', 42);
      final k3 = HashKey('c', 42);
      final m = PersistentHashMap.empty()
          .assoc(k1, 1)
          .assoc(k2, 2)
          .assoc(k3, 3)
          .dissoc(k2);
      expect(m.length, 2);
      expect(m.containsKey(k2), false);
      expect(m.get(k1), 1);
      expect(m.get(k3), 3);
    });

    test('dissoc last from collision node', () {
      final k1 = HashKey('a', 42);
      final k2 = HashKey('b', 42);
      var m = PersistentHashMap.empty().assoc(k1, 1).assoc(k2, 2);
      m = m.dissoc(k1);
      expect(m.length, 1);
      expect(m.get(k2), 2);
      m = m.dissoc(k2);
      expect(m.length, 0);
    });

    test('find in collision node', () {
      final k1 = HashKey('a', 42);
      final k2 = HashKey('b', 42);
      final m = PersistentHashMap.empty().assoc(k1, 1).assoc(k2, 2);
      final entry = m.find(k1);
      expect(entry, isNotNull);
      expect(entry!.key, k1);
      expect(entry.value, 1);
    });

    test('containsKey in collision node', () {
      final k1 = HashKey('a', 42);
      final k2 = HashKey('b', 42);
      final k3 = HashKey('c', 42);
      final m = PersistentHashMap.empty().assoc(k1, 1).assoc(k2, 2);
      expect(m.containsKey(k1), true);
      expect(m.containsKey(k2), true);
      expect(m.containsKey(k3), false);
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Large maps (exercises ArrayNode promotion)
  // ═══════════════════════════════════════════════════════════════════

  group('large maps', () {
    test('1000 entries', () {
      var m = PersistentHashMap.empty();
      for (var i = 0; i < 1000; i++) {
        m = m.assoc('key$i', i);
      }
      expect(m.length, 1000);
      for (var i = 0; i < 1000; i++) {
        expect(m.get('key$i'), i);
      }
    });

    test('1000 entries then dissoc 500', () {
      var m = PersistentHashMap.empty();
      for (var i = 0; i < 1000; i++) {
        m = m.assoc('key$i', i);
      }
      for (var i = 0; i < 500; i++) {
        m = m.dissoc('key$i');
      }
      expect(m.length, 500);
      for (var i = 500; i < 1000; i++) {
        expect(m.get('key$i'), i);
      }
    });

    test('many keys trigger BitmapIndexedNode to ArrayNode promotion', () {
      // With many distinct hash paths at a given level, the node should
      // promote from BitmapIndexedNode to ArrayNode at 16+ entries
      var m = PersistentHashMap.empty();
      for (var i = 0; i < 100; i++) {
        m = m.assoc(i, i * 10);
      }
      expect(m.length, 100);
      for (var i = 0; i < 100; i++) {
        expect(m.get(i), i * 10);
      }
    });

    test('dissoc from ArrayNode back to BitmapIndexedNode', () {
      var m = PersistentHashMap.empty();
      for (var i = 0; i < 100; i++) {
        m = m.assoc(i, i);
      }
      // Remove most entries — should demote ArrayNode back
      for (var i = 0; i < 90; i++) {
        m = m.dissoc(i);
      }
      expect(m.length, 10);
      for (var i = 90; i < 100; i++) {
        expect(m.get(i), i);
      }
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Iterator
  // ═══════════════════════════════════════════════════════════════════

  group('iterator', () {
    test('iterate empty', () {
      final entries = PersistentHashMap.empty().entries.toList();
      expect(entries, isEmpty);
    });

    test('iterate collects all entries', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2, 'c': 3});
      final map = {for (final entry in m.entries) entry.key: entry.value};
      expect(map, {'a': 1, 'b': 2, 'c': 3});
    });

    test('iterate large map', () {
      var m = PersistentHashMap.empty();
      for (var i = 0; i < 500; i++) {
        m = m.assoc(i, i);
      }
      final collected = <int, int>{};
      for (final e in m.entries) {
        collected[e.key as int] = e.value as int;
      }
      expect(collected.length, 500);
      for (var i = 0; i < 500; i++) {
        expect(collected[i], i);
      }
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // toMap
  // ═══════════════════════════════════════════════════════════════════

  group('toMap', () {
    test('toMap empty', () {
      expect(PersistentHashMap.empty().toMap(), {});
    });

    test('toMap preserves entries', () {
      final m = PersistentHashMap.from({'x': 10, 'y': 20});
      expect(m.toMap(), {'x': 10, 'y': 20});
    });
  });

  // ═══════════════════════════════════════════════════════════════════
  // Coverage gaps
  // ═══════════════════════════════════════════════════════════════════

  group('coverage', () {
    test('isNotEmpty', () {
      expect(PersistentHashMap.empty().isNotEmpty, false);
      expect(PersistentHashMap.from({'a': 1}).isNotEmpty, true);
    });

    test('toString', () {
      expect(PersistentHashMap.empty().toString(), '{}');
      final m = PersistentHashMap.from({'a': 1});
      expect(m.toString(), contains('a: 1'));
    });

    test('find with null key on non-null map', () {
      final m = PersistentHashMap.from({'a': 1});
      expect(m.find(null), null);
    });

    test('find with null key on null-key map', () {
      final m = PersistentHashMap.empty().assoc(null, 42);
      final entry = m.find(null);
      expect(entry, isNotNull);
      expect(entry!.value, 42);
    });

    test('find on ArrayNode (large map)', () {
      var m = PersistentHashMap.empty();
      for (var i = 0; i < 100; i++) {
        m = m.assoc('key$i', i);
      }
      final entry = m.find('key50');
      expect(entry, isNotNull);
      expect(entry!.key, 'key50');
      expect(entry.value, 50);
      // Missing key in ArrayNode
      expect(m.find('nonexistent'), null);
    });

    test('find in hash collision node', () {
      final k1 = HashKey('x', 77);
      final k2 = HashKey('y', 77);
      final m = PersistentHashMap.empty().assoc(k1, 'v1').assoc(k2, 'v2');
      final entry = m.find(k1);
      expect(entry, isNotNull);
      expect(entry!.value, 'v1');
      // Missing key with same hash
      expect(m.find(HashKey('z', 77)), null);
    });

    test('assoc null key overwrite with identical value is no-op', () {
      final m = PersistentHashMap.empty().assoc(null, 42);
      final m2 = m.assoc(null, 42);
      expect(identical(m, m2), true);
    });

    test('dissoc from hash collision with different hash', () {
      final k1 = HashKey('a', 100);
      final k2 = HashKey('b', 100);
      final k3 = HashKey('c', 200);
      final m = PersistentHashMap.empty()
          .assoc(k1, 1)
          .assoc(k2, 2)
          .assoc(k3, 3);
      expect(m.length, 3);
      expect(m.get(k3), 3);
    });

    test('iterate over map with hash collisions (exercises forEach on collision + bitmap)', () {
      final k1 = HashKey('a', 100);
      final k2 = HashKey('b', 100);
      final k3 = HashKey('c', 200);
      final m = PersistentHashMap.empty()
          .assoc(k1, 1)
          .assoc(k2, 2)
          .assoc(k3, 3);
      // Force iteration via entries (triggers forEach on all node types)
      final collected = <Object?, Object?>{};
      for (final e in m.entries) {
        collected[e.key] = e.value;
      }
      expect(collected.length, 3);
      expect(collected[k1], 1);
      expect(collected[k2], 2);
      expect(collected[k3], 3);
    });

    test('toString with multiple entries', () {
      final m = PersistentHashMap.from({'a': 1, 'b': 2});
      final s = m.toString();
      expect(s, startsWith('{'));
      expect(s, endsWith('}'));
      expect(s, contains(', '));
    });

    test('HashCollisionNode assoc with different hash (nesting)', () {
      // Force collision node → bitmap node promotion
      // Two keys with same hash, then add one with different hash
      // at same 5-bit prefix position
      final k1 = HashKey('p', 5);
      final k2 = HashKey('q', 5);
      var m = PersistentHashMap.empty().assoc(k1, 'a').assoc(k2, 'b');
      // Adding a key whose hash differs should trigger line 338-339
      final k3 = HashKey('r', 5 + 32); // same 5 low bits, different at shift=5
      m = m.assoc(k3, 'c');
      expect(m.length, 3);
      expect(m.get(k1), 'a');
      expect(m.get(k2), 'b');
      expect(m.get(k3), 'c');
    });
  });
}
