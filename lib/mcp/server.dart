import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mcp_dart/mcp_dart.dart';

import '../engine/lisp_engine.dart';
import '../eval_bridge.dart';
import '../persistence/session_store.dart';
import '../widgets/state_atoms.dart';
import 'tools/dart_edit_tool.dart';
import 'tools/eval_tool.dart';
import 'tools/reload_tool.dart';
import 'tools/session_tools.dart';
import 'tools/state_tool.dart';

/// MCP server for Homunculus.
///
/// Uses `StreamableMcpServer` which creates a fresh `McpServer` per session,
/// avoiding the "Protocol already connected" error and supporting multiple
/// concurrent Claude Code clients.
class HomunculusMcpServer {
  final LispEngine engine;
  final EvalBridge bridge;
  final StateAtoms atoms;
  final SessionStore store;
  final String projectRoot;
  final int port;

  StreamableMcpServer? _server;

  HomunculusMcpServer({
    required this.engine,
    required this.bridge,
    required this.atoms,
    required this.store,
    required this.projectRoot,
    this.port = 3001,
  });

  /// Start the MCP HTTP server.
  Future<void> start() async {
    _server = StreamableMcpServer(
      serverFactory: createServerForSession,
      host: 'localhost',
      port: port,
      path: '/mcp',
      eventStore: InMemoryEventStore(),
    );

    await _server!.start();
    debugPrint(
        '[MCP] Homunculus MCP server listening on http://localhost:$port/mcp');
  }

  /// Creates a fresh McpServer for each session.
  @visibleForTesting
  McpServer createServerForSession(String sessionId) {
    debugPrint('[MCP] Session created: $sessionId');

    final server = McpServer(
      const Implementation(name: 'homunculus', version: '1.0.0'),
    );

    _registerTools(server);
    _registerResources(server);

    return server;
  }

  void _registerTools(McpServer server) {
    // Level 1: Lisp runtime
    registerEvalTool(server, bridge, projectRoot);
    registerStreamEvalTool(server, bridge, projectRoot);
    registerStateTools(server, atoms);

    // Session management
    registerSessionTools(server, store, engine, projectRoot: projectRoot);

    // Level 2: Dart self-modification (debug only)
    if (!kReleaseMode) {
      registerDartEditTool(server, projectRoot);
      registerReloadTools(server, store, engine, projectRoot);
    }

    // Environment inspector
    server.registerTool(
      'get_environment',
      description: 'Get the current Lisp environment '
          '(all defined symbols and their values).',
      inputSchema: JsonSchema.object(properties: {}),
      annotations: const ToolAnnotations(readOnlyHint: true),
      callback: (args, extra) => handleGetEnvironment(args),
    );
  }

  void _registerResources(McpServer server) {
    server.registerResource(
      'environment',
      'homunculus://state/environment',
      (mimeType: 'text/plain', description: 'Current Lisp environment'),
      (uri, extra) => handleReadEnvironment(uri),
    );

    server.registerResource(
      'widget-bindings',
      'homunculus://source/widget_bindings',
      (
        mimeType: 'text/x-dart',
        description: 'Current widget_bindings.dart source code'
      ),
      (uri, extra) => handleReadWidgetBindings(uri),
    );

    server.registerResource(
      'build-status',
      'homunculus://project/status',
      (mimeType: 'application/json', description: 'Current build status'),
      (uri, extra) => handleReadBuildStatus(uri),
    );
  }

  /// Handles the get_environment tool callback.
  @visibleForTesting
  Future<CallToolResult> handleGetEnvironment(
      Map<String, dynamic> args) async {
    final env = engine.getEnvironment();
    final entries = env.entries
        .where((e) => !e.key.startsWith('#'))
        .map((e) => '${e.key}: ${e.value}')
        .toList()
      ..sort();
    return CallToolResult.fromContent([
      TextContent(text: entries.join('\n')),
    ]);
  }

  /// Handles the environment resource callback.
  @visibleForTesting
  Future<ReadResourceResult> handleReadEnvironment(Uri uri) async {
    final env = engine.getEnvironment();
    return ReadResourceResult(
      contents: [
        ResourceContents.fromJson({
          'uri': uri.toString(),
          'text': env.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
          'mimeType': 'text/plain',
        }),
      ],
    );
  }

  /// Handles the widget-bindings resource callback.
  @visibleForTesting
  Future<ReadResourceResult> handleReadWidgetBindings(Uri uri) async {
    final file = File('$projectRoot/lib/widgets/widget_bindings.dart');
    final content =
        await file.exists() ? await file.readAsString() : '// not found';
    return ReadResourceResult(
      contents: [
        ResourceContents.fromJson({
          'uri': uri.toString(),
          'text': content,
          'mimeType': 'text/x-dart',
        }),
      ],
    );
  }

  /// Handles the build-status resource callback.
  @visibleForTesting
  Future<ReadResourceResult> handleReadBuildStatus(Uri uri) async {
    return ReadResourceResult(
      contents: [
        ResourceContents.fromJson({
          'uri': uri.toString(),
          'text': jsonEncode({
            'mode': kReleaseMode ? 'release' : 'debug',
            'engine': engine.name,
            'atoms': atoms.snapshot().length,
          }),
          'mimeType': 'application/json',
        }),
      ],
    );
  }

  /// Stop the MCP server.
  Future<void> stop() async {
    await _server?.stop();
    _server = null;
    debugPrint('[MCP] Server stopped');
  }
}
