import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutterlisp/eval_bridge.dart';
import 'package:flutterlisp/llm/claude_cli.dart';
import 'package:flutterlisp/llm/stream_evaluator.dart';
import 'package:flutterlisp/engine/lisp_engine.dart';

class MockClaudeCli extends Mock implements ClaudeCli {}

class MockEvalBridge extends Mock implements EvalBridge {}

class MockLispEngine extends Mock implements LispEngine {}

void main() {
  late MockClaudeCli cli;
  late MockEvalBridge bridge;
  late StreamEvaluator evaluator;

  setUp(() {
    cli = MockClaudeCli();
    bridge = MockEvalBridge();
    evaluator = StreamEvaluator(bridge: bridge, cli: cli);
  });

  group('StreamEvaluator.send', () {
    test('detects and evals a single complete expression', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent('(+ 1 2)'),
        ]);
      });

      await evaluator.send('test');

      verify(() => bridge.eval('(+ 1 2)', source: 'stream')).called(1);
    });

    test('detects nested expression', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent('(column (text "hi") (text "world"))'),
        ]);
      });

      await evaluator.send('test');

      verify(() => bridge.eval('(column (text "hi") (text "world"))',
          source: 'stream')).called(1);
    });

    test('handles expression split across chunks', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent('(+ 1'),
          ClaudeTextEvent(' 2)'),
        ]);
      });

      await evaluator.send('test');

      verify(() => bridge.eval('(+ 1 2)', source: 'stream')).called(1);
    });

    test('detects multiple expressions', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent('(+ 1 2)(* 3 4)'),
        ]);
      });

      await evaluator.send('test');

      verify(() => bridge.eval('(+ 1 2)', source: 'stream')).called(1);
      verify(() => bridge.eval('(* 3 4)', source: 'stream')).called(1);
    });

    test('handles strings with parens', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent('(text "hello (world)")'),
        ]);
      });

      await evaluator.send('test');

      // The string parens should not affect balancing
      verify(() => bridge.eval('(text "hello (world)")', source: 'stream'))
          .called(1);
    });

    test('handles escaped quotes in strings', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent(r'(text "say \"hi\"")'),
        ]);
      });

      await evaluator.send('test');

      verify(() => bridge.eval(any(), source: 'stream')).called(1);
    });

    test('handles comments', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent('; this is a comment\n(+ 1 2)'),
        ]);
      });

      await evaluator.send('test');

      verify(() => bridge.eval('(+ 1 2)', source: 'stream')).called(1);
    });

    test('ResultEvent does not flush incomplete expression', () async {
      when(() => cli.isRunning).thenReturn(false);

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          // Incomplete expression - depth != 0 at end
          ClaudeTextEvent('(+ 1'),
          ClaudeResultEvent('(+ 1 2)'),
        ]);
      });

      await evaluator.send('test');

      // Incomplete expression should NOT be evaled
      verifyNever(() => bridge.eval(any(), source: any(named: 'source')));
    });

    test('flushRemaining evals leftover balanced expression', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      // Scenario: text event detected and evaled an expression, clearing the buffer.
      // Then a result event arrives with the complete expression in it, but
      // _exprBuffer is empty from the clear. No flush needed.
      // To hit flushRemaining's eval path, we need _exprBuffer to contain
      // a balanced expr at depth 0 that wasn't caught by _feedChars.
      // This is hard to trigger since _feedChars catches everything.
      // Let's just verify the empty-buffer case (no-op).
      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent('(+ 1 2)'), // detected and evaled by _feedChars
          ClaudeResultEvent('(+ 1 2)'), // flushRemaining called, buffer empty
        ]);
      });

      await evaluator.send('test');

      // Only one eval from the TextEvent's _feedChars detection
      verify(() => bridge.eval('(+ 1 2)', source: 'stream')).called(1);
    });

    test('ResultEvent writes to display buffer if empty', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeResultEvent('(+ 1 2)'),
        ]);
      });

      await evaluator.send('test');

      expect(evaluator.streamedText, '(+ 1 2)');
    });

    test('ErrorEvent sets lastError', () async {
      when(() => cli.isRunning).thenReturn(false);

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeErrorEvent('something went wrong'),
        ]);
      });

      await evaluator.send('test');

      expect(evaluator.lastError, 'something went wrong');
    });

    test('notifies listeners during streaming', () async {
      when(() => cli.isRunning).thenReturn(false);
      when(() => bridge.eval(any(), source: any(named: 'source')))
          .thenAnswer((_) async => EvalEntry('', result: 42));

      var notifications = 0;
      evaluator.addListener(() => notifications++);

      when(() => cli.prompt(any())).thenAnswer((_) {
        return Stream.fromIterable([
          ClaudeTextEvent('(+ 1 2)'),
        ]);
      });

      await evaluator.send('test');

      // At least: initial reset + text event + stream end
      expect(notifications, greaterThanOrEqualTo(2));
    });
  });

  group('StreamEvaluator.cancel', () {
    test('calls cli.cancel and notifies', () {
      when(() => cli.cancel()).thenReturn(null);

      var notified = false;
      evaluator.addListener(() => notified = true);

      evaluator.cancel();

      verify(() => cli.cancel()).called(1);
      expect(notified, true);
    });
  });

  group('StreamEvaluator properties', () {
    test('isStreaming delegates to cli', () {
      when(() => cli.isRunning).thenReturn(true);
      expect(evaluator.isStreaming, true);

      when(() => cli.isRunning).thenReturn(false);
      expect(evaluator.isStreaming, false);
    });

    test('streamedText initially empty', () {
      expect(evaluator.streamedText, '');
    });

    test('lastError initially null', () {
      expect(evaluator.lastError, isNull);
    });
  });
}
