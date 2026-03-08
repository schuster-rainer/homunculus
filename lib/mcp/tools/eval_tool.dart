import 'package:mcp_dart/mcp_dart.dart';

import '../../eval_bridge.dart';

/// Registers the eval_expression MCP tool.
///
/// Uses [EvalBridge] so results appear in the UI immediately.
void registerEvalTool(McpServer server, EvalBridge bridge) {
  server.registerTool(
    'eval_expression',
    description: 'Evaluate a Lisp s-expression. '
        'Returns the result as text, or a widget description if it produces a Widget. '
        'The result is also displayed in the app UI.',
    inputSchema: JsonSchema.object(
      properties: {
        'source': JsonSchema.string(
          description: 'The s-expression to evaluate',
        ),
      },
      required: ['source'],
    ),
    callback: (args, extra) async {
      final source = args['source'] as String;
      final entry = await bridge.eval(source, source: 'mcp');
      if (entry.isError) {
        return CallToolResult(
          content: [TextContent(text: 'Error: ${entry.error}')],
          isError: true,
        );
      }
      if (entry.isWidget) {
        return CallToolResult.fromContent([
          TextContent(text: '→ Widget: ${entry.result.runtimeType}'),
        ]);
      }
      return CallToolResult.fromContent([
        TextContent(text: '${entry.result}'),
      ]);
    },
  );
}
