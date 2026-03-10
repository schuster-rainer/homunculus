/// PersistentVector — 32-way branching trie with tail optimization.
///
/// Ported from Clojure JVM's PersistentVector.java.
/// O(log₃₂ n) ≈ O(1) for nth, assoc, conj, pop.
/// Structural sharing: only the path from root to modified leaf is copied.

const int _bits = 5;
const int _width = 1 << _bits; // 32
const int _mask = _width - 1; // 0x1f

class VectorNode {
  Object? edit; // non-null = owned by a transient, null = immutable
  final List<Object?> array;

  VectorNode(this.edit, this.array);

  VectorNode.empty([this.edit]) : array = List<Object?>.filled(_width, null);
}

class PersistentVector extends Iterable<Object?> {
  final int _count;
  final int _shift;
  final VectorNode _root;
  final List<Object?> _tail;

  static final VectorNode _emptyNode = VectorNode(null, List<Object?>.filled(_width, null));
  static final PersistentVector _empty = PersistentVector(0, _bits, _emptyNode, []);

  PersistentVector(this._count, this._shift, this._root, this._tail);

  factory PersistentVector.empty() => _empty;

  factory PersistentVector.from(List<Object?> items) {
    var v = _empty;
    for (final item in items) {
      v = v.conj(item);
    }
    return v;
  }

  int get length => _count;

  @override
  bool get isEmpty => _count == 0;

  @override
  bool get isNotEmpty => _count != 0;

  VectorNode get root => _root;

  // ─── nth ───────────────────────────────────────────────────────────

  Object? operator [](int i) {
    if (i < 0 || i >= _count) {
      throw RangeError.index(i, this, 'index', null, _count);
    }
    final node = _arrayFor(i);
    return node[i & _mask];
  }

  /// nth with default — returns [notFound] if index is out of bounds.
  Object? nth(int i, [Object? notFound]) {
    if (i < 0 || i >= _count) return notFound;
    final node = _arrayFor(i);
    return node[i & _mask];
  }

  /// Returns the leaf array containing element at index [i].
  List<Object?> _arrayFor(int i) {
    if (i >= _tailoff()) return _tail;
    var node = _root;
    for (var level = _shift; level > 0; level -= _bits) {
      node = node.array[(i >>> level) & _mask] as VectorNode;
    }
    return node.array;
  }

  int _tailoff() {
    if (_count < _width) return 0;
    return ((_count - 1) >>> _bits) << _bits;
  }

  // ─── conj ──────────────────────────────────────────────────────────

  PersistentVector conj(Object? val) {
    // Room in tail?
    if (_count - _tailoff() < _width) {
      final newTail = List<Object?>.of(_tail)..add(val);
      return PersistentVector(_count + 1, _shift, _root, newTail);
    }
    // Tail is full — push into trie
    final tailNode = VectorNode(null, List<Object?>.of(_tail));
    var newShift = _shift;
    VectorNode newRoot;
    // Overflow root?
    if ((_count >>> _bits) > (1 << _shift)) {
      newRoot = VectorNode.empty();
      newRoot.array[0] = _root;
      newRoot.array[1] = _newPath(_shift, tailNode);
      newShift += _bits;
    } else {
      newRoot = _pushTail(_shift, _root, tailNode);
    }
    return PersistentVector(_count + 1, newShift, newRoot, [val]);
  }

  VectorNode _pushTail(int level, VectorNode parent, VectorNode tailNode) {
    final subidx = ((_count - 1) >>> level) & _mask;
    final newArray = List<Object?>.of(parent.array);
    if (level == _bits) {
      // Leaf level — insert tail node
      newArray[subidx] = tailNode;
    } else {
      final child = parent.array[subidx];
      if (child != null) {
        newArray[subidx] = _pushTail(level - _bits, child as VectorNode, tailNode);
      } else {
        newArray[subidx] = _newPath(level - _bits, tailNode);
      }
    }
    return VectorNode(null, newArray);
  }

