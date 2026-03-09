/// PersistentHashMap — Hash Array Mapped Trie (HAMT).
///
/// Ported from Clojure JVM's PersistentHashMap.java.
/// Three node types: BitmapIndexedNode (sparse), ArrayNode (dense ≥16),
/// HashCollisionNode (same-hash keys).
/// O(log₃₂ n) ≈ O(1) for assoc, dissoc, get.

const int _bits = 5;
const int _width = 1 << _bits; // 32
const int _mask = _width - 1;

int _bitpos(int hash, int shift) => 1 << ((hash >>> shift) & _mask);
int _maskIdx(int hash, int shift) => (hash >>> shift) & _mask;
int _bitCount(int x) {
  // Kernighan's bit counting
  int count = 0;
  while (x != 0) {
    x &= x - 1;
    count++;
  }
  return count;
}

/// Sentinel for "not found" lookups.
final Object _notFound = Object();

/// A key-value entry returned by [PersistentHashMap.find].
class PHMEntry {
  final Object? key;
  final Object? value;
  PHMEntry(this.key, this.value);
}

// ═══════════════════════════════════════════════════════════════════════
// INode interface
// ═══════════════════════════════════════════════════════════════════════

abstract class _INode {
  /// Returns (newNode, addedLeaf) — addedLeaf is true if a new entry was added.
  (_INode, bool) assoc(int shift, int hash, Object? key, Object? val);

  /// Returns new node, or null if this node should be removed.
  _INode? without(int shift, int hash, Object? key);

  /// Returns value for key, or [notFound].
  Object? find(int shift, int hash, Object? key, Object? notFound);

  /// Returns PHMEntry or null.
  PHMEntry? findEntry(int shift, int hash, Object? key);

  /// Collect all key-value pairs.
  void forEach(void Function(Object? key, Object? val) fn);
}

// ═══════════════════════════════════════════════════════════════════════
// BitmapIndexedNode — sparse node, up to 16 entries
// ═══════════════════════════════════════════════════════════════════════

class _BitmapIndexedNode implements _INode {
  static final _BitmapIndexedNode empty = _BitmapIndexedNode(0, []);

  int bitmap;
  List<Object?> array; // [key0, val0, key1, val1, ...] or [null, subNode, ...]

  _BitmapIndexedNode(this.bitmap, this.array);

  int _index(int bit) => _bitCount(bitmap & (bit - 1));

  @override
  (_INode, bool) assoc(int shift, int hash, Object? key, Object? val) {
    final bit = _bitpos(hash, shift);
    final idx = _index(bit);

    if ((bitmap & bit) != 0) {
      // Slot exists
      final keyOrNull = array[2 * idx];
      final valOrNode = array[2 * idx + 1];

      if (keyOrNull == null) {
        // Sub-node
        final node = valOrNode as _INode;
        final (newNode, added) = node.assoc(shift + _bits, hash, key, val);
        if (identical(newNode, node)) return (this, false);
        return (_BitmapIndexedNode(bitmap, _cloneAndSet(array, 2 * idx + 1, newNode)), added);
      }

      if (_equiv(key, keyOrNull)) {
        // Same key — update value
        if (identical(val, valOrNode)) return (this, false);
        return (_BitmapIndexedNode(bitmap, _cloneAndSet(array, 2 * idx + 1, val)), false);
      }

      // Hash collision at this level — create sub-node
      final subNode = _createNode(shift + _bits, keyOrNull, valOrNode, hash, key, val);
      final newArray = List<Object?>.of(array);
      newArray[2 * idx] = null;
      newArray[2 * idx + 1] = subNode;
      return (_BitmapIndexedNode(bitmap, newArray), true);
    }

    // New entry
    final n = _bitCount(bitmap);
    if (n >= 16) {
      // Promote to ArrayNode
      final nodes = List<_INode?>.filled(_width, null);
      final jdx = _maskIdx(hash, shift);
      final (newNode, _) = _BitmapIndexedNode.empty.assoc(shift + _bits, hash, key, val);
      nodes[jdx] = newNode;
      var j = 0;
      for (var i = 0; i < _width; i++) {
        if (((bitmap >>> i) & 1) != 0) {
          if (array[j] == null) {
            nodes[i] = array[j + 1] as _INode;
          } else {
            final (promoted, _) = _BitmapIndexedNode.empty
                .assoc(shift + _bits, array[j].hashCode, array[j], array[j + 1]);
            nodes[i] = promoted;
          }
          j += 2;
        }
      }
      return (_ArrayNode(n + 1, nodes), true);
    }

    // Insert into bitmap node
    final newArray = List<Object?>.filled(2 * (n + 1), null);
    // Copy before idx
    for (var i = 0; i < 2 * idx; i++) {
      newArray[i] = array[i];
    }
    newArray[2 * idx] = key;
    newArray[2 * idx + 1] = val;
    // Copy after idx
    for (var i = 2 * idx; i < 2 * n; i++) {
      newArray[i + 2] = array[i];
    }
    return (_BitmapIndexedNode(bitmap | bit, newArray), true);
  }

