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

/// Mutable box for signaling leaf addition/removal in transient ops.
class _Box {
  Object? val;
}

abstract class _INode {
  /// Returns (newNode, addedLeaf) — addedLeaf is true if a new entry was added.
  (_INode, bool) assoc(int shift, int hash, Object? key, Object? val);

  /// Transient assoc — mutates in-place when edit token matches.
  _INode tAssoc(Object edit, int shift, int hash, Object? key, Object? val, _Box addedLeaf);

  /// Returns new node, or null if this node should be removed.
  _INode? without(int shift, int hash, Object? key);

  /// Transient without — mutates in-place when edit token matches.
  _INode? tWithout(Object edit, int shift, int hash, Object? key, _Box removedLeaf);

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
  static final _BitmapIndexedNode empty = _BitmapIndexedNode(null, 0, []);

  Object? edit;
  int bitmap;
  List<Object?> array; // [key0, val0, key1, val1, ...] or [null, subNode, ...]

  _BitmapIndexedNode(this.edit, this.bitmap, this.array);

  int _index(int bit) => _bitCount(bitmap & (bit - 1));

  _BitmapIndexedNode _ensureEditable(Object edit) {
    if (identical(this.edit, edit)) return this;
    final n = _bitCount(bitmap);
    // Allocate with room for growth
    final newArray = List<Object?>.filled(n >= 0 ? 2 * (n + 1) : 4, null);
    for (var i = 0; i < 2 * n; i++) {
      newArray[i] = array[i];
    }
    return _BitmapIndexedNode(edit, bitmap, newArray);
  }

  _BitmapIndexedNode _editAndSet(Object edit, int i, Object? a) {
    final editable = _ensureEditable(edit);
    editable.array[i] = a;
    return editable;
  }

  _BitmapIndexedNode _editAndSet2(Object edit, int i, Object? a, int j, Object? b) {
    final editable = _ensureEditable(edit);
    editable.array[i] = a;
    editable.array[j] = b;
    return editable;
  }