  static VectorNode _newPath(int level, VectorNode node) {
    if (level == 0) return node;
    final ret = VectorNode.empty();
    ret.array[0] = _newPath(level - _bits, node);
    return ret;
  }

  // ─── assoc ─────────────────────────────────────────────────────────

  PersistentVector assoc(int i, Object? val) {
    if (i < 0 || i > _count) {
      throw RangeError('Index out of bounds: $i');
    }
    if (i == _count) return conj(val);
    if (i >= _tailoff()) {
      final newTail = List<Object?>.of(_tail);
      newTail[i & _mask] = val;
      return PersistentVector(_count, _shift, _root, newTail);
    }
    return PersistentVector(_count, _shift, _doAssoc(_shift, _root, i, val), _tail);
  }

  static VectorNode _doAssoc(int level, VectorNode node, int i, Object? val) {
    final newArray = List<Object?>.of(node.array);
    if (level == 0) {
      newArray[i & _mask] = val;
    } else {
      final subidx = (i >>> level) & _mask;
      newArray[subidx] = _doAssoc(level - _bits, node.array[subidx] as VectorNode, i, val);
    }
    return VectorNode(null, newArray);
  }

  // ─── peek ──────────────────────────────────────────────────────────

  Object? peek() {
    if (_count == 0) return null;
    return this[_count - 1];
  }

  // ─── pop ───────────────────────────────────────────────────────────

  PersistentVector pop() {
    if (_count == 0) {
      throw StateError("Can't pop empty vector");
    }
    if (_count == 1) return _empty;
    // More than 1 element in tail — just shrink it
    if (_count - _tailoff() > 1) {
      final newTail = List<Object?>.of(_tail)..removeLast();
      return PersistentVector(_count - 1, _shift, _root, newTail);
    }
    // Tail has exactly 1 element — pop from trie to get new tail
    final newTail = _arrayFor(_count - 2);
    var newRoot = _popTail(_shift, _root);
    var newShift = _shift;
    if (newRoot == null) {
      newRoot = _emptyNode;
    }
    if (_shift > _bits && newRoot.array[1] == null) {
      newRoot = newRoot.array[0] as VectorNode;
      newShift -= _bits;
    }
    return PersistentVector(_count - 1, newShift, newRoot, List<Object?>.of(newTail));
  }

  VectorNode? _popTail(int level, VectorNode node) {
    final subidx = ((_count - 2) >>> level) & _mask;
    if (level > _bits) {
      final newChild = _popTail(level - _bits, node.array[subidx] as VectorNode);
      if (newChild == null && subidx == 0) return null;
      final newArray = List<Object?>.of(node.array);
      newArray[subidx] = newChild;
      return VectorNode(null, newArray);
    } else if (subidx == 0) {
      return null;
    } else {
      final newArray = List<Object?>.of(node.array);
      newArray[subidx] = null;
      return VectorNode(null, newArray);
    }
  }

  // ─── subvec ────────────────────────────────────────────────────────

  PersistentVector subvec(int start, int end) {
    if (start < 0 || end > _count || start > end) {
      throw RangeError('subvec range [$start, $end) out of bounds for length $_count');
    }
    if (start == end) return _empty;
    // Simple implementation: build new vector from elements
    var v = _empty;
    for (var i = start; i < end; i++) {
      v = v.conj(this[i]);
    }
    return v;
  }

  // ─── toList ────────────────────────────────────────────────────────

  @override
  List<Object?> toList({bool growable = true}) {
    final result = <Object?>[];
    for (final item in this) {
      result.add(item);
    }
    return result;
  }

  // ─── iterator ──────────────────────────────────────────────────────

  @override
  Iterator<Object?> get iterator => _PersistentVectorIterator(this);

