import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Event types emitted by the Claude CLI stream-json output.
sealed class ClaudeEvent {}

/// A chunk of assistant text content.
class ClaudeTextEvent extends ClaudeEvent {
  final String text;
  ClaudeTextEvent(this.text);
}

/// The assistant's complete final message.
class ClaudeResultEvent extends ClaudeEvent {
  final String text;
  ClaudeResultEvent(this.text);
}

/// An error from the CLI process.
class ClaudeErrorEvent extends ClaudeEvent {
  final String message;
  ClaudeErrorEvent(this.message);
}

/// Spawns the `claude` CLI as a subprocess and streams its output.
///
/// Uses `--print --output-format stream-json` to get real-time token events.
/// Each line of stdout is a JSON object with a `type` field.
///
/// The caller provides a system prompt that instructs Claude to respond
/// with s-expressions. The [onEvent] callback receives parsed events
/// as they arrive.
class ClaudeCli {
  final String model;
  final String? systemPrompt;
  final List<String> mcpConfigs;

  Process? _process;
  bool _running = false;

  ClaudeCli({
    this.model = 'sonnet',
    this.systemPrompt,
    this.mcpConfigs = const [],
  });

  bool get isRunning => _running;

  /// Send a prompt to Claude and stream the response.
  ///
  /// Returns a [Stream] of [ClaudeEvent]s. The stream completes when
  /// Claude finishes responding. Only one prompt can be active at a time.
  Stream<ClaudeEvent> prompt(String userMessage) {
    if (_running) {
      return Stream.value(
          ClaudeErrorEvent('A prompt is already in progress'));
    }

    final controller = StreamController<ClaudeEvent>();

    _run(userMessage, controller).then((_) {
      if (!controller.isClosed) controller.close();
    }).catchError((e) {
      if (!controller.isClosed) {
        controller.add(ClaudeErrorEvent(e.toString()));
        controller.close();
      }
    });

    return controller.stream;
  }

  Future<void> _run(
      String userMessage, StreamController<ClaudeEvent> controller) async {
    final args = <String>[
      '--print',
      '--output-format', 'stream-json',
      '--model', model,
    ];

    if (systemPrompt != null) {
      args.addAll(['--append-system-prompt', systemPrompt!]);
    }

    for (final config in mcpConfigs) {
      args.addAll(['--mcp-config', config]);
    }

    // The prompt itself
    args.add(userMessage);

    _running = true;

    try {
      _process = await Process.start('claude', args, environment: {
        // Unset CLAUDECODE to allow nested invocation from Flutter app
        'CLAUDECODE': '',
      });

      // Parse stdout line by line (each line is a JSON object)
      await for (final line
          in _process!.stdout.transform(utf8.decoder).transform(
                const LineSplitter(),
              )) {
        if (controller.isClosed) break;

        final event = _parseLine(line);
        if (event != null) {
          controller.add(event);
        }
      }

      // Capture stderr for error reporting
      final stderr =
          await _process!.stderr.transform(utf8.decoder).join();
      if (stderr.isNotEmpty) {
        debugPrint('[ClaudeCli] stderr: $stderr');
      }

      final exitCode = await _process!.exitCode;
      if (exitCode != 0 && !controller.isClosed) {
        controller
            .add(ClaudeErrorEvent('claude exited with code $exitCode'));
      }
    } finally {
      _running = false;
      _process = null;
    }
  }

  /// Parse a single line of stream-json output.
  ///
  /// Known event types from claude --output-format stream-json:
  /// - {"type": "assistant", "message": {...}} — start of response
  /// - {"type": "content_block_delta", "delta": {"text": "..."}} — text chunk
  /// - {"type": "result", "result": "full text"} — final complete text
  ClaudeEvent? _parseLine(String line) {
    if (line.trim().isEmpty) return null;

    try {
      final json = jsonDecode(line) as Map<String, dynamic>;
      final type = json['type'] as String?;

      switch (type) {
        case 'content_block_delta':
          final delta = json['delta'] as Map<String, dynamic>?;
          final text = delta?['text'] as String?;
          if (text != null && text.isNotEmpty) {
            return ClaudeTextEvent(text);
          }
          return null;

        case 'result':
          final result = json['result'] as String? ?? '';
          return ClaudeResultEvent(result);

        // Other types (assistant, message_start, etc.) are ignored
        default:
          return null;
      }
    } catch (e) {
      // Not JSON — could be raw text output
      debugPrint('[ClaudeCli] Non-JSON line: $line');
      return null;
    }
  }

  /// Kill the running process if any.
  void cancel() {
    _process?.kill();
    _process = null;
    _running = false;
  }
}
