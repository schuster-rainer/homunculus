import 'dart:async';
import 'dart:convert';

import '../lisp_engine.dart';
import 'core_primitives.dart';
import 'evaluator.dart' as dj;
import 'prelude_sources.dart';
import 'reader.dart';

/// Donjure engine — starts as a nukata copy, evolves into Clojure-inspired.
class DonjureEngine implements LispEngine {
  late dj.Interp _interp;
  bool _initialized = false;

  @override
  String get name => 'donjure';

  @override
  String get systemPromptFragment => '''
Dialect: Donjure (Clojure-inspired, LLM-native).
- nil and false are falsy, everything else is truthy.
- Vectors: [1 2 3], Maps: {:a 1 :b 2}, Sets: #{1 2 3}
- Keywords: :foo (self-evaluating, callable as map lookup)
- (fn [args] body), (defn name [args] body)
- (let [x 1 y 2] body), (do body...)
- (if test then else), (cond test expr :else expr)
- (loop [x 0] (recur (inc x)))
- Atoms: (atom val), @a, (swap! a fn), (reset! a val)
- Threading: (-> x (f) (g)), (->> x (f) (g))
''';

  DonjureEngine();

  /// Prelude file names, matching order of [preludeSources].
  static const _preludeNames = [
    'core.dnj', 'sequences.dnj', 'functional.dnj', 'nested.dnj',
    'effects.dnj', 'docs.dnj', 'specs.dnj', 'primitives_docs.dnj',
  ];

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _interp = await dj.makeInterp();
    registerCorePrimitives(_interp);
    // Load Donjure prelude files
    for (int i = 0; i < preludeSources.length; i++) {
      await _evalSource(preludeSources[i], file: _preludeNames[i]);
    }
    _initialized = true;
  }

  /// Evaluates a source string through the reader.
  Future<void> _evalSource(String source, {String? file}) async {
    final stream = Stream.value(source);
    final lines = stream.transform(const LineSplitter());
    final reader = DonjureReader(StreamIterator(lines), sourceFile: file);
    for (;;) {
      final sExp = await reader.read();
      if (sExp == #EOF) break;
      _interp.eval(sExp, null);
    }
  }

  @override
  Future<dynamic> eval(String source) async {
    await ensureInitialized();
    final stream = Stream.value(source);
    final lines = stream.transform(const LineSplitter());
    final reader = DonjureReader(StreamIterator(lines));

    dynamic lastResult;
    for (;;) {
      final sExp = await reader.read();
      if (sExp == #EOF) break;
      lastResult = _interp.eval(sExp, null);
    }
    return lastResult;
  }

  @override
  void defineFunction(String name, dynamic Function(List<dynamic> args) fn) {
    _ensureSync();
    _interp.def(name, -1, (List frame) {
      final args = _cellToList(frame[0]);
      return fn(args);
    });
  }

  @override
  void define(String name, dynamic value) {
    _ensureSync();
    if (value == null) {
      _interp.globals.remove(dj.Sym(name));
    } else {
      _interp.globals[dj.Sym(name)] = value;
    }
  }

  @override
  Map<String, String> getEnvironment() {
    _ensureSync();
    return _interp.globals.map(
      (sym, val) => MapEntry(sym.name, dj.str(val)),
    );
  }

  @override
  dynamic apply(dynamic function, List<dynamic> args) {
    _ensureSync();
    var argList = _listToCell(args.map(dj.qqQuote).toList());
    return _interp.eval(dj.Cell(function, argList), null);
  }

  @override
  void reset() {
    _initialized = false;
  }

  void _ensureSync() {
    if (!_initialized) {
      throw StateError(
          'DonjureEngine not initialized. Call ensureInitialized() first.');
    }
  }

  static List<dynamic> _cellToList(dynamic cell) {
    final result = <dynamic>[];
    var current = cell;
    while (current is dj.Cell) {
      result.add(current.car);
      current = current.cdr;
    }
    return result;
  }

  static dj.Cell? _listToCell(List<dynamic> items) {
    dj.Cell? result;
    for (int i = items.length - 1; i >= 0; i--) {
      result = dj.Cell(items[i], result);
    }
    return result;
  }
}
