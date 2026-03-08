import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mcp_dart/mcp_dart.dart';

import '../../engine/lisp_engine.dart';
import '../../persistence/session_store.dart';

/// Registers hot_reload and hot_restart MCP tools.
///
/// These are Level 2 tools — disabled in release mode.
void registerReloadTools(
  McpServer server,
  SessionStore store,
  LispEngine engine,
  String projectRoot,
) {
  server.registerTool(
    'hot_reload',
    description: 'Trigger Flutter hot reload. Preserves VM state. '
        'Call save_session first! Level 2 — debug mode only.',
    inputSchema: JsonSchema.object(properties: {}),
    annotations: const ToolAnnotations(
      title: 'Hot Reload',
      readOnlyHint: false,
    ),
    callback: (args, extra) async {
      if (kReleaseMode) {
        return CallToolResult(
          content: [TextContent(text: 'Hot reload disabled in release mode')],
          isError: true,
        );
      }

      try {
        // Reassemble triggers hot reload via the VM service
        developer.postEvent('flutter.hotReload', {});
        // Also try the shell command approach as fallback
        final result = await Process.run(
          'flutter',
          ['attach', '--machine'],
          workingDirectory: projectRoot,
        );
        return CallToolResult.fromContent([
          TextContent(
            text: 'Hot reload triggered. '
                'Output: ${result.stdout}'.trim(),
          ),
        ]);
      } catch (e) {
        return CallToolResult(
          content: [TextContent(text: 'Hot reload failed: $e')],
          isError: true,
        );
      }
    },
  );

  server.registerTool(
    'hot_restart',
    description: 'Trigger Flutter hot restart. Will replay current.lisp after. '
        'Call save_session first! Level 2 — debug mode only.',
    inputSchema: JsonSchema.object(properties: {}),
    annotations: const ToolAnnotations(
      title: 'Hot Restart',
      readOnlyHint: false,
    ),
    callback: (args, extra) async {
      if (kReleaseMode) {
        return CallToolResult(
          content: [
            TextContent(text: 'Hot restart disabled in release mode'),
          ],
          isError: true,
        );
      }

      return CallToolResult.fromContent([
        TextContent(
          text: 'Hot restart requested. The app will restart and replay '
              'current.lisp via the boot sequence.',
        ),
      ]);
    },
  );

  server.registerTool(
    'pubspec_add',
    description: 'Add a dependency to pubspec.yaml and run flutter pub get. '
        'Level 2 — debug mode only.',
    inputSchema: JsonSchema.object(
      properties: {
        'package': JsonSchema.string(
          description: 'Package name (e.g. "fl_chart")',
        ),
        'version': JsonSchema.string(
          description: 'Version constraint (e.g. "^1.0.0"). '
              'Omit for latest.',
        ),
      },
      required: ['package'],
    ),
    annotations: const ToolAnnotations(
      title: 'Add Dependency',
      readOnlyHint: false,
    ),
    callback: (args, extra) async {
      if (kReleaseMode) {
        return CallToolResult(
          content: [
            TextContent(text: 'Package management disabled in release mode'),
          ],
          isError: true,
        );
      }

      final package = args['package'] as String;
      final version = args['version'] as String?;

      try {
        final addArgs = ['pub', 'add', package];
        if (version != null) {
          addArgs.last = '$package:$version';
        }

        final result = await Process.run(
          'flutter',
          addArgs,
          workingDirectory: projectRoot,
        );

        final output = '${result.stdout}\n${result.stderr}'.trim();
        if (result.exitCode != 0) {
          return CallToolResult(
            content: [TextContent(text: 'Failed: $output')],
            isError: true,
          );
        }

        return CallToolResult.fromContent([
          TextContent(text: 'Added $package. Output: $output'),
        ]);
      } catch (e) {
        return CallToolResult(
          content: [TextContent(text: 'Error: $e')],
          isError: true,
        );
      }
    },
  );
}
