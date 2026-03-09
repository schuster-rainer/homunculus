import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/eval_bridge.dart';
import 'package:flutterlisp/mcp/server.dart';
import 'package:flutterlisp/persistence/session_store.dart';
import 'package:flutterlisp/widgets/state_atoms.dart';
import 'package:flutterlisp/widgets/widget_bindings.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';

void main() {
  late NukataEngine engine;
  late EvalBridge bridge;
  late StateAtoms atoms;
  late SessionStore store;
  late Directory tempDir;
  late HomunculusMcpServer mcp;

  setUp(() async {
    engine = NukataEngine();
    await engine.ensureInitialized();
    atoms = StateAtoms();
    atoms.installInto(engine);
    store = SessionStore();
    tempDir = await Directory.systemTemp.createTemp('server_test_');
    await store.init(tempDir.path);
    bridge = EvalBridge(engine);
    bridge.attachStore(store);
    mcp = HomunculusMcpServer(
      engine: engine,
      bridge: bridge,
      atoms: atoms,
      store: store,
      projectRoot: tempDir.path,
    );
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test('HomunculusMcpServer constructor and properties', () {
    final m = HomunculusMcpServer(
      engine: engine,
      bridge: bridge,
      atoms: atoms,
      store: store,
      projectRoot: tempDir.path,
      port: 4001,
    );
    expect(m.port, 4001);
    expect(m.engine, engine);
    expect(m.projectRoot, tempDir.path);
  });

  test('default port is 3001', () {
    expect(mcp.port, 3001);
  });

  group('stop without start', () {
    test('stop is safe to call without start', () async {
      // Should not throw
      await mcp.stop();
    });
  });

  group('start and stop', () {
    test('starts and stops on a high port', () async {
      final m = HomunculusMcpServer(
        engine: engine,
        bridge: bridge,
        atoms: atoms,
        store: store,
        projectRoot: tempDir.path,
        port: 19876,
      );
      await m.start();
      // Server should be running — verify by stopping cleanly
      await m.stop();
    });

    test('createServerForSession registers tools and resources', () async {
      installWidgetBindings(engine);

      // Create a widget_bindings.dart file for the resource handler
      final wbDir = Directory('${tempDir.path}/lib/widgets');
      await wbDir.create(recursive: true);
      await File('${wbDir.path}/widget_bindings.dart')
          .writeAsString('// bindings');

      final m = HomunculusMcpServer(
        engine: engine,
        bridge: bridge,
        atoms: atoms,
        store: store,
        projectRoot: tempDir.path,
        port: 19877,
      );

      // Call createServerForSession directly to exercise
      // _registerTools and _registerResources
      final server = m.createServerForSession('test-session');
      expect(server, isNotNull);
    });
  });

  group('handleGetEnvironment', () {
    test('returns sorted environment entries, excluding # prefixed', () async {
      engine.define('foo', 42);
      engine.define('bar', 'hello');

      final result = await mcp.handleGetEnvironment({});

      expect(result.content, isNotEmpty);
      final text = (result.content.first as dynamic).text as String;
      // Should contain our defined symbols
      expect(text, contains('foo: 42'));
      expect(text, contains('bar: "hello"'));
      // Should be sorted
      final lines = text.split('\n');
      final barIdx = lines.indexWhere((l) => l.startsWith('bar:'));
      final fooIdx = lines.indexWhere((l) => l.startsWith('foo:'));
      expect(barIdx, lessThan(fooIdx));
    });

    test('filters out entries starting with #', () async {
      // The engine may have internal #-prefixed symbols.
      // Verify they are excluded.
      final result = await mcp.handleGetEnvironment({});
      final text = (result.content.first as dynamic).text as String;
      final lines = text.split('\n');
      for (final line in lines) {
        expect(line.startsWith('#'), isFalse,
            reason: 'Should not include #-prefixed entries: $line');
      }
    });
  });

  group('handleReadEnvironment', () {
    test('returns environment as text/plain resource', () async {
      engine.define('myvar', 99);

      final uri = Uri.parse('homunculus://state/environment');
      final result = await mcp.handleReadEnvironment(uri);

      expect(result.contents, hasLength(1));
      final content = result.contents.first;
      expect(content.uri, uri.toString());
      expect(content.mimeType, 'text/plain');
      final text = (content as dynamic).text as String;
      expect(text, contains('myvar: 99'));
    });
  });

  group('handleReadWidgetBindings', () {
    test('returns file content when file exists', () async {
      final wbDir = Directory('${tempDir.path}/lib/widgets');
      await wbDir.create(recursive: true);
      await File('${wbDir.path}/widget_bindings.dart')
          .writeAsString('void install() {}');

      final uri = Uri.parse('homunculus://source/widget_bindings');
      final result = await mcp.handleReadWidgetBindings(uri);

      expect(result.contents, hasLength(1));
      final content = result.contents.first;
      expect(content.uri, uri.toString());
      expect(content.mimeType, 'text/x-dart');
      final text = (content as dynamic).text as String;
      expect(text, 'void install() {}');
    });

    test('returns "// not found" when file does not exist', () async {
      final uri = Uri.parse('homunculus://source/widget_bindings');
      final result = await mcp.handleReadWidgetBindings(uri);

      final text = (result.contents.first as dynamic).text as String;
      expect(text, '// not found');
    });
  });

  group('handleReadBuildStatus', () {
    test('returns JSON with mode, engine, and atoms count', () async {
      // Create an atom so snapshot is non-empty
      await engine.eval('(def! "test-atom" 0)');

      final uri = Uri.parse('homunculus://project/status');
      final result = await mcp.handleReadBuildStatus(uri);

      expect(result.contents, hasLength(1));
      final content = result.contents.first;
      expect(content.uri, uri.toString());
      expect(content.mimeType, 'application/json');
      final text = (content as dynamic).text as String;
      final json = jsonDecode(text) as Map<String, dynamic>;
      expect(json['mode'], 'debug'); // tests run in debug mode
      expect(json['engine'], engine.name);
      expect(json['atoms'], 1);
    });

    test('returns zero atoms when none created', () async {
      final uri = Uri.parse('homunculus://project/status');
      final result = await mcp.handleReadBuildStatus(uri);

      final text = (result.contents.first as dynamic).text as String;
      final json = jsonDecode(text) as Map<String, dynamic>;
      expect(json['atoms'], 0);
    });
  });
}
