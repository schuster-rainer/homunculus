import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart';

/// Registers the dart_edit MCP tool for reading/writing Dart source files.
void registerDartEditTool(McpServer server, String projectRoot) {
  server.registerTool(
    'dart_edit',
    description: 'Read or write a Dart source file in the project. '
        'If content is provided, writes the file. Otherwise reads it.',
    inputSchema: JsonSchema.object(
      properties: {
        'path': JsonSchema.string(
          description: 'Relative path from project root (e.g. "lib/widgets/widget_bindings.dart")',
        ),
        'content': JsonSchema.string(
          description: 'New file content. Omit to read the file instead.',
        ),
      },
      required: ['path'],
    ),
    annotations: const ToolAnnotations(
      title: 'Edit Dart Source',
      readOnlyHint: false,
    ),
    callback: (args, extra) async {
      final path = args['path'] as String;
      final content = args['content'] as String?;

      // Security: only allow files within the project
      final resolved = Uri.parse('$projectRoot/$path').normalizePath().path;
      if (!resolved.startsWith(projectRoot)) {
        return CallToolResult(
          content: [TextContent(text: 'Path escapes project root')],
          isError: true,
        );
      }

      final file = File(resolved);

      if (content != null) {
        // Write mode
        await file.parent.create(recursive: true);
        await file.writeAsString(content);
        return CallToolResult.fromContent([
          TextContent(text: 'Written ${content.length} chars to $path'),
        ]);
      } else {
        // Read mode
        if (!await file.exists()) {
          return CallToolResult(
            content: [TextContent(text: 'File not found: $path')],
            isError: true,
          );
        }
        final text = await file.readAsString();
        return CallToolResult.fromContent([
          TextContent(text: text),
        ]);
      }
    },
  );

  server.registerTool(
    'dart_analyze',
    description: 'Run dart analyze on the project and return errors.',
    inputSchema: JsonSchema.object(properties: {}),
    callback: (args, extra) async {
      final result = await Process.run(
        'dart',
        ['analyze', '--no-fatal-infos'],
        workingDirectory: projectRoot,
      );
      final output = '${result.stdout}\n${result.stderr}'.trim();
      return CallToolResult.fromContent([
        TextContent(text: output.isEmpty ? 'No issues found.' : output),
      ]);
    },
  );
}
