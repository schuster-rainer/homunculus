import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:flutterlisp/mcp/tools/dart_edit_tool.dart';

class MockMcpServer extends Mock implements McpServer {}

class MockRegisteredTool extends Mock implements RegisteredTool {}

void main() {
  late MockMcpServer server;
  late Directory tempDir;
  final callbacks = <String, ToolFunction>{};

  setUp(() async {
    server = MockMcpServer();
    tempDir = await Directory.systemTemp.createTemp('dart_edit_test_');
    callbacks.clear();

    when(() => server.registerTool(
          any(),
          description: any(named: 'description'),
          inputSchema: any(named: 'inputSchema'),
          callback: any(named: 'callback'),
          annotations: any(named: 'annotations'),
        )).thenAnswer((invocation) {
      final name = invocation.positionalArguments[0] as String;
      callbacks[name] =
          invocation.namedArguments[#callback] as ToolFunction;
      return MockRegisteredTool();
    });

    registerDartEditTool(server, tempDir.path);
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  group('dart_edit', () {
    test('read existing file', () async {
      final file = File('${tempDir.path}/lib/test.dart');
      await file.parent.create(recursive: true);
      await file.writeAsString('void main() {}');

      final result = await callbacks['dart_edit']!(
          {'path': 'lib/test.dart'}, _FakeExtra());
      expect(result.isError, isFalse);
      expect((result.content.first as TextContent).text, 'void main() {}');
    });

    test('read missing file', () async {
      final result = await callbacks['dart_edit']!(
          {'path': 'lib/missing.dart'}, _FakeExtra());
      expect(result.isError, isTrue);
      expect((result.content.first as TextContent).text,
          contains('File not found'));
    });

    test('write file', () async {
      final result = await callbacks['dart_edit']!(
          {'path': 'lib/new.dart', 'content': 'class Foo {}'}, _FakeExtra());
      expect(result.isError, isFalse);
      expect((result.content.first as TextContent).text, contains('Written'));

      final file = File('${tempDir.path}/lib/new.dart');
      expect(await file.readAsString(), 'class Foo {}');
    });

    test('path traversal blocked', () async {
      final result = await callbacks['dart_edit']!(
          {'path': '../../../etc/passwd'}, _FakeExtra());
      expect(result.isError, isTrue);
      expect((result.content.first as TextContent).text,
          contains('Path escapes project root'));
    });
  });

  group('dart_analyze', () {
    test('runs analyze and returns output', () async {
      // dart_analyze is registered alongside dart_edit
      expect(callbacks.containsKey('dart_analyze'), isTrue);

      final result = await callbacks['dart_analyze']!({}, _FakeExtra());
      // The temp dir isn't a real Dart project, but analyze should
      // still run and return some output (possibly "No issues found"
      // or an error about the project structure).
      final text = (result.content.first as TextContent).text;
      expect(text, isNotEmpty);
    });
  });
}

class _FakeExtra extends Fake implements RequestHandlerExtra {}
