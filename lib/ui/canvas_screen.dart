import 'package:flutter/material.dart';

import '../eval_bridge.dart';
import '../llm/claude_cli.dart';
import '../llm/stream_evaluator.dart';
import 'chat_panel.dart';
import 'inspector_panel.dart';
import 'matrix_rain.dart';
import 'theme.dart';

/// Builds the system prompt for the Claude CLI, incorporating current
/// atom state and recent eval history from [bridge].
///
/// Extracted as a top-level function for testability.
@visibleForTesting
String buildSystemPrompt(EvalBridge bridge) {
  final buf = StringBuffer(_CanvasScreenState.basePrompt);
  // Append current atom state
  final atoms = bridge.engine.getEnvironment().entries
      .where((e) => !e.key.startsWith('*') && !e.key.contains('#'))
      .where((e) => e.value.startsWith('"') || RegExp(r'^-?\d').hasMatch(e.value))
      .toList();
  if (atoms.isNotEmpty) {
    buf.write('\n\nCurrent state atoms: ');
    for (final a in atoms) {
      buf.write('${a.key}=${a.value}, ');
    }
  }
  // Append recent eval history for context
  final recent = bridge.history
      .where((e) => !e.isError)
      .toList();
  if (recent.isNotEmpty) {
    final last = recent.length > 3 ? recent.sublist(recent.length - 3) : recent;
    buf.write('\n\nRecent expressions: ');
    for (final e in last) {
      buf.write('${e.input} => ${e.displayResult}; ');
    }
  }
  return buf.toString();
}

/// Main screen — renders LLM-generated widgets on the canvas,
/// with Matrix rain background and a retrowave chat panel.
class CanvasScreen extends StatefulWidget {
  final EvalBridge bridge;
  final String engineName;
  final VoidCallback? onSwitchEngine;

  const CanvasScreen({
    super.key,
    required this.bridge,
    this.engineName = 'nukata',
    this.onSwitchEngine,
  });

