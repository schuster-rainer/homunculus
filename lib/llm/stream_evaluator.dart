import 'dart:async';

import 'package:flutter/foundation.dart';

import '../eval_bridge.dart';
import 'claude_cli.dart';

/// Bridges the Claude CLI stream to the Lisp eval engine.
///
/// As Claude streams tokens, [StreamEvaluator] buffers them and detects
/// complete s-expressions via balanced parentheses. Each complete expression
/// is immediately evaluated via [EvalBridge], so widgets appear on the
/// canvas in real-time while Claude is still generating.
class StreamEvaluator extends ChangeNotifier {
  final EvalBridge bridge;
  final ClaudeCli cli;

  /// Buffer of tokens received so far (for display in chat).
  final StringBuffer _displayBuffer = StringBuffer();

  /// Buffer for s-expression detection.
  final StringBuffer _exprBuffer = StringBuffer();

  /// Current paren depth for balanced-detection.
  int _depth = 0;
  bool _inString = false;
  bool _inComment = false;
  int _exprStart = -1;

  /// Whether a prompt is currently being processed.
  bool get isStreaming => cli.isRunning;

  /// The text streamed so far for the current prompt.
  String get streamedText => _displayBuffer.toString();

  /// Errors from the last prompt.
  String? lastError;

  StreamEvaluator({required this.bridge, required this.cli});

  /// Send a natural language prompt to Claude and stream-eval the response.
  ///
  /// Returns a [Future] that completes when Claude finishes responding.
  /// As s-expressions are detected in the stream, they are evaluated
  /// immediately via [bridge.eval].
  Future<void> send(String userPrompt) async {
    _resetBuffers();
    lastError = null;
    notifyListeners();

    debugPrint('[StreamEval] Sending prompt: $userPrompt');
    final stream = cli.prompt(userPrompt);

    await for (final event in stream) {
      switch (event) {
        case ClaudeTextEvent(:final text):
          debugPrint('[StreamEval] Text chunk: ${text.length} chars');
          _displayBuffer.write(text);
          _feedChars(text);
          notifyListeners();

        case ClaudeResultEvent(:final text):
          debugPrint('[StreamEval] Result: ${text.length} chars');
          if (_displayBuffer.isEmpty) {
            _displayBuffer.write(text);
          }
          await _flushRemaining();
          notifyListeners();

        case ClaudeErrorEvent(:final message):
          debugPrint('[StreamEval] Error: $message');
          lastError = message;
          notifyListeners();
      }
    }
    debugPrint('[StreamEval] Stream ended');
  }

  /// Feed characters into the balanced-paren detector.
  /// When a complete top-level expression is found, eval it immediately.
  void _feedChars(String chunk) {
    for (var i = 0; i < chunk.length; i++) {
      final c = chunk[i];
      _exprBuffer.write(c);

      if (_inComment) {
        if (c == '\n') _inComment = false;
        continue;
      }

      if (c == ';' && !_inString) {
        _inComment = true;
        continue;
      }

      if (c == '"' &&
          (_exprBuffer.length < 2 ||
              _exprBuffer.toString()[_exprBuffer.length - 2] != '\\')) {
        _inString = !_inString;
        continue;
      }

      if (_inString) continue;

      if (c == '(') {
        if (_depth == 0) {
          _exprStart = _exprBuffer.length - 1;
        }
        _depth++;
      } else if (c == ')') {
        _depth--;
        if (_depth == 0 && _exprStart >= 0) {
          final expr =
              _exprBuffer.toString().substring(_exprStart).trim();
          _exprStart = -1;
          // Fire and forget — eval runs async, UI updates via bridge
          _evalExpression(expr);
          // Reset the expression buffer (keep any trailing chars)
          _exprBuffer.clear();
        }
      }
    }
  }

  /// Evaluate a detected s-expression.
  Future<void> _evalExpression(String expr) async {
    if (expr.isEmpty) return;
    debugPrint('[StreamEval] Detected: $expr');
    await bridge.eval(expr, source: 'stream');
  }

  /// Try to eval any remaining content in the buffer after stream ends.
  Future<void> _flushRemaining() async {
    final remaining = _exprBuffer.toString().trim();
    if (remaining.isEmpty) return;

    // If there's a balanced expression we missed, try to eval it
    if (_depth == 0 && remaining.startsWith('(') && remaining.endsWith(')')) {
      await _evalExpression(remaining);
    }
  }

  void _resetBuffers() {
    _displayBuffer.clear();
    _exprBuffer.clear();
    _depth = 0;
    _inString = false;
    _inComment = false;
    _exprStart = -1;
  }

  /// Cancel the current streaming prompt.
  void cancel() {
    cli.cancel();
    notifyListeners();
  }
}
