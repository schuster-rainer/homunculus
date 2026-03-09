import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:flutterlisp/engine/lisp_engine.dart';
import 'package:flutterlisp/eval_bridge.dart';
import 'package:flutterlisp/mcp/tools/eval_tool.dart';

class MockMcpServer extends Mock implements McpServer {}

class MockEvalBridge extends Mock implements EvalBridge {}

class MockLispEngine extends Mock implements LispEngine {}

class MockRegisteredTool extends Mock implements RegisteredTool {}

void main() {
  group('splitExpressions', () {
    test('single expression', () {
      expect(splitExpressions('(+ 1 2)'), ['(+ 1 2)']);
    });

    test('multiple expressions', () {
      expect(splitExpressions('(+ 1 2) (* 3 4)'), ['(+ 1 2)', '(* 3 4)']);
    });

    test('nested expression', () {
      expect(splitExpressions('(column (text "hi"))'), ['(column (text "hi"))']);
    });

    test('with strings containing parens', () {
      expect(splitExpressions('(text "hello (world)")'),
          ['(text "hello (world)")']);
    });

    test('with escaped quotes', () {
      final exprs = splitExpressions(r'(text "say \"hi\"")');
      expect(exprs.length, 1);
    });

    test('with comments', () {
      expect(splitExpressions('; comment\n(+ 1 2)'), ['(+ 1 2)']);
    });

    test('comment between expressions', () {
      expect(splitExpressions('(+ 1 2) ; a comment\n(* 3 4)'),
          ['(+ 1 2)', '(* 3 4)']);
    });

    test('empty string', () {
      expect(splitExpressions(''), isEmpty);
    });

    test('only whitespace', () {
      expect(splitExpressions('   \n  '), isEmpty);
    });

    test('unbalanced parens → no results', () {
      expect(splitExpressions('(+ 1'), isEmpty);
    });

    test('string at start of source', () {
      // Quote at i==0 edge case
      expect(splitExpressions('"hello" (+ 1 2)'), ['(+ 1 2)']);
    });
  });

  group('buildErrorResult', () {
    late MockLispEngine engine;

    setUp(() {
      engine = MockLispEngine();
    });

    test('basic error without "not defined"', () {
      final entry = EvalEntry('(bad)', error: 'Some error occurred');
      when(() => engine.getEnvironment()).thenReturn({});

      final result = buildErrorResult(entry, engine, '/project');
      final text = (result.content.first as TextContent).text;

      expect(text, contains('Error: Some error occurred'));
      expect(text, isNot(contains('Self-Evolution Hint')));
      expect(result.isError, true);
    });

    test('unknown function error includes self-evolution hint', () {
      final entry =
          EvalEntry('(my-widget)', error: 'my-widget is not defined');
      when(() => engine.getEnvironment()).thenReturn({
        'text': 'fn',
        'column': 'fn',
        '#internal': 'fn',
        '_private': 'fn',
        'def!': 'fn',
      });

      final result = buildErrorResult(entry, engine, '/project');
      final text = (result.content.first as TextContent).text;

      expect(text, contains('Self-Evolution Hint'));
      expect(text, contains('dart_edit'));
      // Should include 'text' and 'column' but not '#internal', '_private', 'def!'
      expect(text, contains('column'));
      expect(text, contains('text'));
      expect(text, isNot(contains('#internal')));
    });

    test('error with "unknown" triggers hint', () {
      final entry = EvalEntry('(foo)', error: 'unknown symbol: foo');
      when(() => engine.getEnvironment()).thenReturn({});

      final result = buildErrorResult(entry, engine, '/project');
      final text = (result.content.first as TextContent).text;
      expect(text, contains('Self-Evolution Hint'));
    });

    test('error with "Undefined" triggers hint', () {
      final entry = EvalEntry('(foo)', error: 'Undefined variable: foo');
      when(() => engine.getEnvironment()).thenReturn({});

      final result = buildErrorResult(entry, engine, '/project');
      final text = (result.content.first as TextContent).text;
      expect(text, contains('Self-Evolution Hint'));
    });

    test('empty bindings does not show available bindings line', () {
      final entry = EvalEntry('(foo)', error: 'not defined');
      when(() => engine.getEnvironment()).thenReturn({});

      final result = buildErrorResult(entry, engine, '/project');
      final text = (result.content.first as TextContent).text;
      expect(text, isNot(contains('Available bindings:')));
    });
  });

  group('registerEvalTool callback', () {
    late MockMcpServer server;
    late MockEvalBridge bridge;
    late MockLispEngine engine;
    late ToolFunction capturedCallback;

    setUp(() {
      server = MockMcpServer();
      bridge = MockEvalBridge();
      engine = MockLispEngine();

      when(() => bridge.engine).thenReturn(engine);

      // Capture the callback when registerTool is called
      when(() => server.registerTool(
            any(),
            description: any(named: 'description'),
            inputSchema: any(named: 'inputSchema'),
            callback: any(named: 'callback'),
          )).thenAnswer((invocation) {
        capturedCallback =
            invocation.namedArguments[#callback] as ToolFunction;
        return MockRegisteredTool();
      });

      registerEvalTool(server, bridge, '/project');
    });

    test('success with non-widget result', () async {
      when(() => bridge.eval('(+ 1 2)', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(+ 1 2)', result: 42));

      final result =
          await capturedCallback({'source': '(+ 1 2)'}, _FakeExtra());
      final text = (result.content.first as TextContent).text;
      expect(text, '42');
      expect(result.isError, isFalse);
    });

    test('error result', () async {
      when(() => bridge.eval('(bad)', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(bad)', error: 'boom'));
      when(() => engine.getEnvironment()).thenReturn({});

      final result =
          await capturedCallback({'source': '(bad)'}, _FakeExtra());
      expect(result.isError, isTrue);
    });

    test('widget result returns Widget type description', () async {
      final widget = Container();
      when(() => bridge.eval('(text "hi")', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(text "hi")', result: widget));

      final result =
          await capturedCallback({'source': '(text "hi")'}, _FakeExtra());
      final text = (result.content.first as TextContent).text;
      expect(text, contains('Widget:'));
      expect(text, contains('Container'));
      expect(result.isError, isFalse);
    });
  });

  group('registerStreamEvalTool callback', () {
    late MockMcpServer server;
    late MockEvalBridge bridge;
    late MockLispEngine engine;
    late ToolFunction capturedCallback;

    setUp(() {
      server = MockMcpServer();
      bridge = MockEvalBridge();
      engine = MockLispEngine();

      when(() => bridge.engine).thenReturn(engine);

      // Capture the second registerTool call (stream eval)
      when(() => server.registerTool(
            any(),
            description: any(named: 'description'),
            inputSchema: any(named: 'inputSchema'),
            callback: any(named: 'callback'),
          )).thenAnswer((invocation) {
        capturedCallback =
            invocation.namedArguments[#callback] as ToolFunction;
        return MockRegisteredTool();
      });

      registerStreamEvalTool(server, bridge, '/project');
    });

    test('empty expressions returns error', () async {
      final result =
          await capturedCallback({'source': ''}, _FakeExtra());
      expect(result.isError, isTrue);
      expect((result.content.first as TextContent).text,
          'No complete expressions found');
    });

    test('multiple successful expressions', () async {
      when(() => bridge.eval('(+ 1 2)', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(+ 1 2)', result: 3));
      when(() => bridge.eval('(* 3 4)', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(* 3 4)', result: 12));

      final result =
          await capturedCallback({'source': '(+ 1 2) (* 3 4)'}, _FakeExtra());
      final text = (result.content.first as TextContent).text;
      expect(text, contains('2/2'));
      expect(text, contains('✓'));
      expect(result.isError, isFalse);
    });

    test('widget result shows Widget type and canvas updated', () async {
      final widget = Container();
      when(() => bridge.eval('(def! "x" 1)', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(def! "x" 1)', result: 1));
      when(() => bridge.eval('(text "hi")', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(text "hi")', result: widget));

      final result = await capturedCallback(
          {'source': '(def! "x" 1) (text "hi")'}, _FakeExtra());
      final text = (result.content.first as TextContent).text;
      expect(text, contains('2/2'));
      expect(text, contains('Widget: Container'));
      expect(text, contains('Canvas updated: Container'));
      expect(result.isError, isFalse);
    });

    test('error stops evaluation', () async {
      when(() => bridge.eval('(+ 1 2)', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(+ 1 2)', result: 3));
      when(() => bridge.eval('(bad)', source: 'mcp'))
          .thenAnswer((_) async => EvalEntry('(bad)', error: 'boom'));
      when(() => engine.getEnvironment()).thenReturn({});

      final result = await capturedCallback(
          {'source': '(+ 1 2) (bad) (* 3 4)'}, _FakeExtra());
      expect(result.isError, isTrue);
      final text = (result.content.first as TextContent).text;
      expect(text, contains('2/3'));
    });
  });
}

class _FakeExtra extends Fake implements RequestHandlerExtra {}
