import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/llm/claude_cli.dart';

// ---------------------------------------------------------------------------
// Fake Process for injectable testing
// ---------------------------------------------------------------------------

/// A fake [IOSink] whose close() completes immediately.
class _FakeIOSink implements IOSink {
  @override Encoding encoding = utf8;
  @override void add(List<int> data) {}
  @override void addError(Object error, [StackTrace? stackTrace]) {}
  @override Future addStream(Stream<List<int>> stream) async {}
  @override Future close() async {}
  @override Future get done => Future.value();
  @override Future flush() async {}
  @override void write(Object? object) {}
  @override void writeAll(Iterable objects, [String separator = '']) {}
  @override void writeCharCode(int charCode) {}
  @override void writeln([Object? object = '']) {}
}

/// A fake [Process] that emits controlled stdout/stderr streams.
class FakeProcess implements Process {
  final StreamController<List<int>> _stdoutController =
      StreamController<List<int>>();
  final StreamController<List<int>> _stderrController =
      StreamController<List<int>>();
  final Completer<int> _exitCodeCompleter = Completer<int>();
  bool _killed = false;

  @override
  int get pid => 12345;

  @override
  Stream<List<int>> get stdout => _stdoutController.stream;

  @override
  Stream<List<int>> get stderr => _stderrController.stream;

  @override
  IOSink get stdin => _FakeIOSink();

  @override
  Future<int> get exitCode => _exitCodeCompleter.future;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    _killed = true;
    return true;
  }

  bool get wasKilled => _killed;

  /// Emit a line on stdout (UTF-8 encoded with newline).
  void emitStdoutLine(String line) {
    _stdoutController.add(utf8.encode('$line\n'));
  }

  /// Emit a chunk on stderr.
  void emitStderr(String text) {
    _stderrController.add(utf8.encode(text));
  }

  /// Close stdout, stderr, and complete the exit code.
  void finish({int exitCode = 0}) {
    _stdoutController.close();
    _stderrController.close();
    _exitCodeCompleter.complete(exitCode);
  }
}

