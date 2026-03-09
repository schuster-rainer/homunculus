/// Microbenchmarks — persistent vs copy-on-write collections.
///
/// Measures wall-clock time for operations at various sizes.
/// Run with: flutter test test/donjure/phase3/benchmark_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/persistent_vector.dart';
import 'package:flutterlisp/engine/donjure/persistent_hash_map.dart';

/// Copy-on-write vector (old implementation) for comparison.
class _CowVector {
  final List<Object?> _items;
  _CowVector(this._items);
  _CowVector.empty() : _items = const [];
  _CowVector conj(Object? val) => _CowVector(List.unmodifiable([..._items, val]));
  Object? operator [](int i) => _items[i];
  int get length => _items.length;
  _CowVector assoc(int i, Object? val) {
    final copy = List<Object?>.of(_items);
    copy[i] = val;
    return _CowVector(List.unmodifiable(copy));
  }
}

/// Copy-on-write map (old implementation) for comparison.
class _CowMap {
  final Map<Object?, Object?> _entries;
  _CowMap(this._entries);
  _CowMap.empty() : _entries = const {};
  _CowMap assoc(Object? key, Object? val) =>
      _CowMap(Map.unmodifiable({..._entries, key: val}));
  Object? get(Object? key) => _entries[key];
  int get length => _entries.length;
  _CowMap dissoc(Object? key) {
    final copy = Map<Object?, Object?>.of(_entries);
    copy.remove(key);
    return _CowMap(Map.unmodifiable(copy));
  }
}

/// Runs [fn] for [warmup] iterations, then [iterations] times and returns
/// the average microseconds per iteration.
double _bench(String label, int iterations, void Function() fn, {int warmup = 10}) {
  // Warmup
  for (var i = 0; i < warmup; i++) fn();

  final sw = Stopwatch()..start();
  for (var i = 0; i < iterations; i++) fn();
  sw.stop();

  final usPerOp = sw.elapsedMicroseconds / iterations;
  return usPerOp;
}

