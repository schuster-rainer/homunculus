import 'package:flutter/material.dart';

import '../eval_bridge.dart';
import 'theme.dart';

/// Inspector panel — shows live atoms, widget bindings, and eval history.
///
/// Slides in from the right edge. Transparent, retrowave-styled.
class InspectorPanel extends StatelessWidget {
  final EvalBridge bridge;

  const InspectorPanel({super.key, required this.bridge});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<HomunculusColors>()!;
    final env = bridge.engine.getEnvironment();

    // Partition environment into categories
    final atoms = <String, String>{};
    final widgetBindings = <String>[];
    final builtins = <String>[];

    for (final e in env.entries) {
      final k = e.key;
      final v = e.value;

      if (k.startsWith('*') || k.startsWith('#')) continue;

      // User-defined atoms: strings, numbers
      if (v.startsWith('"') || RegExp(r'^-?\d').hasMatch(v)) {
        atoms[k] = v;
      }
      // Widget bindings: registered dart functions
      else if (v.startsWith('#<') && v.contains(':-1>')) {
        widgetBindings.add(k);
      }
      // Lisp builtins/macros (skip for now)
      else if (v.startsWith('#<') || v.startsWith('(')) {
        builtins.add(k);
      }
    }

    widgetBindings.sort();

    return Container(
      color: colors.panelBg.withValues(alpha: 0.85),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Icon(Icons.bug_report, size: 14, color: colors.accent),
                const SizedBox(width: 8),
                Text(
                  'INSPECTOR',
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontFamilyFallback: const [
                      'SF Mono',
                      'Fira Code',
                      'monospace'
                    ],
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 3.0,
                    color: colors.accent.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 1,
            color: colors.accent.withValues(alpha: 0.15),
          ),
          // Scrollable content
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                // ── State Atoms ──
                if (atoms.isNotEmpty) ...[
                  _sectionHeader('STATE ATOMS', colors, atoms.length),
                  const SizedBox(height: 4),
                  ...atoms.entries.map(
                    (e) => _atomRow(e.key, e.value, colors),
                  ),
                  const SizedBox(height: 16),
                ],

                // ── Widget Bindings ──
                _sectionHeader(
                    'WIDGET BINDINGS', colors, widgetBindings.length),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: widgetBindings
                      .map((name) => _bindingChip(name, colors))
                      .toList(),
                ),
                const SizedBox(height: 16),

                // ── Recent Eval History ──
                _sectionHeader(
                  'EVAL HISTORY',
                  colors,
                  bridge.history.length,
                ),
                const SizedBox(height: 4),
                ...bridge.history
                    .reversed
                    .take(20)
                    .map((e) => _historyRow(e, colors)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, HomunculusColors colors, int count) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'JetBrains Mono',
            fontFamilyFallback: const ['SF Mono', 'Fira Code', 'monospace'],
            fontSize: 9,
            fontWeight: FontWeight.w600,
            letterSpacing: 2.0,
            color: colors.accentSecondary.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: colors.accentSecondary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontFamily: 'JetBrains Mono',
              fontSize: 9,
              color: colors.accentSecondary.withValues(alpha: 0.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _atomRow(String name, String value, HomunculusColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(
            name,
            style: TextStyle(
              fontFamily: 'JetBrains Mono',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: colors.accentTertiary,
            ),
          ),
          Text(
            ' = ',
            style: TextStyle(
              fontFamily: 'JetBrains Mono',
              fontSize: 11,
              color: colors.mutedText,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'JetBrains Mono',
                fontSize: 11,
                color: colors.resultText.withValues(alpha: 0.8),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bindingChip(String name, HomunculusColors colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: colors.accent.withValues(alpha: 0.15),
        ),
      ),
      child: Text(
        name,
        style: TextStyle(
          fontFamily: 'JetBrains Mono',
          fontSize: 10,
          color: colors.accent.withValues(alpha: 0.7),
        ),
      ),
    );
  }

  Widget _historyRow(EvalEntry entry, HomunculusColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.isError
                ? '✗ '
                : entry.isWidget
                    ? '◆ '
                    : '→ ',
            style: TextStyle(
              fontSize: 10,
              color: entry.isError
                  ? colors.errorText
                  : entry.isWidget
                      ? colors.accentTertiary
                      : colors.mutedText,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.input.length > 60
                      ? '${entry.input.substring(0, 60)}...'
                      : entry.input,
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontSize: 10,
                    color: colors.resultText.withValues(alpha: 0.6),
                  ),
                ),
                if (entry.isError)
                  Text(
                    entry.error!.split('\n').first,
                    style: TextStyle(
                      fontFamily: 'JetBrains Mono',
                      fontSize: 9,
                      color: colors.errorText.withValues(alpha: 0.6),
                    ),
                  ),
              ],
            ),
          ),
          Text(
            entry.source,
            style: TextStyle(
              fontFamily: 'JetBrains Mono',
              fontSize: 8,
              color: colors.mutedText.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}