void main() {
  group('ClaudeEvent types', () {
    test('ClaudeTextEvent stores text', () {
      final event = ClaudeTextEvent('hello');
      expect(event.text, 'hello');
    });

    test('ClaudeResultEvent stores text', () {
      final event = ClaudeResultEvent('result');
      expect(event.text, 'result');
    });

    test('ClaudeErrorEvent stores message', () {
      final event = ClaudeErrorEvent('error');
      expect(event.message, 'error');
    });
  });

  group('ClaudeCli', () {
    test('constructor defaults', () {
      final cli = ClaudeCli();
      expect(cli.model, 'sonnet');
      expect(cli.isRunning, false);
    });

    test('constructor with params', () {
      final cli = ClaudeCli(
        model: 'opus',
        systemPrompt: 'test prompt',
        mcpConfigs: ['config.json'],
      );
      expect(cli.model, 'opus');
      expect(cli.systemPrompt, 'test prompt');
      expect(cli.mcpConfigs, ['config.json']);
    });

    test('cancel when not running does nothing', () {
      final cli = ClaudeCli();
      cli.cancel(); // should not throw
      expect(cli.isRunning, false);
    });
  });

  group('ClaudeCli.parseLine', () {
    late ClaudeCli cli;

    setUp(() {
      cli = ClaudeCli();
    });

    test('empty line returns null', () {
      expect(cli.parseLine(''), isNull);
      expect(cli.parseLine('   '), isNull);
    });

    test('non-JSON line returns null', () {
      expect(cli.parseLine('not json at all'), isNull);
    });

    test('content_block_delta with text', () {
      final line = jsonEncode({
        "type": "content_block_delta",
        "delta": {"text": "(+ 1 2)"}
      });
      final event = cli.parseLine(line);
      expect(event, isA<ClaudeTextEvent>());
      expect((event as ClaudeTextEvent).text, '(+ 1 2)');
    });

    test('content_block_delta with empty text returns null', () {
      final line = jsonEncode({
        "type": "content_block_delta",
        "delta": {"text": ""}
      });
      expect(cli.parseLine(line), isNull);
    });

    test('content_block_delta with null text returns null', () {
      final line = jsonEncode({
        "type": "content_block_delta",
        "delta": {}
      });
      expect(cli.parseLine(line), isNull);
    });

    test('content_block_delta with null delta returns null', () {
      final line = jsonEncode({
        "type": "content_block_delta",
      });
      expect(cli.parseLine(line), isNull);
    });

    test('result event', () {
      final line = jsonEncode({"type": "result", "result": "full text"});
      final event = cli.parseLine(line);
      expect(event, isA<ClaudeResultEvent>());
      expect((event as ClaudeResultEvent).text, 'full text');
    });

    test('result event with null result', () {
      final line = jsonEncode({"type": "result"});
      final event = cli.parseLine(line);
      expect(event, isA<ClaudeResultEvent>());
      expect((event as ClaudeResultEvent).text, '');
    });

    test('assistant event returns null', () {
      final line = jsonEncode({"type": "assistant", "message": {}});
      expect(cli.parseLine(line), isNull);
    });

    test('unknown type returns null', () {
      final line = jsonEncode({"type": "ping"});
      expect(cli.parseLine(line), isNull);
    });
  });

  group('ClaudeCli.prompt with fake process', () {
    late FakeProcess fakeProcess;

    /// Build a ClaudeCli with injectable fakes.
    ClaudeCli buildCli({
      String? systemPrompt,
      String Function()? systemPromptBuilder,
      List<String> mcpConfigs = const [],
      String whichStdout = '/usr/local/bin/claude',
      int whichExitCode = 0,
    }) {
      fakeProcess = FakeProcess();
      return ClaudeCli(
        model: 'test-model',
        systemPrompt: systemPrompt,
        systemPromptBuilder: systemPromptBuilder,
        mcpConfigs: mcpConfigs,
        processRun: (executable, arguments, {environment}) async {
          return RunResult(
            exitCode: whichExitCode,
            stdout: whichStdout,
            stderr: whichExitCode != 0 ? 'not found' : '',
          );
        },
        processStart: (executable, arguments, {environment}) async {
          return fakeProcess;
        },
      );
    }

    test('streams text events from stdout', () async {
      final cli = buildCli();
      final events = <ClaudeEvent>[];
      final stream = cli.prompt('hello');

      // Listen and collect
      final sub = stream.listen(events.add);

      // Give the async _run a tick to start
      await Future<void>.delayed(Duration.zero);

      // Emit stream-json lines
      fakeProcess.emitStdoutLine(
          jsonEncode({"type": "content_block_delta", "delta": {"text": "foo"}}));
      fakeProcess.emitStdoutLine(
          jsonEncode({"type": "content_block_delta", "delta": {"text": "bar"}}));
      fakeProcess.emitStdoutLine(
          jsonEncode({"type": "result", "result": "foobar"}));
      fakeProcess.finish(exitCode: 0);

      await sub.asFuture<void>();
      await sub.cancel();

      expect(events, hasLength(3));
      expect(events[0], isA<ClaudeTextEvent>());
      expect((events[0] as ClaudeTextEvent).text, 'foo');
      expect(events[1], isA<ClaudeTextEvent>());
      expect((events[1] as ClaudeTextEvent).text, 'bar');
      expect(events[2], isA<ClaudeResultEvent>());
      expect((events[2] as ClaudeResultEvent).text, 'foobar');
    });

    test('concurrent prompt returns error', () async {
      final cli = buildCli();

      // Start the first prompt (won't finish because we don't close fakeProcess)
      final stream1 = cli.prompt('first');
      // ignore stream1 but keep it alive
      final sub1 = stream1.listen((_) {});

      // Give _run a tick to set _running = true
      await Future<void>.delayed(Duration.zero);
      expect(cli.isRunning, isTrue);

      // Second prompt while first is running
      final events2 = await cli.prompt('second').toList();
      expect(events2, hasLength(1));
      expect(events2[0], isA<ClaudeErrorEvent>());
      expect((events2[0] as ClaudeErrorEvent).message,
          'A prompt is already in progress');

      // Cleanup
      fakeProcess.finish();
      await sub1.asFuture<void>();
      await sub1.cancel();
    });

    test('uses systemPrompt in args', () async {
      late List<String> capturedArgs;
      fakeProcess = FakeProcess();
      final cli = ClaudeCli(
        systemPrompt: 'Be a lisp bot',
        processRun: (executable, arguments, {environment}) async {
          return RunResult(stdout: '/usr/local/bin/claude');
        },
        processStart: (executable, arguments, {environment}) async {
          capturedArgs = arguments;
          return fakeProcess;
        },
      );

      final stream = cli.prompt('test');
      final sub = stream.listen((_) {});
      await Future<void>.delayed(Duration.zero);

      expect(capturedArgs, contains('--append-system-prompt'));
      expect(capturedArgs, contains('Be a lisp bot'));

      fakeProcess.finish();
      await sub.asFuture<void>();
      await sub.cancel();
    });

    test('uses systemPromptBuilder over systemPrompt', () async {
      late List<String> capturedArgs;
      fakeProcess = FakeProcess();
      final cli = ClaudeCli(
        systemPrompt: 'static prompt',
        systemPromptBuilder: () => 'dynamic prompt',
        processRun: (executable, arguments, {environment}) async {
          return RunResult(stdout: '/usr/local/bin/claude');
        },
        processStart: (executable, arguments, {environment}) async {
          capturedArgs = arguments;
          return fakeProcess;
        },
      );

      final stream = cli.prompt('test');
      final sub = stream.listen((_) {});
      await Future<void>.delayed(Duration.zero);

      expect(capturedArgs, contains('dynamic prompt'));
      expect(capturedArgs, isNot(contains('static prompt')));

      fakeProcess.finish();
      await sub.asFuture<void>();
      await sub.cancel();
    });

    test('includes mcp configs in args', () async {
      late List<String> capturedArgs;
      fakeProcess = FakeProcess();
      final cli = ClaudeCli(
        mcpConfigs: ['config1.json', 'config2.json'],
        processRun: (executable, arguments, {environment}) async {
          return RunResult(stdout: '/usr/local/bin/claude');
        },
        processStart: (executable, arguments, {environment}) async {
          capturedArgs = arguments;
          return fakeProcess;
        },
      );

      final stream = cli.prompt('test');
      final sub = stream.listen((_) {});
      await Future<void>.delayed(Duration.zero);

      expect(capturedArgs, contains('--mcp-config'));
      expect(capturedArgs, contains('config1.json'));
      expect(capturedArgs, contains('config2.json'));

      fakeProcess.finish();
      await sub.asFuture<void>();
      await sub.cancel();
    });

    test('reports non-zero exit code as error event', () async {
      final cli = buildCli();
      final events = <ClaudeEvent>[];
      final stream = cli.prompt('hello');
      final sub = stream.listen(events.add);

      await Future<void>.delayed(Duration.zero);
      fakeProcess.finish(exitCode: 1);

      await sub.asFuture<void>();
      await sub.cancel();

      // Should have at least one error about exit code
      final errorEvents =
          events.whereType<ClaudeErrorEvent>().toList();
      expect(errorEvents.any((e) => e.message.contains('exited with code 1')),
          isTrue);
    });

    test('reports stderr content as error event', () async {
      final cli = buildCli();
      final events = <ClaudeEvent>[];
      final stream = cli.prompt('hello');
      final sub = stream.listen(events.add);

      await Future<void>.delayed(Duration.zero);
      fakeProcess.emitStderr('Something went wrong');
      // Give stderr listener a chance
      await Future<void>.delayed(Duration.zero);
      fakeProcess.finish(exitCode: 0);

      await sub.asFuture<void>();
      await sub.cancel();

      final errorEvents = events.whereType<ClaudeErrorEvent>().toList();
      expect(
          errorEvents.any((e) => e.message.contains('Something went wrong')),
          isTrue);
    });

    test('resets _running after completion', () async {
      final cli = buildCli();
      final stream = cli.prompt('hello');
      final sub = stream.listen((_) {});

      await Future<void>.delayed(Duration.zero);
      expect(cli.isRunning, isTrue);

      fakeProcess.finish();
      await sub.asFuture<void>();
      await sub.cancel();

      expect(cli.isRunning, isFalse);
    });

    test('cancel kills process and resets state', () async {
      final cli = buildCli();
      final stream = cli.prompt('hello');
      final sub = stream.listen((_) {});

      await Future<void>.delayed(Duration.zero);
      expect(cli.isRunning, isTrue);

      cli.cancel();
      expect(cli.isRunning, isFalse);
      expect(fakeProcess.wasKilled, isTrue);

      // Finish the fake process so the stream completes
      fakeProcess.finish();
      await sub.asFuture<void>();
      await sub.cancel();
    });

    test('which failing falls back to "claude" executable', () async {
      late String capturedExecutable;
      fakeProcess = FakeProcess();
      final cli = ClaudeCli(
        processRun: (executable, arguments, {environment}) async {
          return RunResult(
            exitCode: 1,
            stdout: '',
            stderr: 'which: claude: not found',
          );
        },
        processStart: (executable, arguments, {environment}) async {
          capturedExecutable = executable;
          return fakeProcess;
        },
      );

      final stream = cli.prompt('test');
      final sub = stream.listen((_) {});
      await Future<void>.delayed(Duration.zero);

      expect(capturedExecutable, 'claude');

      fakeProcess.finish();
      await sub.asFuture<void>();
      await sub.cancel();
    });

    test('processStart throwing emits error event', () async {
      final cli = ClaudeCli(
        processRun: (executable, arguments, {environment}) async {
          return RunResult(stdout: '/usr/local/bin/claude');
        },
        processStart: (executable, arguments, {environment}) async {
          throw const OSError('spawn failed');
        },
      );

      final events = await cli.prompt('test').toList();
      expect(events, hasLength(1));
      expect(events[0], isA<ClaudeErrorEvent>());
      expect((events[0] as ClaudeErrorEvent).message,
          contains('spawn failed'));
      expect(cli.isRunning, isFalse);
    });

    test('ignores non-JSON and unknown-type stdout lines', () async {
      final cli = buildCli();
      final events = <ClaudeEvent>[];
      final stream = cli.prompt('hello');
      final sub = stream.listen(events.add);

      await Future<void>.delayed(Duration.zero);

      // Non-JSON line
      fakeProcess.emitStdoutLine('not json');
      // Unknown type
      fakeProcess.emitStdoutLine(jsonEncode({"type": "ping"}));
      // Valid text
      fakeProcess.emitStdoutLine(jsonEncode({
        "type": "content_block_delta",
        "delta": {"text": "ok"}
      }));
      fakeProcess.finish();

      await sub.asFuture<void>();
      await sub.cancel();

      // Only the valid text event should come through
      expect(events, hasLength(1));
      expect(events[0], isA<ClaudeTextEvent>());
      expect((events[0] as ClaudeTextEvent).text, 'ok');
    });

    test('no systemPrompt means no --append-system-prompt arg', () async {
      late List<String> capturedArgs;
      fakeProcess = FakeProcess();
      final cli = ClaudeCli(
        processRun: (executable, arguments, {environment}) async {
          return RunResult(stdout: '/usr/local/bin/claude');
        },
        processStart: (executable, arguments, {environment}) async {
          capturedArgs = arguments;
          return fakeProcess;
        },
      );

      final stream = cli.prompt('test');
      final sub = stream.listen((_) {});
      await Future<void>.delayed(Duration.zero);

      expect(capturedArgs, isNot(contains('--append-system-prompt')));

      fakeProcess.finish();
      await sub.asFuture<void>();
      await sub.cancel();
    });
  });
}
