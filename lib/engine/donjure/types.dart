// Donjure core types — Clojure-inspired persistent data structures.
//
// Phase 3: Backed by real persistent structures (32-way trie, HAMT).
// Structural sharing — conj/assoc/dissoc are O(log₃₂ n).

import 'evaluator.dart' show Closure, EvalException;
import 'persistent_vector.dart';
import 'persistent_hash_map.dart';
import 'persistent_hash_set.dart' as phs;

/// Interned keyword — self-evaluating, callable as map lookup.
///
/// `:foo` is a Keyword with namespace=null, name="foo".
/// `:ns/name` is a Keyword with namespace="ns", name="name".
///
/// Keywords are interned: exactly ONE `:foo` object exists.
/// Map lookup is pointer comparison, not string hashing.
class DjKeyword {
  final String? namespace;
  final String name;

  DjKeyword._(this.namespace, this.name);

  /// Intern table — one instance per keyword name.
  static final Map<String, DjKeyword> _interned = {};

  /// Creates or retrieves an interned keyword.
  /// [fullName] is the full keyword string without the leading `:`.
  /// e.g. `"foo"` or `"ns/name"`.
  factory DjKeyword(String fullName) {
    return _interned.putIfAbsent(fullName, () {
      final slash = fullName.indexOf('/');
      if (slash > 0 && slash < fullName.length - 1) {
        return DjKeyword._(
          fullName.substring(0, slash),
          fullName.substring(slash + 1),
        );
      }
      return DjKeyword._(null, fullName);
    });
  }

  /// The full qualified name (e.g. "foo" or "ns/name").
  String get qualifiedName =>
      namespace != null ? '$namespace/$name' : name;

  @override
  String toString() => ':$qualifiedName';

  // Identity-based equality (interning guarantees this).
  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => qualifiedName.hashCode;
}

/// Donjure vector — persistent 32-way trie with tail optimization.
///
/// Structural sharing: conj/assoc/pop copy only the path to the leaf.
class DjVector {
  final PersistentVector _pv;

  DjVector._(this._pv);

  DjVector(List<Object?> items) : _pv = PersistentVector.from(items);
  DjVector.empty() : _pv = PersistentVector.empty();

  int get length => _pv.length;
  bool get isEmpty => _pv.isEmpty;

  Object? operator [](int index) => _pv[index];

  /// Returns a new vector with [value] appended (Clojure conj).
  DjVector conj(Object? value) => DjVector._(_pv.conj(value));

  /// Returns a new vector with [index] set to [value] (Clojure assoc).
  DjVector assoc(int index, Object? value) {
    if (index < 0 || index > _pv.length) {
      throw EvalException('index out of bounds', index);
    }
    return DjVector._(_pv.assoc(index, value));
  }

  /// Returns the last element (Clojure peek).
  Object? peek() => _pv.peek();

  /// Returns a new vector without the last element (Clojure pop).
  DjVector pop() => DjVector._(_pv.pop());

  /// Subvector from [start] to [end] (Clojure subvec).
  DjVector subvec(int start, [int? end]) =>
      DjVector._(_pv.subvec(start, end ?? _pv.length));

  /// nth with optional default (Clojure nth).
  Object? nth(int index, [Object? notFound]) => _pv.nth(index, notFound);

  List<Object?> toList() => _pv.toList();

  /// Creates a transient (mutable) builder from this vector.
  TransientVector asTransient() => _pv.asTransient();

  /// Creates a DjVector from a TransientVector result.
  static DjVector fromTransient(TransientVector tv) =>
      DjVector._(tv.persistent());

  @override
  String toString() {
    final buf = StringBuffer('[');
    for (var i = 0; i < _pv.length; i++) {
      if (i > 0) buf.write(' ');
      buf.write(_printValue(_pv[i]));
    }
    buf.write(']');
    return buf.toString();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DjVector) return false;
    return _pv == other._pv;
  }

  @override
  int get hashCode => _pv.hashCode;
}

/// Donjure hash map — persistent HAMT (Hash Array Mapped Trie).
///
/// Supports nil keys (like Clojure). Structural sharing.
class DjHashMap {
  final PersistentHashMap _phm;

  DjHashMap._(this._phm);

  DjHashMap(Map<Object?, Object?> entries)
      : _phm = PersistentHashMap.from(entries);
  DjHashMap.empty() : _phm = PersistentHashMap.empty();

  int get length => _phm.length;
  bool get isEmpty => _phm.isEmpty;

  /// Clojure get — nil key allowed, optional default.
  Object? get(Object? key, [Object? defaultValue]) =>
      _phm.get(key, defaultValue);

  /// Clojure contains? on map.
  bool containsKey(Object? key) => _phm.containsKey(key);

