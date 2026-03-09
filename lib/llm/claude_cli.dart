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

/// Signature for spawning a process (matches [Process.start]).
typedef ProcessStarter = Future<Process> Function(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
});

/// Result of running a process to completion.
///
/// Mirrors the fields of [ProcessResult] but is not final, so tests
/// can construct instances freely.
class RunResult {
  final int exitCode;
  final String stdout;
  final String stderr;
  RunResult({this.exitCode = 0, this.stdout = '', this.stderr = ''});
}

/// Signature for running a process to completion.
typedef ProcessRunner = Future<RunResult> Function(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
});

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
  final String Function()? systemPromptBuilder;
  final List<String> mcpConfigs;

  /// Injectable process starter for testing. Defaults to [Process.start].
  @visibleForTesting
  final ProcessStarter processStart;

  /// Injectable process runner for testing. Defaults to [Process.run].
  @visibleForTesting
  final ProcessRunner processRun;

  Process? _process;
  bool _running = false;

  ClaudeCli({
    this.model = 'sonnet',
    this.systemPrompt,
    this.systemPromptBuilder,
    this.mcpConfigs = const [],
    ProcessStarter? processStart,
    ProcessRunner? processRun,
  })  : processStart = processStart ?? Process.start,
        processRun = processRun ?? _defaultProcessRun;

  static Future<RunResult> _defaultProcessRun(
    String executable,
    List<String> arguments, {
    Map<String, String>? environment,
  }) async {
    final r = await Process.run(executable, arguments,
        environment: environment);
    return RunResult(
      exitCode: r.exitCode,
      stdout: r.stdout as String,
      stderr: r.stderr as String,
    );
  }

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
      debugPrint('[ClaudeCli] Stream completed');
      if (!controller.isClosed) controller.close();
    }).catchError((e, st) {
      debugPrint('[ClaudeCli] Error: $e');
      debugPrint('[ClaudeCli] Stack: $st');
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
      '--verbose',
      '--output-format', 'stream-json',
      '--model', model,
    ];

    final prompt = systemPromptBuilder?.call() ?? systemPrompt;
    if (prompt != null) {
      args.addAll(['--append-system-prompt', prompt]);
    }

    for (final config in mcpConfigs) {
      args.addAll(['--mcp-config', config]);
    }

    // The prompt itself
    args.add(userMessage);

    _running = true;

    try {
      // Copy current environment and unset CLAUDECODE to allow
      // spawning claude from within a Flutter app (which may itself
      // be running inside Claude Code during development).
      final env = Map<String, String>.from(Platform.environment);
      env.remove('CLAUDECODE');

      // Ensure common paths are in PATH — macOS GUI apps have a
      // restricted PATH that often misses ~/.local/bin, Homebrew, etc.
      final path = env['PATH'] ?? '';
      final extraPaths = [
        '/usr/local/bin',
        '/opt/homebrew/bin',
        '${env['HOME'] ?? '/Users/rainer'}/.local/bin',
      ];
      for (final p in extraPaths) {
        if (!path.contains(p)) {
          env['PATH'] = '$p:$path';
        }
      }

      // Resolve the actual binary path
      final which = await processRun('which', ['claude'], environment: env);
      final claudePath = which.stdout.trim();
      debugPrint('[ClaudeCli] which claude: "$claudePath" (exit ${which.exitCode})');
      if (which.exitCode != 0) {
        debugPrint('[ClaudeCli] which stderr: ${which.stderr}');
      }

      final executable = claudePath.isNotEmpty ? claudePath : 'claude';
      debugPrint('[ClaudeCli] Starting: $executable ${args.join(' ')}');
      debugPrint('[ClaudeCli] ENV keys: ${env.keys.where((k) => k.startsWith('CLAUDE') || k == 'PATH' || k == 'HOME').join(', ')}');
      debugPrint('[ClaudeCli] PATH: ${env['PATH']}');

      _process = await processStart(executable, args, environment: env);
      debugPrint('[ClaudeCli] PID: ${_process!.pid}');

      // Close stdin immediately — claude --print doesn't need it,
      // and leaving it open can cause the process to hang waiting.
      await _process!.stdin.close();
      debugPrint('[ClaudeCli] stdin closed');

      // Collect stderr in parallel (don't block stdout reading)
      final stderrBuffer = StringBuffer();
      _process!.stderr.transform(utf8.decoder).listen(
        (chunk) {
          stderrBuffer.write(chunk);
          debugPrint('[ClaudeCli] stderr chunk: ${chunk.trimRight()}');
        },
        onError: (e) => debugPrint('[ClaudeCli] stderr error: $e'),
        onDone: () => debugPrint('[ClaudeCli] stderr done'),
      );

      debugPrint('[ClaudeCli] Waiting for stdout...');

      // Parse stdout line by line (each line is a JSON object)
      int lineCount = 0;
      await for (final line
          in _process!.stdout.transform(utf8.decoder).transform(
                const LineSplitter(),
              )) {
        lineCount++;
        if (controller.isClosed) {
          debugPrint('[ClaudeCli] Controller closed, stopping read');
          break;
        }
        debugPrint('[ClaudeCli] stdout[$lineCount]: ${line.substring(0, line.length.clamp(0, 300))}');

        final event = parseLine(line);
        if (event != null) {
          controller.add(event);
        }
      }

      debugPrint('[ClaudeCli] stdout done ($lineCount lines)');

      final exitCode = await _process!.exitCode;
      debugPrint('[ClaudeCli] Exit code: $exitCode');

      final stderr = stderrBuffer.toString();
      if (stderr.isNotEmpty && !controller.isClosed) {
        controller.add(ClaudeErrorEvent(stderr));
      }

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
  @visibleForTesting
  ClaudeEvent? parseLine(String line) {
    if (line.trim().isEmpty) return null;

    try {
      final json = jsonDecode(line) as Map<String, dynamic>;
      final type = json['type'] as String?;
      debugPrint('[ClaudeCli] parsed type=$type');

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

        default:
          debugPrint('[ClaudeCli] ignored event: $type');
          return null;
      }
    } catch (e) {
      debugPrint('[ClaudeCli] Non-JSON line: $line');
      return null;
    }
  }

  /// Kill the running process if any.
  void cancel() {
    debugPrint('[ClaudeCli] cancel() called, pid=${_process?.pid}');
    _process?.kill();
    _process = null;
    _running = false;
  }
}