  // ─── equality ──────────────────────────────────────────────────────

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PersistentVector) return false;
    if (_count != other._count) return false;
    for (var i = 0; i < _count; i++) {
      final a = this[i];
      final b = other[i];
      if (a != b) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    var hash = 1;
    for (var i = 0; i < _count; i++) {
      hash = 31 * hash + (this[i]?.hashCode ?? 0);
    }
    return hash;
  }

  @override
  String toString() {
    final buf = StringBuffer('[');
    for (var i = 0; i < _count; i++) {
      if (i > 0) buf.write(' ');
      buf.write(this[i]);
    }
    buf.write(']');
    return buf.toString();
  }

  // ─── transient ────────────────────────────────────────────────────

  TransientVector asTransient() => TransientVector._(this);
}

// ═══════════════════════════════════════════════════════════════════════
// TransientVector — mutable builder, O(1) amortized conj/assoc/pop
// ═══════════════════════════════════════════════════════════════════════

class TransientVector {
  Object? _edit; // non-null = editable, null = frozen
  int _count;
  int _shift;
  VectorNode _root;
  List<Object?> _tail;

  TransientVector._(PersistentVector pv)
      : _edit = Object(),
        _count = pv._count,
        _shift = pv._shift,
        _root = _editableRoot(pv._root),
        _tail = _editableTail(pv._tail);

  static VectorNode _editableRoot(VectorNode node) =>
      VectorNode(Object(), List<Object?>.of(node.array));

  static List<Object?> _editableTail(List<Object?> tail) {
    final ret = List<Object?>.filled(_width, null);
    for (var i = 0; i < tail.length; i++) {
      ret[i] = tail[i];
    }
    return ret;
  }

  void _ensureEditable() {
    if (_edit == null) {
      throw StateError('Transient used after persistent! call');
    }
  }

  VectorNode _ensureEditableNode(VectorNode node) {
    if (identical(node.edit, _edit)) return node;
    return VectorNode(_edit, List<Object?>.of(node.array));
  }

  int get length => _count;

  Object? operator [](int i) {
    _ensureEditable();
    if (i < 0 || i >= _count) {
      throw RangeError.index(i, this, 'index', null, _count);
    }
    final node = _arrayFor(i);
    return node[i & _mask];
  }

  List<Object?> _arrayFor(int i) {
    if (i >= _tailoff()) return _tail;
    var node = _root;
    for (var level = _shift; level > 0; level -= _bits) {
      node = node.array[(i >>> level) & _mask] as VectorNode;
    }
    return node.array;
  }

  List<Object?> _editableArrayFor(int i) {
    if (i >= _tailoff()) return _tail;
    var node = _root;
    for (var level = _shift; level > 0; level -= _bits) {
      node = _ensureEditableNode(node.array[(i >>> level) & _mask] as VectorNode);
    }
    return node.array;
  }

  int _tailoff() {
    if (_count < _width) return 0;
    return ((_count - 1) >>> _bits) << _bits;
  }

  // ─── conj ──────────────────────────────────────────────────────────

  TransientVector conj(Object? val) {
    _ensureEditable();
    final i = _count;
    // Room in tail?
    if (i - _tailoff() < _width) {
      _tail[i & _mask] = val;
      _count++;
      return this;
    }
    // Full tail — push into tree
    final tailNode = VectorNode(_edit, _tail);
    _tail = List<Object?>.filled(_width, null);
    _tail[0] = val;
    var newShift = _shift;
    VectorNode newRoot;
    // Overflow root?
    if ((_count >>> _bits) > (1 << _shift)) {
      newRoot = VectorNode(_edit, List<Object?>.filled(_width, null));
      newRoot.array[0] = _root;
      newRoot.array[1] = _newPath(_edit, _shift, tailNode);
      newShift += _bits;
    } else {
      newRoot = _pushTail(_shift, _root, tailNode);
    }
    _root = newRoot;
    _shift = newShift;
    _count++;
    return this;
  }