  _BitmapIndexedNode? _editAndRemovePair(Object edit, int bit, int i) {
    if (bitmap == bit) return null;
    final editable = _ensureEditable(edit);
    editable.bitmap ^= bit;
    final len = editable.array.length;
    for (var j = 2 * (i + 1); j < len; j++) {
      editable.array[j - 2] = editable.array[j];
    }
    editable.array[len - 2] = null;
    editable.array[len - 1] = null;
    return editable;
  }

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
        return (_BitmapIndexedNode(null, bitmap, _cloneAndSet(array, 2 * idx + 1, newNode)), added);
      }

      if (_equiv(key, keyOrNull)) {
        // Same key — update value
        if (identical(val, valOrNode)) return (this, false);
        return (_BitmapIndexedNode(null, bitmap, _cloneAndSet(array, 2 * idx + 1, val)), false);
      }

      // Hash collision at this level — create sub-node
      final subNode = _createNode(shift + _bits, keyOrNull, valOrNode, hash, key, val);
      final newArray = List<Object?>.of(array);
      newArray[2 * idx] = null;
      newArray[2 * idx + 1] = subNode;
      return (_BitmapIndexedNode(null, bitmap, newArray), true);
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
      return (_ArrayNode(null, n + 1, nodes), true);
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
    return (_BitmapIndexedNode(null, bitmap | bit, newArray), true);
  }

  @override
  _INode tAssoc(Object edit, int shift, int hash, Object? key, Object? val, _Box addedLeaf) {
    final bit = _bitpos(hash, shift);
    final idx = _index(bit);

    if ((bitmap & bit) != 0) {
      final keyOrNull = array[2 * idx];
      final valOrNode = array[2 * idx + 1];

      if (keyOrNull == null) {
        final node = valOrNode as _INode;
        final newNode = node.tAssoc(edit, shift + _bits, hash, key, val, addedLeaf);
        if (identical(newNode, node)) return this;
        return _editAndSet(edit, 2 * idx + 1, newNode);
      }

      if (_equiv(key, keyOrNull)) {
        if (identical(val, valOrNode)) return this;
        return _editAndSet(edit, 2 * idx + 1, val);
      }

      addedLeaf.val = addedLeaf;
      return _editAndSet2(edit, 2 * idx, null, 2 * idx + 1,
          _createNode(shift + _bits, keyOrNull, valOrNode, hash, key, val));
    }

    // New entry
    final n = _bitCount(bitmap);
    if (n * 2 < array.length) {
      // Room in array — insert in-place
      addedLeaf.val = addedLeaf;
      final editable = _ensureEditable(edit);
      // Shift elements right
      for (var i = 2 * n - 1; i >= 2 * idx; i--) {
        editable.array[i + 2] = editable.array[i];
      }
      editable.array[2 * idx] = key;
      editable.array[2 * idx + 1] = val;
      editable.bitmap |= bit;
      return editable;
    }

    if (n >= 16) {
      // Promote to ArrayNode
      final nodes = List<_INode?>.filled(_width, null);
      final jdx = _maskIdx(hash, shift);
      final leafFlag = _Box();
      nodes[jdx] = _BitmapIndexedNode.empty.tAssoc(edit, shift + _bits, hash, key, val, leafFlag);
      var j = 0;
      for (var i = 0; i < _width; i++) {
        if (((bitmap >>> i) & 1) != 0) {
          if (array[j] == null) {
            nodes[i] = array[j + 1] as _INode;
          } else {
            nodes[i] = _BitmapIndexedNode.empty
                .tAssoc(edit, shift + _bits, array[j].hashCode, array[j], array[j + 1], _Box());
          }
          j += 2;
        }
      }
      addedLeaf.val = addedLeaf;
      return _ArrayNode(edit, n + 1, nodes);
    }

    // No room — create new larger array
    final newArray = List<Object?>.filled(2 * (n + 4), null);
    for (var i = 0; i < 2 * idx; i++) {
      newArray[i] = array[i];
    }
    newArray[2 * idx] = key;
    newArray[2 * idx + 1] = val;
    for (var i = 2 * idx; i < 2 * n; i++) {
      newArray[i + 2] = array[i];
    }
    addedLeaf.val = addedLeaf;
    final editable = _ensureEditable(edit);
    editable.array = newArray;
    editable.bitmap |= bit;
    return editable;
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
        return _BitmapIndexedNode(null, bitmap, _cloneAndSet(array, 2 * idx + 1, newNode));
      }
      if (bitmap == bit) return null;
      return _BitmapIndexedNode(null, bitmap ^ bit, _removePair(array, idx));
    }

    if (_equiv(key, keyOrNull)) {
      if (bitmap == bit) return null;
      return _BitmapIndexedNode(null, bitmap ^ bit, _removePair(array, idx));
    }
    return this;
  }

  @override
  _INode? tWithout(Object edit, int shift, int hash, Object? key, _Box removedLeaf) {
    final bit = _bitpos(hash, shift);
    if ((bitmap & bit) == 0) return this;

    final idx = _index(bit);
    final keyOrNull = array[2 * idx];
    final valOrNode = array[2 * idx + 1];

    if (keyOrNull == null) {
      final node = valOrNode as _INode;
      final newNode = node.tWithout(edit, shift + _bits, hash, key, removedLeaf);
      if (identical(newNode, node)) return this;
      if (newNode != null) return _editAndSet(edit, 2 * idx + 1, newNode);
      if (bitmap == bit) return null;
      removedLeaf.val = removedLeaf;
      return _editAndRemovePair(edit, bit, idx);
    }

    if (_equiv(key, keyOrNull)) {
      removedLeaf.val = removedLeaf;
      return _editAndRemovePair(edit, bit, idx);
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
  Object? edit;
  int count;
  final List<_INode?> array; // length 32

  _ArrayNode(this.edit, this.count, this.array);

  _ArrayNode _ensureEditable(Object edit) {
    if (identical(this.edit, edit)) return this;
    return _ArrayNode(edit, count, List<_INode?>.of(array));
  }

  _ArrayNode _editAndSet(Object edit, int i, _INode? n) {
    final editable = _ensureEditable(edit);
    editable.array[i] = n;
    return editable;
  }

  @override
  (_INode, bool) assoc(int shift, int hash, Object? key, Object? val) {
    final idx = _maskIdx(hash, shift);
    final node = array[idx];

    if (node == null) {
      final (newNode, _) =
          _BitmapIndexedNode.empty.assoc(shift + _bits, hash, key, val);
      return (_ArrayNode(null, count + 1, _cloneAndSetNode(array, idx, newNode)), true);
    }

    final (newNode, added) = node.assoc(shift + _bits, hash, key, val);
    if (identical(newNode, node)) return (this, false);
    return (_ArrayNode(null, count, _cloneAndSetNode(array, idx, newNode)), added);
  }

  @override
  _INode tAssoc(Object edit, int shift, int hash, Object? key, Object? val, _Box addedLeaf) {
    final idx = _maskIdx(hash, shift);
    final node = array[idx];

    if (node == null) {
      final newNode = _BitmapIndexedNode.empty.tAssoc(edit, shift + _bits, hash, key, val, addedLeaf);
      final editable = _editAndSet(edit, idx, newNode);
      editable.count++;
      return editable;
    }

    final newNode = node.tAssoc(edit, shift + _bits, hash, key, val, addedLeaf);
    if (identical(newNode, node)) return this;
    return _editAndSet(edit, idx, newNode);
  }

  @override
  _INode? without(int shift, int hash, Object? key) {
    final idx = _maskIdx(hash, shift);
    final node = array[idx];
    if (node == null) return this;

    final newNode = node.without(shift + _bits, hash, key);
    if (identical(newNode, node)) return this;

    if (newNode == null) {
      if (count <= 8) return _pack(null, idx);
      return _ArrayNode(null, count - 1, _cloneAndSetNode(array, idx, null));
    }
    return _ArrayNode(null, count, _cloneAndSetNode(array, idx, newNode));
  }

  @override
  _INode? tWithout(Object edit, int shift, int hash, Object? key, _Box removedLeaf) {
    final idx = _maskIdx(hash, shift);
    final node = array[idx];
    if (node == null) return this;

    final newNode = node.tWithout(edit, shift + _bits, hash, key, removedLeaf);
    if (identical(newNode, node)) return this;

    if (newNode == null) {
      if (count <= 8) return _pack(edit, idx);
      final editable = _editAndSet(edit, idx, null);
      editable.count--;
      return editable;
    }
    return _editAndSet(edit, idx, newNode);
  }

  /// Pack back down to a BitmapIndexedNode when shrinking below threshold.
  _BitmapIndexedNode _pack(Object? edit, int excludeIdx) {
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
    return _BitmapIndexedNode(edit, bitmap, newArray);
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
  Object? edit;
  final int hash;
  int count;
  List<Object?> array; // [key0, val0, key1, val1, ...]

  _HashCollisionNode(this.edit, this.hash, this.count, this.array);

  int _findIndex(Object? key) {
    for (var i = 0; i < 2 * count; i += 2) {
      if (_equiv(key, array[i])) return i;
    }
    return -1;
  }

  _HashCollisionNode _ensureEditable(Object edit) {
    if (identical(this.edit, edit)) return this;
    final newArray = List<Object?>.filled(2 * (count + 1), null);
    for (var i = 0; i < 2 * count; i++) {
      newArray[i] = array[i];
    }
    return _HashCollisionNode(edit, hash, count, newArray);
  }

  _HashCollisionNode _editAndSet(Object edit, int i, Object? val) {
    final editable = _ensureEditable(edit);
    editable.array[i] = val;
    return editable;
  }

  @override
  (_INode, bool) assoc(int shift, int hash, Object? key, Object? val) {
    if (hash == this.hash) {
      final idx = _findIndex(key);
      if (idx != -1) {
        if (identical(array[idx + 1], val)) return (this, false);
        return (_HashCollisionNode(null, hash, count, _cloneAndSet(array, idx + 1, val)), false);
      }
      // Add new entry
      final newArray = List<Object?>.filled(2 * (count + 1), null);
      for (var i = 0; i < 2 * count; i++) {
        newArray[i] = array[i];
      }
      newArray[2 * count] = key;
      newArray[2 * count + 1] = val;
      return (_HashCollisionNode(null, hash, count + 1, newArray), true);
    }
    // Different hash — nest in a BitmapIndexedNode
    final (node, added) = _BitmapIndexedNode(null, _bitpos(this.hash, shift), <Object?>[null, this])
        .assoc(shift, hash, key, val);
    return (node, added);
  }

  @override
  _INode tAssoc(Object edit, int shift, int hash, Object? key, Object? val, _Box addedLeaf) {
    if (hash == this.hash) {
      final idx = _findIndex(key);
      if (idx != -1) {
        if (identical(array[idx + 1], val)) return this;
        return _editAndSet(edit, idx + 1, val);
      }
      // Add new entry
      if (array.length > 2 * count) {
        // Room in array
        addedLeaf.val = addedLeaf;
        final editable = _ensureEditable(edit);
        editable.array[2 * count] = key;
        editable.array[2 * count + 1] = val;
        editable.count++;
        return editable;
      }
      final newArray = List<Object?>.filled(array.length + 2, null);
      for (var i = 0; i < array.length; i++) {
        newArray[i] = array[i];
      }
      newArray[array.length] = key;
      newArray[array.length + 1] = val;
      addedLeaf.val = addedLeaf;
      return _HashCollisionNode(edit, hash, count + 1, newArray);
    }
    // Different hash — nest
    return _BitmapIndexedNode(edit, _bitpos(this.hash, shift), <Object?>[null, this, null, null])
        .tAssoc(edit, shift, hash, key, val, addedLeaf);
  }

  @override
  _INode? without(int shift, int hash, Object? key) {
    final idx = _findIndex(key);
    if (idx == -1) return this;
    if (count == 1) return null;
    return _HashCollisionNode(null, hash, count - 1, _removePair(array, idx ~/ 2));
  }

  @override
  _INode? tWithout(Object edit, int shift, int hash, Object? key, _Box removedLeaf) {
    final idx = _findIndex(key);
    if (idx == -1) return this;
    removedLeaf.val = removedLeaf;
    if (count == 1) return null;
    final editable = _ensureEditable(edit);
    editable.array[idx] = editable.array[2 * count - 2];
    editable.array[idx + 1] = editable.array[2 * count - 1];
    editable.array[2 * count - 2] = null;
    editable.array[2 * count - 1] = null;
    editable.count--;
    return editable;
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

  // ─── transient ────────────────────────────────────────────────────

  TransientHashMap asTransient() => TransientHashMap._(this);
}

// ═══════════════════════════════════════════════════════════════════════
// TransientHashMap — mutable builder, O(1) amortized assoc/without
// ═══════════════════════════════════════════════════════════════════════

class TransientHashMap {
  Object? _edit;
  _INode? _root;
  int _count;
  bool _hasNull;
  Object? _nullValue;
  final _Box _leafFlag = _Box();

  TransientHashMap._(PersistentHashMap phm)
      : _edit = Object(),
        _root = phm._root,
        _count = phm._count,
        _hasNull = phm._hasNull,
        _nullValue = phm._nullValue;

  void _ensureEditable() {
    if (_edit == null) {
      throw StateError('Transient used after persistent! call');
    }
  }

  int get length => _count;

  Object? get(Object? key, [Object? notFound]) {
    _ensureEditable();
    if (key == null) return _hasNull ? _nullValue : notFound;
    if (_root == null) return notFound;
    return _root!.find(0, key.hashCode, key, notFound);
  }

  bool containsKey(Object? key) {
    _ensureEditable();
    if (key == null) return _hasNull;
    if (_root == null) return false;
    return _root!.find(0, key.hashCode, key, _notFound) != _notFound;
  }

  TransientHashMap assoc(Object? key, Object? val) {
    _ensureEditable();
    if (key == null) {
      if (!identical(_nullValue, val)) _nullValue = val;
      if (!_hasNull) {
        _count++;
        _hasNull = true;
      }
      return this;
    }
    _leafFlag.val = null;
    final root = _root ?? _BitmapIndexedNode.empty;
    final newRoot = root.tAssoc(_edit!, 0, key.hashCode, key, val, _leafFlag);
    if (!identical(newRoot, _root)) _root = newRoot;
    if (_leafFlag.val != null) _count++;
    return this;
  }

  TransientHashMap without(Object? key) {
    _ensureEditable();
    if (key == null) {
      if (!_hasNull) return this;
      _hasNull = false;
      _nullValue = null;
      _count--;
      return this;
    }
    if (_root == null) return this;
    _leafFlag.val = null;
    final newRoot = _root!.tWithout(_edit!, 0, key.hashCode, key, _leafFlag);
    if (!identical(newRoot, _root)) _root = newRoot;
    if (_leafFlag.val != null) _count--;
    return this;
  }

  PersistentHashMap persistent() {
    _ensureEditable();
    _edit = null;
    return PersistentHashMap._(_count, _root, _hasNull, _nullValue);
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
    return _HashCollisionNode(null, hash1, 2, [key1, val1, key2, val2]);
  }
  final (node1, _) = _BitmapIndexedNode.empty.assoc(shift, hash1, key1, val1);
  final (node2, _) = node1.assoc(shift, hash2, key2, val2);
  return node2;
}
