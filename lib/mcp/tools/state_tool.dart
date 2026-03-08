import 'dart:convert';

import 'package:mcp_dart/mcp_dart.dart';

import '../../widgets/state_atoms.dart';

/// Registers get_state and set_state MCP tools.
void registerStateTools(McpServer server, StateAtoms atoms) {
  server.registerTool(
    'get_state',
    description: 'Read atom values. Returns all atoms if no name given, '
        'or a specific atom value by name.',
    inputSchema: JsonSchema.object(
      properties: {
        'name': JsonSchema.string(
          description: 'Optional atom name. Omit to get all atoms.',
        ),
      },
    ),
    callback: (args, extra) async {
      final name = args['name'] as String?;
      if (name != null) {
        final atom = atoms.getAtom(name);
        if (atom == null) {
          return CallToolResult(
            content: [TextContent(text: 'No atom named "$name"')],
            isError: true,
          );
        }
        return CallToolResult.fromContent([
          TextContent(text: jsonEncode({name: atom.value})),
        ]);
      }
      final snap = atoms.snapshot();
      return CallToolResult.fromContent([
        TextContent(text: jsonEncode(snap)),
      ]);
    },
  );

  server.registerTool(
    'set_state',
    description: 'Set an atom value directly.',
    inputSchema: JsonSchema.object(
      properties: {
        'name': JsonSchema.string(description: 'Atom name'),
        'value': JsonSchema.string(
          description: 'New value (JSON-encoded for complex types)',
        ),
      },
      required: ['name', 'value'],
    ),
    callback: (args, extra) async {
      final name = args['name'] as String;
      final valueStr = args['value'] as String;
      final atom = atoms.getAtom(name);
      if (atom == null) {
        return CallToolResult(
          content: [TextContent(text: 'No atom named "$name"')],
          isError: true,
        );
      }
      // Try JSON parse for structured values, fall back to string
      dynamic value;
      try {
        value = jsonDecode(valueStr);
      } catch (_) {
        value = valueStr;
      }
      atom.value = value;
      return CallToolResult.fromContent([
        TextContent(text: 'Set $name = $value'),
      ]);
    },
  );
}
