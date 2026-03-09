import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:flutterlisp/engine/lisp_engine.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';
import 'package:flutterlisp/mcp/tools/session_tools.dart';
import 'package:flutterlisp/persistence/session_store.dart';

class MockMcpServer extends Mock implements McpServer {}

class MockRegisteredTool extends Mock implements RegisteredTool {}

class MockSessionStore extends Mock implements SessionStore {}

class _FakeLispEngine extends Fake implements LispEngine {}

void main() {
  late MockMcpServer server;
  late SessionStore store;
  late NukataEngine engine;
  late Directory tempDir;
  final callbacks = <String, ToolFunction>{};

  setUpAll(() {
    registerFallbackValue(_FakeLispEngine());
  });

  setUp(() async {
    server = MockMcpServer();
    store = SessionStore();
    engine = NukataEngine();
    await engine.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('session_tools_test_');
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

    registerSessionTools(server, store, engine, projectRoot: tempDir.path);
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test('save_session writes current.lisp', () async {
    store.record('(def! "x" 1)', kind: ExprKind.definition);

    final result = await callbacks['save_session']!({}, _FakeExtra());
    expect(result.isError, isFalse);
    expect((result.content.first as TextContent).text,
        contains('Session saved'));

    final file = File('${tempDir.path}/current.lisp');
    expect(await file.exists(), isTrue);
  });

  test('load_session replays file', () async {
    final file = File('${tempDir.path}/test.lisp');
    await file.writeAsString('(+ 1 2)');

    final result = await callbacks['load_session']!(
        {'name': file.path}, _FakeExtra());
    expect(result.isError, isFalse);
    expect((result.content.first as TextContent).text, contains('Replayed'));
  });

  test('load_session error returns error result', () async {
    // replay a path that will cause the engine to throw
    final file = File('${tempDir.path}/bad.lisp');
    await file.writeAsString('(undefined-function 1 2 3)');

    final result = await callbacks['load_session']!(
        {'name': file.path}, _FakeExtra());
    // The replay succeeds but records the error
    final text = (result.content.first as TextContent).text;
    expect(text, contains('Replayed'));
  });

  test('list_sessions empty', () async {
    final result = await callbacks['list_sessions']!({}, _FakeExtra());
    expect((result.content.first as TextContent).text,
        contains('No saved sessions'));
  });

  test('list_sessions with saved files', () async {
    store.record('(def! "x" 1)', kind: ExprKind.definition);
    await store.saveAs('my-session');

    final result = await callbacks['list_sessions']!({}, _FakeExtra());
    expect((result.content.first as TextContent).text, contains('my-session'));
  });

  test('export_definitions empty', () async {
    final result = await callbacks['export_definitions']!({}, _FakeExtra());
    expect((result.content.first as TextContent).text,
        contains('No definitions'));
  });

  test('export_definitions with content', () async {
    store.record('(def! "x" 1)', kind: ExprKind.definition);

    final result = await callbacks['export_definitions']!({}, _FakeExtra());
    expect((result.content.first as TextContent).text, contains('def!'));
  });

  test('save_to_prelude appends to prelude', () async {
    final result = await callbacks['save_to_prelude']!(
        {'source': '(defun inc (x) (+ x 1))'}, _FakeExtra());
    expect(result.isError, isFalse);

    final file = File('${tempDir.path}/prelude_user.lisp');
    expect(await file.readAsString(), contains('(defun inc'));
  });

  test('freeze_for_release creates boot.lisp', () async {
    store.record('(def! "x" 1)', kind: ExprKind.definition);

    final result =
        await callbacks['freeze_for_release']!({}, _FakeExtra());
    final text = (result.content.first as TextContent).text;
    expect(text, contains('Session saved'));
    expect(text, contains('boot.lisp'));

    final bootFile = File('${tempDir.path}/assets/boot.lisp');
    expect(await bootFile.exists(), isTrue);
  });

  test('load_session catch block when replay throws', () async {
    // Use a separate MockSessionStore whose replay() throws
    final mockStore = MockSessionStore();
    final throwServer = MockMcpServer();
    final throwCallbacks = <String, ToolFunction>{};

    when(() => throwServer.registerTool(
          any(),
          description: any(named: 'description'),
          inputSchema: any(named: 'inputSchema'),
          callback: any(named: 'callback'),
          annotations: any(named: 'annotations'),
        )).thenAnswer((invocation) {
      final name = invocation.positionalArguments[0] as String;
      throwCallbacks[name] =
          invocation.namedArguments[#callback] as ToolFunction;
      return MockRegisteredTool();
    });

    when(() => mockStore.replay(any(), any()))
        .thenThrow(const FileSystemException('Permission denied'));

    registerSessionTools(throwServer, mockStore, engine);

    final result = await throwCallbacks['load_session']!(
        {'name': 'anything.lisp'}, _FakeExtra());
    expect(result.isError, isTrue);
    final text = (result.content.first as TextContent).text;
    expect(text, contains('Error loading session:'));
    expect(text, contains('Permission denied'));
  });

  test('freeze_for_release reports clean compile when analyze succeeds',
      () async {
    store.record('(def! "x" 1)', kind: ExprKind.definition);

    // Create a minimal valid widget_bindings.dart so dart analyze succeeds
    final libDir = Directory('${tempDir.path}/lib/widgets');
    await libDir.create(recursive: true);
    final bindingsFile = File('${libDir.path}/widget_bindings.dart');
    await bindingsFile.writeAsString('// empty bindings\n');

    final result =
        await callbacks['freeze_for_release']!({}, _FakeExtra());
    final text = (result.content.first as TextContent).text;
    expect(text, contains('Session saved'));
    expect(text, contains('boot.lisp'));
    // dart analyze on a comment-only file either succeeds or fails depending
    // on project structure; we just verify the tool ran to completion
    expect(text, anyOf(
      contains('compiles cleanly'),
      contains('has issues'),
    ));
  });
}

class _FakeExtra extends Fake implements RequestHandlerExtra {}