  @override
  _INode? without(int shift, int hash, Object? key) {
    final bit = _bitpos(hash, shift);
    if ((bitmap & bit) == 0) return this;

    final idx = _index(bit);
    final keyOrNull = array[2 * idx];
    final valOrNode = array[2 * idx + 1];

    if (keyOrNull == null) {
      // Sub-node
      final node = valOrNode as _INode;
      final newNode = node.without(shift + _bits, hash, key);
      if (identical(newNode, node)) return this;
      if (newNode != null) {
        return _BitmapIndexedNode(bitmap, _cloneAndSet(array, 2 * idx + 1, newNode));
      }
      if (bitmap == bit) return null;
      return _BitmapIndexedNode(bitmap ^ bit, _removePair(array, idx));
    }

    if (_equiv(key, keyOrNull)) {
      if (bitmap == bit) return null;
      return _BitmapIndexedNode(bitmap ^ bit, _removePair(array, idx));
    }
    return this;
  }

  @override
  Object? find(int shift, int hash, Object? key, Object? notFound) {
    final bit = _bitpos(hash, shift);
    if ((bitmap & bit) == 0) return notFound;

    final idx = _index(bit);
    final keyOrNull = array[2 * idx];
    final valOrNode = array[2 * idx + 1];

    if (keyOrNull == null) {
      return (valOrNode as _INode).find(shift + _bits, hash, key, notFound);
    }
    if (_equiv(key, keyOrNull)) return valOrNode;
    return notFound;
  }

  @override
  PHMEntry? findEntry(int shift, int hash, Object? key) {
    final bit = _bitpos(hash, shift);
    if ((bitmap & bit) == 0) return null;

    final idx = _index(bit);
    final keyOrNull = array[2 * idx];
    final valOrNode = array[2 * idx + 1];

    if (keyOrNull == null) {
      return (valOrNode as _INode).findEntry(shift + _bits, hash, key);
    }
    if (_equiv(key, keyOrNull)) return PHMEntry(keyOrNull, valOrNode);
    return null;
  }

