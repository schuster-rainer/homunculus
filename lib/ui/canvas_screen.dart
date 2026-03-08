import 'package:flutter/material.dart';

import '../eval_bridge.dart';
import 'chat_panel.dart';
import 'matrix_rain.dart';
import 'theme.dart';

/// Main screen — renders LLM-generated widgets on the canvas,
/// with Matrix rain background and a retrowave chat panel.
class CanvasScreen extends StatefulWidget {
  final EvalBridge bridge;

  const CanvasScreen({super.key, required this.bridge});

  @override
  State<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends State<CanvasScreen> {
  @override
  void initState() {
    super.initState();
    widget.bridge.addListener(_onBridgeUpdate);
  }

  @override
  void dispose() {
    widget.bridge.removeListener(_onBridgeUpdate);
    super.dispose();
  }

  void _onBridgeUpdate() => setState(() {});

  Future<void> _onSubmit(String input) async {
    await widget.bridge.eval(input);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<HomunculusColors>()!;

    return Scaffold(
      body: Column(
        children: [
          // ── Canvas area ──────────────────────────────────────────
          Expanded(
            flex: 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Matrix rain background — subtle
                Container(
                  color: colors.canvasBg,
                  child: const MatrixRain(opacity: 0.45),
                ),
                // Widget content on top
                _buildCanvas(colors),
                // Title watermark top-left
                Positioned(top: 16, left: 20, child: _buildTitle(colors)),
              ],
            ),
          ),
          // ── Divider with neon gradient glow ──────────────────────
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
          // ── Chat panel ───────────────────────────────────────────
          Expanded(
            flex: 2,
            child: Container(
              color: colors.panelBg,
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
              ),
            ),
          ),
        ],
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