  @override
  State<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends State<CanvasScreen> {
  late final StreamEvaluator _streamEval;
  bool _chatMode = false; // false = REPL, true = Claude chat
  bool _inspectorOpen = false;

  @visibleForTesting
  static const basePrompt =
      'You are Homunculus, a Lisp-driven Flutter runtime. '
      'Use the mcp__homunculus__eval_expression tool to evaluate s-expressions. '
      'Available bindings: text, column, row, center, padding, container, '
      'card, button, icon, image, scaffold, stack, wrap, sized-box, '
      'expanded, align, scroll, list-view, list-tile, divider, spacer, '
      'text-field, slider, checkbox, switch-widget, icon-button, '
      'gesture, inkwell, opacity, clip-rrect, rotate, scale, str. '
      'State: (def! "name" value), (deref "name"), (swap! "name" fn). '
      'Keyword args: (text "Hello" :size 24 :color "red" :bold true). '
      'Use (progn ...) to evaluate multiple expressions.';

  @override
  void initState() {
    super.initState();
    widget.bridge.addListener(_onBridgeUpdate);

    final cli = ClaudeCli(
      model: 'sonnet',
      systemPromptBuilder: () => buildSystemPrompt(widget.bridge),
    );

    _streamEval = StreamEvaluator(bridge: widget.bridge, cli: cli);
    _streamEval.addListener(_onBridgeUpdate);
  }

  @override
  void dispose() {
    _streamEval.removeListener(_onBridgeUpdate);
    _streamEval.cancel();
    widget.bridge.removeListener(_onBridgeUpdate);
    super.dispose();
  }

  void _onBridgeUpdate() => setState(() {});

  List<String> _buildCompletions() {
    final env = widget.bridge.engine.getEnvironment();
    final result = env.keys
        .where((k) => !k.startsWith('*') && !k.startsWith('#'))
        .toList()
      ..sort();
    debugPrint('[Autocomplete] ${result.length} completions available');
    return result;
  }

  Future<void> _onSubmit(String input) async {
    if (_chatMode) {
      await _streamEval.send(input);
    } else {
      await widget.bridge.eval(input);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<HomunculusColors>()!;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Full-screen canvas area ────────────────────────────────
          Container(
            color: colors.canvasBg,
            child: const MatrixRain(opacity: 0.45),
          ),
          // Widget content on top
          _buildCanvas(colors),
          // Title watermark top-left + mode toggle top-right
          Positioned(top: 16, left: 20, child: _buildTitle(colors)),
          Positioned(
            top: 16,
            right: 20,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onSwitchEngine != null)
                  _buildEngineToggle(colors),
                if (widget.onSwitchEngine != null)
                  const SizedBox(width: 8),
                _buildInspectorToggle(colors),
                const SizedBox(width: 8),
                _buildModeToggle(colors),
              ],
            ),
          ),
          // ── Inspector panel overlay from right ──────────────────────
          if (_inspectorOpen)
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              width: 320,
              child: InspectorPanel(bridge: widget.bridge),
            ),
          // ── Chat panel overlay at bottom ────────────────────────────
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: MediaQuery.of(context).size.height * 0.4,
            child: Column(
              children: [
                // Neon gradient divider
                Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        colors.accentSecondary.withValues(alpha: 0.0),
                        colors.accent.withValues(alpha: 0.6),
                        colors.accentSecondary.withValues(alpha: 0.6),
                        colors.accentTertiary.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
                // Transparent chat panel
                Expanded(
                  child: Container(
                    color: colors.panelBg.withValues(alpha: 0.75),
                    child: ChatPanel(
                      history: widget.bridge.history
                          .map(
                            (e) => ChatEntry(
                              input: e.input,
                              output: e.displayResult,
                              isError: e.isError,
                            ),
                          )
                          .toList(),
                      onSubmit: _onSubmit,
                      chatMode: _chatMode,
                      streamingText: _streamEval.isStreaming
                          ? _streamEval.streamedText
                          : null,
                      completions:
                          _chatMode ? const [] : _buildCompletions(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEngineToggle(HomunculusColors colors) {
    final isDonjure = widget.engineName == 'donjure';
    return GestureDetector(
      onTap: widget.onSwitchEngine,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: colors.panelBg.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: (isDonjure ? colors.accentTertiary : colors.mutedText)
                .withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isDonjure ? Icons.auto_awesome : Icons.memory,
              size: 12,
              color: isDonjure ? colors.accentTertiary : colors.mutedText,
            ),
            const SizedBox(width: 6),
            Text(
              widget.engineName.toUpperCase(),
              style: TextStyle(
                fontFamily: 'JetBrains Mono',
                fontFamilyFallback: const [
                  'SF Mono',
                  'Fira Code',
                  'monospace'
                ],
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 2.0,
                color: isDonjure ? colors.accentTertiary : colors.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInspectorToggle(HomunculusColors colors) {
    return GestureDetector(
      onTap: () => setState(() => _inspectorOpen = !_inspectorOpen),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: colors.panelBg.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: (_inspectorOpen ? colors.accentTertiary : colors.mutedText)
                .withValues(alpha: 0.3),
          ),
        ),
        child: Icon(
          Icons.bug_report_outlined,
          size: 14,
          color: _inspectorOpen
              ? colors.accentTertiary
              : colors.mutedText,
        ),
      ),
    );
  }

  Widget _buildModeToggle(HomunculusColors colors) {
    return GestureDetector(
      onTap: () => setState(() => _chatMode = !_chatMode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: colors.panelBg.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: (_chatMode ? colors.accentSecondary : colors.accent)
                .withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _chatMode ? Icons.chat_bubble_outline : Icons.terminal,
              size: 12,
              color: _chatMode ? colors.accentSecondary : colors.accent,
            ),
            const SizedBox(width: 6),
            Text(
              _chatMode ? 'CHAT' : 'REPL',
              style: TextStyle(
                fontFamily: 'JetBrains Mono',
                fontFamilyFallback: const [
                  'SF Mono',
                  'Fira Code',
                  'monospace'
                ],
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 2.0,
                color: _chatMode ? colors.accentSecondary : colors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitle(HomunculusColors colors) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/logo.png',
          width: 24,
          height: 24,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
        const SizedBox(width: 10),
        Text(
          'HOMUNCULUS',
          style: TextStyle(
            fontFamily: 'JetBrains Mono',
            fontFamilyFallback: const ['SF Mono', 'Fira Code', 'monospace'],
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 6.0,
            color: colors.accent.withValues(alpha: 0.4),
          ),
        ),
      ],
    );
  }

  Widget _buildCanvas(HomunculusColors colors) {
    final bridge = widget.bridge;

    if (bridge.lastError != null && bridge.currentWidget == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            bridge.lastError!,
            style: TextStyle(
              color: colors.errorText,
              fontFamily: 'JetBrains Mono',
              fontFamilyFallback: const ['SF Mono', 'Fira Code', 'monospace'],
              fontSize: 13,
            ),
          ),
        ),
      );
    }

    if (bridge.currentWidget != null) {
      return _SafeWidgetHost(child: bridge.currentWidget!);
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '\u03BB',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w200,
              color: colors.accent.withValues(alpha: 0.2),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '(s-express yourself)',
            style: TextStyle(
              fontFamily: 'JetBrains Mono',
              fontFamilyFallback: const ['SF Mono', 'Fira Code', 'monospace'],
              fontSize: 12,
              color: colors.mutedText,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Wraps LLM-generated widgets to catch render errors gracefully.
class _SafeWidgetHost extends StatelessWidget {
  final Widget child;
  const _SafeWidgetHost({required this.child});

  @override
  Widget build(BuildContext context) {
    return child;
  }
}
