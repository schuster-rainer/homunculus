import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';
import 'package:flutterlisp/mcp/tools/state_tool.dart';
import 'package:flutterlisp/widgets/state_atoms.dart';

class MockMcpServer extends Mock implements McpServer {}

class MockRegisteredTool extends Mock implements RegisteredTool {}

void main() {
  late MockMcpServer server;
  late StateAtoms atoms;
  late NukataEngine engine;
  final callbacks = <String, ToolFunction>{};

  setUp(() async {
    server = MockMcpServer();
    atoms = StateAtoms();
    engine = NukataEngine();
    await engine.ensureInitialized();
    atoms.installInto(engine);
    callbacks.clear();

    when(() => server.registerTool(
          any(),
          description: any(named: 'description'),
          inputSchema: any(named: 'inputSchema'),
          callback: any(named: 'callback'),
        )).thenAnswer((invocation) {
      final name = invocation.positionalArguments[0] as String;
      callbacks[name] =
          invocation.namedArguments[#callback] as ToolFunction;
      return MockRegisteredTool();
    });

    registerStateTools(server, atoms);
  });

  group('get_state', () {
    test('get all atoms', () async {
      await engine.eval('(def! "x" 42)');
      await engine.eval('(def! "y" 99)');

      final result = await callbacks['get_state']!({}, _FakeExtra());
      final text = (result.content.first as TextContent).text;
      expect(text, contains('"x":42'));
      expect(text, contains('"y":99'));
    });

    test('get single atom', () async {
      await engine.eval('(def! "counter" 7)');

      final result =
          await callbacks['get_state']!({'name': 'counter'}, _FakeExtra());
      final text = (result.content.first as TextContent).text;
      expect(text, contains('"counter":7'));
    });

    test('get missing atom returns error', () async {
      final result =
          await callbacks['get_state']!({'name': 'nope'}, _FakeExtra());
      expect(result.isError, isTrue);
      expect((result.content.first as TextContent).text,
          contains('No atom named "nope"'));
    });
  });

  group('set_state', () {
    test('set JSON value', () async {
      await engine.eval('(def! "counter" 0)');

      final result = await callbacks['set_state']!(
          {'name': 'counter', 'value': '42'}, _FakeExtra());
      expect(result.isError, isFalse);
      expect(atoms.getAtom('counter')!.value, 42);
    });

    test('set string fallback', () async {
      await engine.eval('(def! "label" "old")');

      final result = await callbacks['set_state']!(
          {'name': 'label', 'value': 'hello world'}, _FakeExtra());
      expect(result.isError, isFalse);
      expect(atoms.getAtom('label')!.value, 'hello world');
    });

    test('set missing atom returns error', () async {
      final result = await callbacks['set_state']!(
          {'name': 'nope', 'value': '1'}, _FakeExtra());
      expect(result.isError, isTrue);
    });
  });
}

class _FakeExtra extends Fake implements RequestHandlerExtra {}
