import 'dart:async';
import 'dart:convert';

import '../lisp_engine.dart';
import 'lisp.dart' as nukata;

/// LispEngine implementation backed by nukata/lisp-in-dart.
class NukataEngine implements LispEngine {
  late nukata.Interp _interp;
  bool _initialized = false;

  @override
  String get name => 'nukata';

  @override
  String get systemPromptFragment => '''
Dialect: Nukata Lisp (a Common Lisp subset).
- nil is false, t is true, everything else is truthy.
- (lambda (args) body), (defun name (args) body)
- (defmacro name (args) body)
- (setq var value), (let ((var val) ...) body)
- (if test then else), (cond (test body)...), (when test body)
- Strings are "double-quoted". Symbols are unquoted identifiers.
- Lists: (list a b c), (cons h t), (car x), (cdr x)
- Arithmetic: +, -, *, /, %, mod, truncate
- Comparison: =, <, >, <=, >=, /=
- Logic: and, or, not
- Iteration: (while test body), (dolist (var list) body), (dotimes (var n) body)
''';

  /// Creates the engine. Call [ensureInitialized] before first eval.
  NukataEngine();

  /// Initializes the interpreter with the standard prelude.
  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _interp = await nukata.makeInterp();
    _initialized = true;
  }

  @override
  Future<dynamic> eval(String source) async {
    await ensureInitialized();
    // Parse and eval each expression in the source string.
    final stream = Stream.value(source);
    final lines = stream.transform(const LineSplitter());
    final reader = nukata.Reader(StreamIterator(lines));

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
    // nukata's built-in functions receive args as a List where:
    // - For fixed arity N: args[0..N-1] are the arguments
    // - For variadic (-1): args[0] is a Cell list of all arguments
    //
    // We use variadic (-1) so the wrapper receives all args as a Cell list,
    // then convert to a Dart List for the callback.
    _interp.def(name, -1, (List frame) {
      final args = _cellToList(frame[0]);
      return fn(args);
    });
  }

  @override
  void define(String name, dynamic value) {
    _ensureSync();
    if (value == null) {
      // nukata globals map is Map<Sym, Object> — can't store null directly.
      // Use eval to set via setq, which handles nil natively.
      _interp.globals.remove(nukata.Sym(name));
    } else {
      _interp.globals[nukata.Sym(name)] = value;
    }
  }

  @override
  Map<String, String> getEnvironment() {
    _ensureSync();
    return _interp.globals.map(
      (sym, val) => MapEntry(sym.name, nukata.str(val)),
    );
  }

  @override
  dynamic apply(dynamic function, List<dynamic> args) {
    _ensureSync();
    // Build a Cell list from args, quoting each value so eval returns it as-is.
    var argList = _listToCell(args.map(nukata.qqQuote).toList());
    return _interp.eval(nukata.Cell(function, argList), null);
  }

  @override
  void reset() {
    _initialized = false;
  }

  void _ensureSync() {
    if (!_initialized) {
      throw StateError('NukataEngine not initialized. Call ensureInitialized() first.');
    }
  }

  /// Converts a nukata Cell linked list to a Dart List.
  static List<dynamic> _cellToList(dynamic cell) {
    final result = <dynamic>[];
    var current = cell;
    while (current is nukata.Cell) {
      result.add(current.car);
      current = current.cdr;
    }
    return result;
  }

  /// Converts a Dart List to a nukata Cell linked list.
  static nukata.Cell? _listToCell(List<dynamic> items) {
    nukata.Cell? result;
    for (int i = items.length - 1; i >= 0; i--) {
      result = nukata.Cell(items[i], result);
    }
    return result;
  }
}
