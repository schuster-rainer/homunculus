// Donjure core types — Clojure-inspired data structures.
//
// Phase 1: Keyword, DjVector, DjHashMap, DjHashSet
// Phase 3: These become proper persistent data structures (HAMT, etc.)
// For now they wrap Dart collections with immutable semantics.

import 'evaluator.dart' show Closure, EvalException;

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

/// Donjure vector — wraps a Dart List with value semantics.
///
/// Phase 1: Simple wrapper. Phase 3: Replaced by PersistentVector (32-way trie).
class DjVector {
  final List<Object?> _items;

  DjVector(List<Object?> items) : _items = List.unmodifiable(items);
  DjVector.empty() : _items = const [];

  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;

  Object? operator [](int index) => _items[index];

  /// Returns a new vector with [value] appended.
  DjVector conj(Object? value) =>
      DjVector([..._items, value]);

  /// Returns a new vector with [index] set to [value].
  DjVector assoc(int index, Object? value) {
    if (index < 0 || index > _items.length) {
      throw EvalException('index out of bounds', index);
    }
    if (index == _items.length) return conj(value);
    final copy = List<Object?>.of(_items);
    copy[index] = value;
    return DjVector(copy);
  }

  /// Subvector from [start] to [end].
  DjVector subvec(int start, [int? end]) =>
      DjVector(_items.sublist(start, end));

  List<Object?> toList() => List.unmodifiable(_items);

  @override
  String toString() {
    final inner = _items.map(_printValue).join(' ');
    return '[$inner]';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DjVector) return false;
    if (_items.length != other._items.length) return false;
    for (int i = 0; i < _items.length; i++) {
      if (_items[i] != other._items[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_items);
}

/// Donjure hash map — wraps a Dart Map with value semantics.
///
/// Phase 1: Simple wrapper. Phase 3: Replaced by PersistentHashMap (HAMT).
class DjHashMap {
  final Map<Object, Object?> _entries;

  DjHashMap(Map<Object, Object?> entries)
      : _entries = Map.unmodifiable(entries);
  DjHashMap.empty() : _entries = const {};

  int get length => _entries.length;
  bool get isEmpty => _entries.isEmpty;

  Object? get(Object key, [Object? defaultValue]) =>
      _entries.containsKey(key) ? _entries[key] : defaultValue;

  bool containsKey(Object key) => _entries.containsKey(key);

  /// Returns a new map with [key] set to [value].
  DjHashMap assoc(Object key, Object? value) =>
      DjHashMap({..._entries, key: value});

  /// Returns a new map without [key].
  DjHashMap dissoc(Object key) {
    final copy = Map<Object, Object?>.of(_entries);
    copy.remove(key);
    return DjHashMap(copy);
  }

  /// Returns a new map merged with [other].
  DjHashMap merge(DjHashMap other) =>
      DjHashMap({..._entries, ...other._entries});

  Iterable<Object> get keys => _entries.keys;
  Iterable<Object?> get values => _entries.values;
  Iterable<MapEntry<Object, Object?>> get entries => _entries.entries;

  @override
  String toString() {
    final pairs = _entries.entries
        .map((e) => '${_printValue(e.key)} ${_printValue(e.value)}')
        .join(', ');
    return '{$pairs}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DjHashMap) return false;
    if (_entries.length != other._entries.length) return false;
    for (final e in _entries.entries) {
      if (!other._entries.containsKey(e.key)) return false;
      if (other._entries[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(
      _entries.entries.expand((e) => [e.key, e.value]));
}

/// Donjure hash set — wraps a Dart Set with value semantics.
///
/// Phase 1: Simple wrapper. Phase 3: Replaced by PersistentHashSet.
class DjHashSet {
  final Set<Object?> _items;

  DjHashSet(Set<Object?> items) : _items = Set.unmodifiable(items);
  DjHashSet.empty() : _items = const {};

  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;

  bool contains(Object? value) => _items.contains(value);

  /// Returns a new set with [value] added.
  DjHashSet conj(Object? value) => DjHashSet({..._items, value});

  /// Returns a new set without [value].
  DjHashSet disj(Object? value) {
    final copy = Set<Object?>.of(_items);
    copy.remove(value);
    return DjHashSet(copy);
  }

  Set<Object?> toSet() => Set.unmodifiable(_items);

  @override
  String toString() {
    final inner = _items.map(_printValue).join(' ');
    return '#{$inner}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DjHashSet) return false;
    if (_items.length != other._items.length) return false;
    return _items.containsAll(other._items);
  }

  @override
  int get hashCode => Object.hashAllUnordered(_items.whereType<Object>());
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
