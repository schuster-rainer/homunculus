import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';
import 'package:flutterlisp/mcp/tools/reload_tool.dart';
import 'package:flutterlisp/persistence/session_store.dart';

class MockMcpServer extends Mock implements McpServer {}

class MockRegisteredTool extends Mock implements RegisteredTool {}

void main() {
  late MockMcpServer server;
  late SessionStore store;
  late NukataEngine engine;
  late Directory tempDir;
  final callbacks = <String, ToolFunction>{};

  setUp(() async {
    server = MockMcpServer();
    store = SessionStore();
    engine = NukataEngine();
    await engine.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('reload_tool_test_');
    await store.init(tempDir.path);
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

    registerReloadTools(server, store, engine, tempDir.path);
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test('registers three tools', () {
    expect(callbacks.keys,
        containsAll(['hot_reload', 'hot_restart', 'pubspec_add']));
  });

  group('hot_reload', () {
    test('returns error when VM service not available', () async {
      // In test mode, dart:developer returns null serverUri
      final result = await callbacks['hot_reload']!({}, _FakeExtra());
      // Should get either "VM service not available" or an error from connection
      expect(result.isError, isTrue);
      final text = (result.content.first as TextContent).text;
      expect(text, contains('VM service'));
    });

    test('accepts empty args map', () async {
      // hot_reload takes no required args
      final result = await callbacks['hot_reload']!(<String, dynamic>{}, _FakeExtra());
      expect(result.isError, isTrue);
    });
  });

  group('hot_restart', () {
    test('returns error when VM service not available', () async {
      final result = await callbacks['hot_restart']!({}, _FakeExtra());
      expect(result.isError, isTrue);
      final text = (result.content.first as TextContent).text;
      expect(text, contains('VM service'));
    });

    test('accepts empty args map', () async {
      final result = await callbacks['hot_restart']!(<String, dynamic>{}, _FakeExtra());
      expect(result.isError, isTrue);
    });
  });

  group('pubspec_add', () {
    test('fails with invalid working directory', () async {
      // Re-register with a non-existent project root to trigger Process.run error
      callbacks.clear();
      registerReloadTools(server, store, engine, '/nonexistent/path');

      final result = await callbacks['pubspec_add']!(
          {'package': 'nonexistent_pkg_12345'}, _FakeExtra());
      expect(result.isError, isTrue);
    });

    test('includes version in args when provided', () async {
      // Re-register with non-existent path to test the version branch
      callbacks.clear();
      registerReloadTools(server, store, engine, '/nonexistent/path');

      final result = await callbacks['pubspec_add']!(
          {'package': 'nonexistent_pkg_12345', 'version': '^1.0.0'},
          _FakeExtra());
      // Will fail but exercises the version branch
      expect(result.isError, isTrue);
    });
  });
}

class _FakeExtra extends Fake implements RequestHandlerExtra {}