  VectorNode _pushTail(int level, VectorNode parent, VectorNode tailNode) {
    parent = _ensureEditableNode(parent);
    final subidx = ((_count - 1) >>> level) & _mask;
    if (level == _bits) {
      parent.array[subidx] = tailNode;
    } else {
      final child = parent.array[subidx];
      if (child != null) {
        parent.array[subidx] = _pushTail(level - _bits, child as VectorNode, tailNode);
      } else {
        parent.array[subidx] = _newPath(_edit, level - _bits, tailNode);
      }
    }
    return parent;
  }

  static VectorNode _newPath(Object? edit, int level, VectorNode node) {
    if (level == 0) return node;
    final ret = VectorNode(edit, List<Object?>.filled(_width, null));
    ret.array[0] = _newPath(edit, level - _bits, node);
    return ret;
  }

  // ─── assocN ────────────────────────────────────────────────────────

  TransientVector assocN(int i, Object? val) {
    _ensureEditable();
    if (i >= 0 && i < _count) {
      if (i >= _tailoff()) {
        _tail[i & _mask] = val;
        return this;
      }
      _root = _doAssoc(_shift, _root, i, val);
      return this;
    }
    if (i == _count) return conj(val);
    throw RangeError('Index out of bounds: $i');
  }

  VectorNode _doAssoc(int level, VectorNode node, int i, Object? val) {
    node = _ensureEditableNode(node);
    if (level == 0) {
      node.array[i & _mask] = val;
    } else {
      final subidx = (i >>> level) & _mask;
      node.array[subidx] = _doAssoc(level - _bits, node.array[subidx] as VectorNode, i, val);
    }
    return node;
  }

  // ─── pop ───────────────────────────────────────────────────────────

  TransientVector pop() {
    _ensureEditable();
    if (_count == 0) {
      throw StateError("Can't pop empty vector");
    }
    if (_count == 1) {
      _count = 0;
      return this;
    }
    final i = _count - 1;
    // Pop in tail?
    if ((i & _mask) > 0) {
      _count--;
      return this;
    }
    // Tail boundary — get new tail from trie
    final newTail = _editableArrayFor(_count - 2);
    var newRoot = _popTail(_shift, _root);
    var newShift = _shift;
    if (newRoot == null) {
      newRoot = VectorNode(_edit, List<Object?>.filled(_width, null));
    }
    if (_shift > _bits && newRoot.array[1] == null) {
      newRoot = _ensureEditableNode(newRoot.array[0] as VectorNode);
      newShift -= _bits;
    }
    _root = newRoot;
    _shift = newShift;
    _count--;
    _tail = newTail;
    return this;
  }

  VectorNode? _popTail(int level, VectorNode node) {
    node = _ensureEditableNode(node);
    final subidx = ((_count - 2) >>> level) & _mask;
    if (level > _bits) {
      final newChild = _popTail(level - _bits, node.array[subidx] as VectorNode);
      if (newChild == null && subidx == 0) return null;
      node.array[subidx] = newChild;
      return node;
    } else if (subidx == 0) {
      return null;
    } else {
      node.array[subidx] = null;
      return node;
    }
  }

  // ─── persistent ───────────────────────────────────────────────────

  PersistentVector persistent() {
    _ensureEditable();
    _edit = null; // Freeze — no more mutations
    final trimmedTail = List<Object?>.filled(_count - _tailoff(), null);
    for (var i = 0; i < trimmedTail.length; i++) {
      trimmedTail[i] = _tail[i];
    }
    return PersistentVector(_count, _shift, _root, trimmedTail);
  }
}

class _PersistentVectorIterator implements Iterator<Object?> {
  final PersistentVector _vec;
  int _index = -1;

  _PersistentVectorIterator(this._vec);

  @override
  Object? get current => _vec[_index];

  @override
  bool moveNext() {
    _index++;
    return _index < _vec.length;
  }
}
