import 'package:flutter/material.dart';

import 'theme.dart';

/// A single entry in the chat history.
class ChatEntry {
  final String input;
  final String output;
  final bool isError;

  const ChatEntry({
    required this.input,
    required this.output,
    this.isError = false,
  });
}

/// Retrowave-styled chat panel with REPL input and scrollable history.
///
/// In REPL mode (chatMode=false): direct s-expression input with λ prompt.
/// In Chat mode (chatMode=true): natural language input sent to Claude CLI.
class ChatPanel extends StatefulWidget {
  final List<ChatEntry> history;
  final Future<void> Function(String input) onSubmit;
  final bool chatMode;
  final String? streamingText;

  const ChatPanel({
    super.key,
    required this.history,
    required this.onSubmit,
    this.chatMode = false,
    this.streamingText,
  });

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _submitting = false;

  Future<void> _handleSubmit() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _submitting) return;

    _controller.clear();
    setState(() => _submitting = true);
    await widget.onSubmit(text);
    setState(() => _submitting = false);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<HomunculusColors>()!;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        // ── History ────────────────────────────────────────────────
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            itemCount: widget.history.length +
                (widget.streamingText != null ? 1 : 0),
            itemBuilder: (context, index) {
              // Show streaming text as last entry
              if (widget.streamingText != null &&
                  index == widget.history.length) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    widget.streamingText!,
                    style: TextStyle(
                      fontFamily: 'JetBrains Mono',
                      fontFamilyFallback: const [
                        'SF Mono',
                        'Fira Code',
                        'monospace'
                      ],
                      fontSize: 13,
                      color: colors.accent.withValues(alpha: 0.7),
                    ),
                  ),
                );
              }
              final entry = widget.history[index];
              return _ChatLine(
                  entry: entry, colors: colors, textTheme: textTheme);
            },
          ),
        ),
        // ── Input bar ─────────────────────────────────────────────
        Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          decoration: BoxDecoration(
            color: colors.inputBg.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _submitting
                  ? colors.accent.withValues(alpha: 0.3)
                  : colors.accent.withValues(alpha: 0.1),
            ),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Text(
                  widget.chatMode ? '>' : '\u03BB',
                  style: TextStyle(
                    color: (widget.chatMode
                            ? colors.accentSecondary
                            : colors.promptPrefix)
                        .withValues(alpha: 0.6),
                    fontSize: widget.chatMode ? 14 : 16,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: widget.chatMode
                        ? 'Build me a counter...'
                        : '(+ 1 1)',
                    border: InputBorder.none,
                    hintStyle: TextStyle(
                      fontFamily: 'JetBrains Mono',
                      fontFamilyFallback: const ['SF Mono', 'Fira Code', 'monospace'],
                      color: colors.mutedText,
                      fontSize: 14,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                  ),
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontFamilyFallback: const ['SF Mono', 'Fira Code', 'monospace'],
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  cursorColor: colors.accent,
                  onSubmitted: (_) => _handleSubmit(),
                  enabled: !_submitting,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _submitting
                    ? Padding(
                        padding: const EdgeInsets.all(10),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: colors.accent,
                          ),
                        ),
                      )
                    : IconButton(
                        icon: Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: colors.accentSecondary.withValues(alpha: 0.7),
                        ),
                        onPressed: _handleSubmit,
                        splashRadius: 16,
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Minimal REPL-style line: prompt prefix + input, then result below.
class _ChatLine extends StatelessWidget {
  final ChatEntry entry;
  final HomunculusColors colors;
  final TextTheme textTheme;

  const _ChatLine({
    required this.entry,
    required this.colors,
    required this.textTheme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Input line
          RichText(
            text: TextSpan(
              style: textTheme.bodyMedium,
              children: [
                TextSpan(
                  text: '\u03BB ',
                  style: TextStyle(
                    color: colors.promptPrefix.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w300,
                  ),
                ),
                TextSpan(
                  text: entry.input,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          // Output line
          if (entry.output.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 18, top: 1),
              child: Text(
                entry.output,
                style: TextStyle(
                  fontFamily: 'JetBrains Mono',
                  fontFamilyFallback: const ['SF Mono', 'Fira Code', 'monospace'],
                  fontSize: 13,
                  color: entry.isError ? colors.errorText : colors.resultText,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
