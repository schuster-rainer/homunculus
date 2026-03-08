import 'package:mcp_dart/mcp_dart.dart';

import '../../engine/lisp_engine.dart';
import '../../persistence/session_store.dart';

/// Registers session management MCP tools.
void registerSessionTools(
  McpServer server,
  SessionStore store,
  LispEngine engine,
) {
  server.registerTool(
    'save_session',
    description: 'Save current Lisp state to current.lisp. '
        'Call this before hot_reload or hot_restart.',
    inputSchema: JsonSchema.object(properties: {}),
    callback: (args, extra) async {
      await store.autoSave();
      return CallToolResult.fromContent([
        TextContent(text: 'Session saved to current.lisp'),
      ]);
    },
  );

  server.registerTool(
    'load_session',
    description: 'Replay a saved .lisp session file.',
    inputSchema: JsonSchema.object(
      properties: {
        'name': JsonSchema.string(
          description: 'Session name (e.g. "counter-app")',
        ),
      },
      required: ['name'],
    ),
    callback: (args, extra) async {
      final name = args['name'] as String;
      try {
        final results = await store.replay(name, engine);
        final summary = results
            .map((r) => r.error != null ? '✗ ${r.error}' : '✓ ${r.source}')
            .join('\n');
        return CallToolResult.fromContent([
          TextContent(text: 'Replayed $name:\n$summary'),
        ]);
      } catch (e) {
        return CallToolResult(
          content: [TextContent(text: 'Error loading session: $e')],
          isError: true,
        );
      }
    },
  );

  server.registerTool(
    'list_sessions',
    description: 'List all saved session files.',
    inputSchema: JsonSchema.object(properties: {}),
    callback: (args, extra) async {
      final sessions = await store.listSaved();
      if (sessions.isEmpty) {
        return CallToolResult.fromContent([
          TextContent(text: 'No saved sessions.'),
        ]);
      }
      return CallToolResult.fromContent([
        TextContent(text: sessions.join('\n')),
      ]);
    },
  );

  server.registerTool(
    'export_definitions',
    description: 'Export only definitions and UI expressions (skip transient).',
    inputSchema: JsonSchema.object(properties: {}),
    callback: (args, extra) async {
      final defs = store.exportDefinitions();
      if (defs.isEmpty) {
        return CallToolResult.fromContent([
          TextContent(text: 'No definitions recorded yet.'),
        ]);
      }
      return CallToolResult.fromContent([
        TextContent(text: defs),
      ]);
    },
  );

  server.registerTool(
    'save_to_prelude',
    description: 'Append a definition to prelude_user.lisp '
        '(persists across all sessions).',
    inputSchema: JsonSchema.object(
      properties: {
        'source': JsonSchema.string(
          description: 'Lisp source to append to the prelude',
        ),
      },
      required: ['source'],
    ),
    callback: (args, extra) async {
      final source = args['source'] as String;
      await store.saveToPrelude(source);
      return CallToolResult.fromContent([
        TextContent(text: 'Appended to prelude_user.lisp'),
      ]);
    },
  );
}