void main() {
  group('Vector benchmarks', () {
    for (final n in [100, 1000, 10000]) {
      test('conj $n elements', () {
        const iters = 10;

        final cowUs = _bench('cow-vec-conj-$n', iters, () {
          var v = _CowVector.empty();
          for (var i = 0; i < n; i++) v = v.conj(i);
        });

        final pvUs = _bench('pv-conj-$n', iters, () {
          var v = PersistentVector.empty();
          for (var i = 0; i < n; i++) v = v.conj(i);
        });

        final speedup = cowUs / pvUs;
        // ignore: avoid_print
        print('  Vector conj $n: COW=${cowUs.toStringAsFixed(0)}µs  '
            'PV=${pvUs.toStringAsFixed(0)}µs  '
            'speedup=${speedup.toStringAsFixed(1)}x');
        // Persistent should be faster for large n
        if (n >= 1000) expect(pvUs, lessThan(cowUs));
      });

      test('nth $n elements', () {
        final cowVec = () {
          var v = _CowVector.empty();
          for (var i = 0; i < n; i++) v = v.conj(i);
          return v;
        }();
        final pvVec = PersistentVector.from(List.generate(n, (i) => i));

        const iters = 100;
        final cowUs = _bench('cow-vec-nth-$n', iters, () {
          for (var i = 0; i < n; i++) cowVec[i];
        });
        final pvUs = _bench('pv-nth-$n', iters, () {
          for (var i = 0; i < n; i++) pvVec[i];
        });

        final ratio = pvUs / cowUs;
        // ignore: avoid_print
        print('  Vector nth $n:  COW=${cowUs.toStringAsFixed(0)}µs  '
            'PV=${pvUs.toStringAsFixed(0)}µs  '
            'ratio=${ratio.toStringAsFixed(1)}x');
        // nth is slower (trie traversal vs array index) — expected tradeoff
        expect(ratio, lessThan(50));
      });

      test('assoc $n elements', () {
        final cowVec = () {
          var v = _CowVector.empty();
          for (var i = 0; i < n; i++) v = v.conj(i);
          return v;
        }();
        final pvVec = PersistentVector.from(List.generate(n, (i) => i));

        const iters = 10;
        final cowUs = _bench('cow-vec-assoc-$n', iters, () {
          for (var i = 0; i < n; i++) cowVec.assoc(i, -i);
        });
        final pvUs = _bench('pv-assoc-$n', iters, () {
          for (var i = 0; i < n; i++) pvVec.assoc(i, -i);
        });

        final speedup = cowUs / pvUs;
        // ignore: avoid_print
        print('  Vector assoc $n: COW=${cowUs.toStringAsFixed(0)}µs  '
            'PV=${pvUs.toStringAsFixed(0)}µs  '
            'speedup=${speedup.toStringAsFixed(1)}x');
        if (n >= 1000) expect(pvUs, lessThan(cowUs));
      });
    }
  });

  group('HashMap benchmarks', () {
    for (final n in [100, 1000, 10000]) {
      test('assoc $n entries', () {
        const iters = 10;

        final cowUs = _bench('cow-map-assoc-$n', iters, () {
          var m = _CowMap.empty();
          for (var i = 0; i < n; i++) m = m.assoc('key$i', i);
        });

        final phmUs = _bench('phm-assoc-$n', iters, () {
          var m = PersistentHashMap.empty();
          for (var i = 0; i < n; i++) m = m.assoc('key$i', i);
        });

        final speedup = cowUs / phmUs;
        // ignore: avoid_print
        print('  HashMap assoc $n: COW=${cowUs.toStringAsFixed(0)}µs  '
            'PHM=${phmUs.toStringAsFixed(0)}µs  '
            'speedup=${speedup.toStringAsFixed(1)}x');
        if (n >= 1000) expect(phmUs, lessThan(cowUs));
      });

      test('get $n entries', () {
        final cowMap = () {
          var m = _CowMap.empty();
          for (var i = 0; i < n; i++) m = m.assoc('key$i', i);
          return m;
        }();
        var phmMap = PersistentHashMap.empty();
        for (var i = 0; i < n; i++) phmMap = phmMap.assoc('key$i', i);

        const iters = 100;
        final cowUs = _bench('cow-map-get-$n', iters, () {
          for (var i = 0; i < n; i++) cowMap.get('key$i');
        });
        final phmUs = _bench('phm-get-$n', iters, () {
          for (var i = 0; i < n; i++) phmMap.get('key$i');
        });

        final ratio = phmUs / cowUs;
        // ignore: avoid_print
        print('  HashMap get $n:  COW=${cowUs.toStringAsFixed(0)}µs  '
            'PHM=${phmUs.toStringAsFixed(0)}µs  '
            'ratio=${ratio.toStringAsFixed(1)}x');
        expect(ratio, lessThan(10));
      });

      test('dissoc $n entries', () {
        final cowMap = () {
          var m = _CowMap.empty();
          for (var i = 0; i < n; i++) m = m.assoc('key$i', i);
          return m;
        }();
        var phmMap = PersistentHashMap.empty();
        for (var i = 0; i < n; i++) phmMap = phmMap.assoc('key$i', i);

        const iters = 10;
        final cowUs = _bench('cow-map-dissoc-$n', iters, () {
          var m = cowMap;
          for (var i = 0; i < n; i++) m = m.dissoc('key$i');
        });
        final phmUs = _bench('phm-dissoc-$n', iters, () {
          var m = phmMap;
          for (var i = 0; i < n; i++) m = m.dissoc('key$i');
        });

        final speedup = cowUs / phmUs;
        // ignore: avoid_print
        print('  HashMap dissoc $n: COW=${cowUs.toStringAsFixed(0)}µs  '
            'PHM=${phmUs.toStringAsFixed(0)}µs  '
            'speedup=${speedup.toStringAsFixed(1)}x');
        if (n >= 1000) expect(phmUs, lessThan(cowUs));
      });
    }
  });
}