  @override
  void forEach(void Function(Object? key, Object? val) fn) {
    for (var i = 0; i < array.length; i += 2) {
      final keyOrNull = array[i];
      final valOrNode = array[i + 1];
      if (keyOrNull == null) {
        if (valOrNode != null) (valOrNode as _INode).forEach(fn);
      } else {
        fn(keyOrNull, valOrNode);
      }
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════
// ArrayNode — dense node, 32 slots (used when ≥16 children)
// ═══════════════════════════════════════════════════════════════════════

class _ArrayNode implements _INode {
  int count;
  final List<_INode?> array; // length 32

  _ArrayNode(this.count, this.array);

  @override
  (_INode, bool) assoc(int shift, int hash, Object? key, Object? val) {
    final idx = _maskIdx(hash, shift);
    final node = array[idx];

    if (node == null) {
      final (newNode, _) =
          _BitmapIndexedNode.empty.assoc(shift + _bits, hash, key, val);
      return (_ArrayNode(count + 1, _cloneAndSetNode(array, idx, newNode)), true);
    }

    final (newNode, added) = node.assoc(shift + _bits, hash, key, val);
    if (identical(newNode, node)) return (this, false);
    return (_ArrayNode(count, _cloneAndSetNode(array, idx, newNode)), added);
  }

  @override
  _INode? without(int shift, int hash, Object? key) {
    final idx = _maskIdx(hash, shift);
    final node = array[idx];
    if (node == null) return this;

    final newNode = node.without(shift + _bits, hash, key);
    if (identical(newNode, node)) return this;

    if (newNode == null) {
      if (count <= 8) return _pack(idx);
      return _ArrayNode(count - 1, _cloneAndSetNode(array, idx, null));
    }
    return _ArrayNode(count, _cloneAndSetNode(array, idx, newNode));
  }

  /// Pack back down to a BitmapIndexedNode when shrinking below threshold.
  _BitmapIndexedNode _pack(int excludeIdx) {
    final newArray = List<Object?>.filled(2 * (count - 1), null);
    var j = 1;
    var bitmap = 0;
    for (var i = 0; i < excludeIdx; i++) {
      if (array[i] != null) {
        newArray[j] = array[i];
        bitmap |= 1 << i;
        j += 2;
      }
    }
    for (var i = excludeIdx + 1; i < array.length; i++) {
      if (array[i] != null) {
        newArray[j] = array[i];
        bitmap |= 1 << i;
        j += 2;
      }
    }
    return _BitmapIndexedNode(bitmap, newArray);
  }

  @override
  Object? find(int shift, int hash, Object? key, Object? notFound) {
    final idx = _maskIdx(hash, shift);
    final node = array[idx];
    if (node == null) return notFound;
    return node.find(shift + _bits, hash, key, notFound);
  }

  @override
  PHMEntry? findEntry(int shift, int hash, Object? key) {
    final idx = _maskIdx(hash, shift);
    final node = array[idx];
    if (node == null) return null;
    return node.findEntry(shift + _bits, hash, key);
  }

  @override
  void forEach(void Function(Object? key, Object? val) fn) {
    for (final node in array) {
      if (node != null) node.forEach(fn);
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════
// HashCollisionNode — keys with the same hash
// ═══════════════════════════════════════════════════════════════════════

class _HashCollisionNode implements _INode {
  final int hash;
  int count;
  List<Object?> array; // [key0, val0, key1, val1, ...]

  _HashCollisionNode(this.hash, this.count, this.array);

  int _findIndex(Object? key) {
    for (var i = 0; i < 2 * count; i += 2) {
      if (_equiv(key, array[i])) return i;
    }
    return -1;
  }

  @override
  (_INode, bool) assoc(int shift, int hash, Object? key, Object? val) {
    if (hash == this.hash) {
      final idx = _findIndex(key);
      if (idx != -1) {
        if (identical(array[idx + 1], val)) return (this, false);
        return (_HashCollisionNode(hash, count, _cloneAndSet(array, idx + 1, val)), false);
      }
      // Add new entry
      final newArray = List<Object?>.filled(2 * (count + 1), null);
      for (var i = 0; i < 2 * count; i++) {
        newArray[i] = array[i];
      }
      newArray[2 * count] = key;
      newArray[2 * count + 1] = val;
      return (_HashCollisionNode(hash, count + 1, newArray), true);
    }
    // Different hash — nest in a BitmapIndexedNode
    final (node, added) = _BitmapIndexedNode(_bitpos(this.hash, shift), <Object?>[null, this])
        .assoc(shift, hash, key, val);
    return (node, added);
  }

  @override
  _INode? without(int shift, int hash, Object? key) {
    final idx = _findIndex(key);
    if (idx == -1) return this;
    if (count == 1) return null;
    return _HashCollisionNode(hash, count - 1, _removePair(array, idx ~/ 2));
  }

  @override
  Object? find(int shift, int hash, Object? key, Object? notFound) {
    final idx = _findIndex(key);
    if (idx < 0) return notFound;
    return array[idx + 1];
  }

  @override
  PHMEntry? findEntry(int shift, int hash, Object? key) {
    final idx = _findIndex(key);
    if (idx < 0) return null;
    return PHMEntry(array[idx], array[idx + 1]);
  }

  @override
  void forEach(void Function(Object? key, Object? val) fn) {
    for (var i = 0; i < 2 * count; i += 2) {
      fn(array[i], array[i + 1]);
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════
// PersistentHashMap
// ═══════════════════════════════════════════════════════════════════════

class PersistentHashMap {
  final int _count;
  final _INode? _root;
  final bool _hasNull;
  final Object? _nullValue;

  static final PersistentHashMap _empty = PersistentHashMap._(0, null, false, null);

  PersistentHashMap._(this._count, this._root, this._hasNull, this._nullValue);

  factory PersistentHashMap.empty() => _empty;

  factory PersistentHashMap.from(Map<Object?, Object?> map) {
    var m = _empty;
    for (final e in map.entries) {
      m = m.assoc(e.key, e.value);
    }
    return m;
  }

  int get length => _count;
  bool get isEmpty => _count == 0;
  bool get isNotEmpty => _count != 0;

  // ─── assoc ─────────────────────────────────────────────────────────

  PersistentHashMap assoc(Object? key, Object? val) {
    if (key == null) {
      if (_hasNull && identical(val, _nullValue)) return this;
      return PersistentHashMap._(
        _hasNull ? _count : _count + 1,
        _root,
        true,
        val,
      );
    }
    final root = _root ?? _BitmapIndexedNode.empty;
    final (newRoot, added) = root.assoc(0, key.hashCode, key, val);
    if (identical(newRoot, root)) return this;
    return PersistentHashMap._(
      added ? _count + 1 : _count,
      newRoot,
      _hasNull,
      _nullValue,
    );
  }

  // ─── get ───────────────────────────────────────────────────────────

  Object? get(Object? key, [Object? notFound]) {
    if (key == null) return _hasNull ? _nullValue : notFound;
    if (_root == null) return notFound;
    return _root!.find(0, key.hashCode, key, notFound);
  }

  // ─── dissoc ────────────────────────────────────────────────────────

  PersistentHashMap dissoc(Object? key) {
    if (key == null) {
      if (!_hasNull) return this;
      return PersistentHashMap._(_count - 1, _root, false, null);
    }
    if (_root == null) return this;
    final newRoot = _root!.without(0, key.hashCode, key);
    if (identical(newRoot, _root)) return this;
    return PersistentHashMap._(_count - 1, newRoot, _hasNull, _nullValue);
  }

  // ─── containsKey ──────────────────────────────────────────────────

  bool containsKey(Object? key) {
    if (key == null) return _hasNull;
    if (_root == null) return false;
    return _root!.find(0, key.hashCode, key, _notFound) != _notFound;
  }

  // ─── find ──────────────────────────────────────────────────────────

  PHMEntry? find(Object? key) {
    if (key == null) {
      return _hasNull ? PHMEntry(null, _nullValue) : null;
    }
    if (_root == null) return null;
    return _root!.findEntry(0, key.hashCode, key);
  }

  // ─── keys / vals / entries ─────────────────────────────────────────

  Iterable<Object?> get keys sync* {
    if (_hasNull) yield null;
    if (_root != null) {
      final result = <Object?>[];
      _root!.forEach((k, v) => result.add(k));
      yield* result;
    }
  }

  Iterable<Object?> get vals sync* {
    if (_hasNull) yield _nullValue;
    if (_root != null) {
      final result = <Object?>[];
      _root!.forEach((k, v) => result.add(v));
      yield* result;
    }
  }

  Iterable<PHMEntry> get entries sync* {
    if (_hasNull) yield PHMEntry(null, _nullValue);
    if (_root != null) {
      final result = <PHMEntry>[];
      _root!.forEach((k, v) => result.add(PHMEntry(k, v)));
      yield* result;
    }
  }

  // ─── merge ─────────────────────────────────────────────────────────

  PersistentHashMap merge(PersistentHashMap other) {
    var result = this;
    for (final e in other.entries) {
      result = result.assoc(e.key, e.value);
    }
    return result;
  }

  // ─── toMap ─────────────────────────────────────────────────────────

  Map<Object?, Object?> toMap() {
    final result = <Object?, Object?>{};
    for (final e in entries) {
      result[e.key] = e.value;
    }
    return result;
  }

  // ─── equality ──────────────────────────────────────────────────────

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PersistentHashMap) return false;
    if (_count != other._count) return false;
    // Check all entries from this exist in other with same value
    for (final e in entries) {
      final otherVal = other.get(e.key, _notFound);
      if (otherVal == _notFound) return false;
      if (e.value != otherVal) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    var hash = 0;
    for (final e in entries) {
      hash += (e.key?.hashCode ?? 0) ^ (e.value?.hashCode ?? 0);
    }
    return hash;
  }

  @override
  String toString() {
    final buf = StringBuffer('{');
    var first = true;
    for (final e in entries) {
      if (!first) buf.write(', ');
      buf.write('${e.key}: ${e.value}');
      first = false;
    }
    buf.write('}');
    return buf.toString();
  }
}

// ═══════════════════════════════════════════════════════════════════════
// Utilities
// ═══════════════════════════════════════════════════════════════════════

bool _equiv(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  return a == b;
}

List<Object?> _cloneAndSet(List<Object?> array, int i, Object? val) {
  final clone = List<Object?>.of(array);
  clone[i] = val;
  return clone;
}

List<_INode?> _cloneAndSetNode(List<_INode?> array, int i, _INode? val) {
  final clone = List<_INode?>.of(array);
  clone[i] = val;
  return clone;
}

List<Object?> _removePair(List<Object?> array, int idx) {
  final newArray = List<Object?>.filled(array.length - 2, null);
  for (var i = 0; i < 2 * idx; i++) {
    newArray[i] = array[i];
  }
  for (var i = 2 * (idx + 1); i < array.length; i++) {
    newArray[i - 2] = array[i];
  }
  return newArray;
}

_INode _createNode(int shift, Object? key1, Object? val1, int hash2, Object? key2, Object? val2) {
  final hash1 = key1.hashCode;
  if (hash1 == hash2) {
    return _HashCollisionNode(hash1, 2, [key1, val1, key2, val2]);
  }
  final (node1, _) = _BitmapIndexedNode.empty.assoc(shift, hash1, key1, val1);
  final (node2, _) = node1.assoc(shift, hash2, key2, val2);
  return node2;
}
