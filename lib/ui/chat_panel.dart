import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  final List<String> completions;

  const ChatPanel({
    super.key,
    required this.history,
    required this.onSubmit,
    this.chatMode = false,
    this.streamingText,
    this.completions = const [],
  });

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  final _layerLink = LayerLink();
  bool _submitting = false;

  // Autocomplete state
  List<String> _matches = [];
  int _selectedIndex = 0;
  OverlayEntry? _overlay;
  String _currentPrefix = '';

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  /// Extract the partial symbol being typed after the last `(`.
  String? _extractPartialToken() {
    final text = _controller.text;
    final cursor = _controller.selection.baseOffset;
    if (cursor <= 0) return null;

    final before = text.substring(0, cursor);
    final parenIdx = before.lastIndexOf('(');
    if (parenIdx < 0) return null;

    final afterParen = before.substring(parenIdx + 1).trimLeft();
    // Past the form name already (has space or closing paren)
    if (afterParen.contains(' ') || afterParen.contains(')')) return null;
    if (afterParen.isEmpty) return null;
    return afterParen;
  }

  void _onTextChanged() {
    if (widget.chatMode || widget.completions.isEmpty) {
      _dismissOverlay();
      return;
    }

    final partial = _extractPartialToken();
    if (partial == null) {
      _dismissOverlay();
      return;
    }

    _currentPrefix = partial;
    final lowerPrefix = partial.toLowerCase();
    final matches = widget.completions
        .where((c) => c.toLowerCase().startsWith(lowerPrefix))
        .take(6)
        .toList();

    // Don't show if no matches, or if exact match is the only one
    if (matches.isEmpty ||
        (matches.length == 1 && matches[0].toLowerCase() == lowerPrefix)) {
      _dismissOverlay();
      return;
    }

    _matches = matches;
    _selectedIndex = 0;
    _showOverlay();
  }

  void _showOverlay() {
    // Remove old entry, create fresh one with current data
    _overlay?.remove();
    _overlay = null;

    _overlay = OverlayEntry(
      builder: (_) => _buildOverlayContent(),
    );
    Overlay.of(context).insert(_overlay!);
  }

  void _updateOverlay() {
    _overlay?.markNeedsBuild();
  }

  Widget _buildOverlayContent() {
    final colors = Theme.of(context).extension<HomunculusColors>()!;

    final content = Container(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < _matches.length; i++)
              GestureDetector(
                onTap: () => _acceptCompletion(i),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  color: i == _selectedIndex
                      ? colors.accent.withValues(alpha: 0.12)
                      : Colors.transparent,
                  child: Text(
                    _matches[i],
                    style: TextStyle(
                      fontFamily: 'JetBrains Mono',
                      fontFamilyFallback: const [
                        'SF Mono',
                        'Fira Code',
                        'monospace'
                      ],
                      fontSize: 12,
                      color: i == _selectedIndex
                          ? colors.accent
                          : colors.accent.withValues(alpha: 0.5),
                      fontWeight: i == _selectedIndex
                          ? FontWeight.w500
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return CompositedTransformFollower(
      link: _layerLink,
      targetAnchor: Alignment.topLeft,
      followerAnchor: Alignment.bottomLeft,
      offset: const Offset(40, -4),
      child: UnconstrainedBox(
        alignment: Alignment.bottomLeft,
        child: Material(
          color: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.panelBg.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.15),
                    width: 0.5,
                  ),
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _dismissOverlay() {
    _overlay?.remove();
    _overlay = null;
    _matches = [];
  }

  void _acceptCompletion(int index) {
    if (index < 0 || index >= _matches.length) return;
    final completion = _matches[index];
    final text = _controller.text;
    final cursor = _controller.selection.baseOffset;
    if (cursor < 0) return;
    final before = text.substring(0, cursor);

    // Replace the partial token with the completion
    final prefixLen = _currentPrefix.length;
    final newBefore =
        '${before.substring(0, before.length - prefixLen)}$completion ';
    final after = text.substring(cursor);

    _controller
      ..text = '$newBefore$after'
      ..selection = TextSelection.collapsed(offset: newBefore.length);
    _dismissOverlay();
    _focusNode.requestFocus();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (_matches.isEmpty || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _selectedIndex = (_selectedIndex + 1) % _matches.length;
      _updateOverlay();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _selectedIndex =
          (_selectedIndex - 1 + _matches.length) % _matches.length;
      _updateOverlay();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.tab) {
      _acceptCompletion(_selectedIndex);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _dismissOverlay();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _handleSubmit() async {
    _dismissOverlay();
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
    _dismissOverlay();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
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
        CompositedTransformTarget(
          link: _layerLink,
          child: Container(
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
                  child: Focus(
                    focusNode: _focusNode,
                    onKeyEvent: _handleKeyEvent,
                    child: TextField(
                      controller: _controller,
                      decoration: InputDecoration(
                        hintText: widget.chatMode
                            ? 'Build me a counter...'
                            : '(+ 1 1)',
                        border: InputBorder.none,
                        hintStyle: TextStyle(
                          fontFamily: 'JetBrains Mono',
                          fontFamilyFallback: const [
                            'SF Mono',
                            'Fira Code',
                            'monospace'
                          ],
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
                        fontFamilyFallback: const [
                          'SF Mono',
                          'Fira Code',
                          'monospace'
                        ],
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      cursorColor: colors.accent,
                      onSubmitted: (_) => _handleSubmit(),
                      enabled: !_submitting,
                    ),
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
                            color:
                                colors.accentSecondary.withValues(alpha: 0.7),
                          ),
                          onPressed: _handleSubmit,
                          splashRadius: 16,
                        ),
                ),
              ],
            ),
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
                  fontFamilyFallback: const [
                    'SF Mono',
                    'Fira Code',
                    'monospace'
                  ],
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