  /// Returns a new map with [key] set to [value] (Clojure assoc).
  DjHashMap assoc(Object? key, Object? value) =>
      DjHashMap._(_phm.assoc(key, value));

  /// Returns a new map without [key] (Clojure dissoc).
  DjHashMap dissoc(Object? key) => DjHashMap._(_phm.dissoc(key));

  /// Returns a new map merged with [other] (Clojure merge).
  DjHashMap merge(DjHashMap other) => DjHashMap._(_phm.merge(other._phm));

  Iterable<Object?> get keys => _phm.keys;
  Iterable<Object?> get values => _phm.vals;
  Iterable<PHMEntry> get entries => _phm.entries;

  /// Creates a transient (mutable) builder from this map.
  TransientHashMap asTransient() => _phm.asTransient();

  /// Creates a DjHashMap from a TransientHashMap result.
  static DjHashMap fromTransient(TransientHashMap tm) =>
      DjHashMap._(tm.persistent());

  @override
  String toString() {
    final pairs = <String>[];
    for (final e in _phm.entries) {
      pairs.add('${_printValue(e.key)} ${_printValue(e.value)}');
    }
    return '{${pairs.join(', ')}}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DjHashMap) return false;
    return _phm == other._phm;
  }

  @override
  int get hashCode => _phm.hashCode;
}

/// Donjure hash set — backed by PersistentHashMap.
///
/// Structural sharing. Supports nil elements.
class DjHashSet {
  final phs.PersistentHashSet _phs;

  DjHashSet._(this._phs);

  DjHashSet(Set<Object?> items)
      : _phs = phs.PersistentHashSet.from(items);
  DjHashSet.empty() : _phs = phs.PersistentHashSet.empty();

  int get length => _phs.length;
  bool get isEmpty => _phs.isEmpty;

  bool contains(Object? value) => _phs.contains(value);

  /// Returns a new set with [value] added (Clojure conj).
  DjHashSet conj(Object? value) => DjHashSet._(_phs.conj(value));

  /// Returns a new set without [value] (Clojure disj).
  DjHashSet disj(Object? value) => DjHashSet._(_phs.disj(value));

  Set<Object?> toSet() => _phs.toSet();

  @override
  String toString() {
    final items = <String>[];
    for (final elem in _phs.elements) {
      items.add(_printValue(elem));
    }
    return '#{${items.join(' ')}}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DjHashSet) return false;
    return _phs == other._phs;
  }

  @override
  int get hashCode => _phs.hashCode;
}

/// Donjure atom — mutable reference with watches.
class DjAtom {
  Object? _value;
  final Map<Object, Function> _watches = {};

  DjAtom(this._value);

  Object? get value => _value;

  Object? reset(Object? newVal) {
    final old = _value;
    _value = newVal;
    _notifyWatches(old, newVal);
    return newVal;
  }

  bool compareAndSet(Object? expected, Object? newVal) {
    if (_value != expected) return false;
    final old = _value;
    _value = newVal;
    _notifyWatches(old, newVal);
    return true;
  }

  void addWatch(Object key, Function f) {
    _watches[key] = f;
  }

  void removeWatch(Object key) {
    _watches.remove(key);
  }

  void _notifyWatches(Object? oldVal, Object? newVal) {
    for (final entry in _watches.entries) {
      Function.apply(entry.value, [entry.key, this, oldVal, newVal]);
    }
  }

  @override
  String toString() => '#<atom: ${_printValue(_value)}>';
}

/// Signal thrown by `recur` to rebind loop variables.
class RecurSignal {
  final List<Object?> args;
  RecurSignal(this.args);
}

/// Multi-arity function — dispatches on argument count.
class MultiFn {
  final String? name;
  final Map<int, Closure> _arities = {};
  Closure? _variadic;

  MultiFn(this.name);

  void addArity(Closure closure) {
    if (closure.hasRest) {
      _variadic = closure;
    } else {
      _arities[closure.fixedArgs] = closure;
    }
  }

  Closure resolve(int argCount) {
    final exact = _arities[argCount];
    if (exact != null) return exact;
    if (_variadic != null && argCount >= _variadic!.fixedArgs) return _variadic!;
    throw EvalException(
      'no matching arity $argCount for ${name ?? "fn"}',
      argCount,
    );
  }

  @override
  String toString() =>
      '#<multifn:${name ?? "anon"}:arities=${_arities.keys.toList()}>';
}

/// Print helper for Donjure values.
String _printValue(Object? value) {
  if (value == null) return 'nil';
  if (value == true) return 'true';
  if (value == false) return 'false';
  if (value is String) return '"$value"';
  if (value is DjKeyword) return value.toString();
  if (value is DjVector) return value.toString();
  if (value is DjHashMap) return value.toString();
  if (value is DjHashSet) return value.toString();
  if (value is DjAtom) return value.toString();
  return value.toString();
}
