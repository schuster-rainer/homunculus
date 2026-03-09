/// PersistentHashSet — thin wrapper over PersistentHashMap.
///
/// Backed by PersistentHashMap<key, key>. All operations delegate.
import 'persistent_hash_map.dart';

class PersistentHashSet {
  final PersistentHashMap _map;

  static final PersistentHashSet _empty =
      PersistentHashSet._(PersistentHashMap.empty());

  PersistentHashSet._(this._map);

  factory PersistentHashSet.empty() => _empty;

  factory PersistentHashSet.from(Iterable<Object?> items) {
    var s = _empty;
    for (final item in items) {
      s = s.conj(item);
    }
    return s;
  }

  int get length => _map.length;
  bool get isEmpty => _map.isEmpty;
  bool get isNotEmpty => _map.isNotEmpty;

  PersistentHashSet conj(Object? val) {
    if (_map.containsKey(val)) return this;
    return PersistentHashSet._(_map.assoc(val, val));
  }

  PersistentHashSet disj(Object? val) {
    if (!_map.containsKey(val)) return this;
    return PersistentHashSet._(_map.dissoc(val));
  }

  bool contains(Object? val) => _map.containsKey(val);

  Iterable<Object?> get elements => _map.keys;

  Set<Object?> toSet() => _map.keys.toSet();

  List<Object?> toList() => _map.keys.toList();

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PersistentHashSet) return false;
    if (length != other.length) return false;
    for (final k in _map.keys) {
      if (!other.contains(k)) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    var hash = 0;
    for (final k in _map.keys) {
      hash += k?.hashCode ?? 0;
    }
    return hash;
  }

  @override
  String toString() {
    final buf = StringBuffer('#{');
    var first = true;
    for (final k in _map.keys) {
      if (!first) buf.write(' ');
      buf.write(k);
      first = false;
    }
    buf.write('}');
    return buf.toString();
  }
}
