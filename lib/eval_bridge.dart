import 'package:flutter/widgets.dart';

import 'engine/lisp_engine.dart';
import 'persistence/session_store.dart';

/// Entry in the eval history (shared between chat input and MCP).
class EvalEntry {
  final String input;
  final String source;
  final dynamic result;
  final String? error;

  EvalEntry(this.input, {this.result, this.error, String? source})
      : source = source ?? 'repl';

  bool get isWidget => result is Widget;
  bool get isError => error != null;

  String get displayResult {
    if (isError) return error!;
    if (isWidget) return 'Widget: ${result.runtimeType}';
    return '$result';
  }
}

/// Bridge between eval sources (REPL, MCP) and the UI.
///
/// Both the chat panel and MCP eval_tool call [eval]. The canvas
/// listens via [addListener] and picks up new entries + current widget.
class EvalBridge extends ChangeNotifier {
  final LispEngine engine;
  SessionStore? _store;
  final List<EvalEntry> history = [];
  Widget? currentWidget;
  String? lastError;

  EvalBridge(this.engine);

  /// Attach a SessionStore for auto-recording and persistence.
  void attachStore(SessionStore store) => _store = store;

  /// Evaluate an s-expression from any source.
  Future<EvalEntry> eval(String input, {String source = 'repl'}) async {
    try {
      final result = await engine.eval(input);
      final entry = EvalEntry(input, result: result, source: source);
      history.add(entry);
      if (result is Widget) {
        currentWidget = result;
        lastError = null;
      }
      // Record into session store for persistence
      _store?.record(input, kind: _classify(input, result));
      notifyListeners();
      return entry;
    } catch (e) {
      final entry = EvalEntry(input, error: e.toString(), source: source);
      history.add(entry);
      lastError = e.toString();
      notifyListeners();
      return entry;
    }
  }

  /// Replay boot sequence from SessionStore into the bridge.
  Future<void> replayBoot() async {
    if (_store == null) return;
    final results = await _store!.boot(engine);
    for (final r in results) {
      final entry = EvalEntry(
        r.source,
        result: r.succeeded ? r.result : null,
        error: r.succeeded ? null : r.error.toString(),
        source: 'replay',
      );
      history.add(entry);
      if (r.succeeded && r.result is Widget) {
        currentWidget = r.result as Widget;
        lastError = null;
      }
    }
    if (results.isNotEmpty) notifyListeners();
  }

  /// Classify an expression for auto-save purposes.
  ExprKind _classify(String input, dynamic result) {
    final trimmed = input.trimLeft();
    if (trimmed.startsWith('(def!') ||
        trimmed.startsWith('(defun') ||
        trimmed.startsWith('(setq')) {
      return ExprKind.definition;
    }
    if (result is Widget) return ExprKind.ui;
    return ExprKind.expression;
  }
}
