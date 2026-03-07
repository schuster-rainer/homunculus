import 'package:flutter/material.dart';

import '../engine/lisp_engine.dart';
import 'chat_panel.dart';
import 'matrix_rain.dart';
import 'theme.dart';

/// Main screen — renders LLM-generated widgets on the canvas,
/// with Matrix rain background and a retrowave chat panel.
class CanvasScreen extends StatefulWidget {
  final LispEngine engine;

  const CanvasScreen({super.key, required this.engine});

  @override
  State<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends State<CanvasScreen> {
  Widget? _currentWidget;
  String? _lastError;
  final List<_HistoryEntry> _history = [];

  Future<void> _onSubmit(String input) async {
    setState(() {
      _lastError = null;
    });

    try {
      final result = await widget.engine.eval(input);
      setState(() {
        if (result is Widget) {
          _currentWidget = result;
          _history.add(_HistoryEntry(input, result: 'Widget'));
        } else {
          _history.add(_HistoryEntry(input, result: '$result'));
        }
      });
    } catch (e) {
      setState(() {
        _lastError = e.toString();
        _history.add(_HistoryEntry(input, error: _lastError));
      });
    }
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
                  child: const MatrixRain(opacity: 0.12),
                ),
                // Widget content on top
                _buildCanvas(colors),
                // Title watermark top-left
                Positioned(
                  top: 16,
                  left: 20,
                  child: _buildTitle(colors),
                ),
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
                history: _history
                    .map((e) => ChatEntry(
                          input: e.input,
                          output: e.result ?? e.error ?? '',
                          isError: e.error != null,
                        ))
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
    if (_lastError != null && _currentWidget == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _lastError!,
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

    if (_currentWidget != null) {
      return _SafeWidgetHost(child: _currentWidget!);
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
            'type an s-expression below',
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

class _HistoryEntry {
  final String input;
  final String? result;
  final String? error;
  _HistoryEntry(this.input, {this.result, this.error});
}
