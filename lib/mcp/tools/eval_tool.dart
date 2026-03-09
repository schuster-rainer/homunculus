import 'package:flutter/foundation.dart';
import 'package:mcp_dart/mcp_dart.dart';

import '../../engine/lisp_engine.dart';
import '../../eval_bridge.dart';

/// Registers the eval_expression MCP tool.
///
/// Uses [EvalBridge] so results appear in the UI immediately.
/// On error, includes available bindings and the path to
/// widget_bindings.dart so the LLM can self-evolve.
void registerEvalTool(
    McpServer server, EvalBridge bridge, String projectRoot) {
  server.registerTool(
    'eval_expression',
    description: 'Evaluate a Lisp s-expression. '
        'Returns the result as text, or a widget description if it produces a Widget. '
        'The result is also displayed in the app UI.\n\n'
        'If an unknown function error occurs, the response includes the list of '
        'available bindings and the path to widget_bindings.dart. '
        'Use dart_edit to add the missing binding, then save_session + hot_reload, '
        'then retry.',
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
        return buildErrorResult(entry, bridge.engine, projectRoot);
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

/// Registers the eval_stream MCP tool.
///
/// Accepts a string containing multiple s-expressions, splits them
/// by balanced parentheses, and evaluates each one sequentially.
/// Returns all results in one response. Stops on first error.
void registerStreamEvalTool(
    McpServer server, EvalBridge bridge, String projectRoot) {
  server.registerTool(
    'eval_stream',
    description: 'Evaluate multiple Lisp s-expressions in one call. '
        'The source string is split by balanced parentheses and each '
        'complete expression is evaluated sequentially. Stops on first error. '
        'More efficient than multiple eval_expression calls.\n\n'
        'Example: (def! "x" 42) (center (text (str x)))',
    inputSchema: JsonSchema.object(
      properties: {
        'source': JsonSchema.string(
          description:
              'One or more s-expressions to evaluate, separated by whitespace',
        ),
      },
      required: ['source'],
    ),
    callback: (args, extra) async {
      final source = args['source'] as String;
      final exprs = splitExpressions(source);

      if (exprs.isEmpty) {
        return CallToolResult(
          content: [TextContent(text: 'No complete expressions found')],
          isError: true,
        );
      }

      final results = <String>[];
      EvalEntry? lastEntry;

      for (final expr in exprs) {
        final entry = await bridge.eval(expr, source: 'mcp');
        lastEntry = entry;

        if (entry.isError) {
          results.add('✗ $expr\n  ${entry.error}');
          // Return partial results + error context
          final buf = StringBuffer();
          buf.writeln('Evaluated ${results.length}/${exprs.length} expressions');
          buf.writeln(results.join('\n'));
          final errorResult =
              buildErrorResult(entry, bridge.engine, projectRoot);
          buf.writeln(
              '\n${(errorResult.content.first as TextContent).text}');
          return CallToolResult(
            content: [TextContent(text: buf.toString())],
            isError: true,
          );
        }

        final display = entry.isWidget
            ? '→ Widget: ${entry.result.runtimeType}'
            : '${entry.result}';
        results.add('✓ $expr\n  $display');
      }

      final buf = StringBuffer();
      buf.writeln('Evaluated ${results.length}/${exprs.length} expressions');
      buf.writeln(results.join('\n'));

      // If last result was a widget, highlight it
      if (lastEntry != null && lastEntry.isWidget) {
        buf.writeln(
            '\nCanvas updated: ${lastEntry.result.runtimeType}');
      }

      return CallToolResult.fromContent([
        TextContent(text: buf.toString()),
      ]);
    },
  );
}

/// Split a string containing multiple s-expressions by balanced parens.
/// Handles strings (double-quoted) and comments (;).
@visibleForTesting
List<String> splitExpressions(String source) {
  final exprs = <String>[];
  var depth = 0;
  var start = -1;
  var inString = false;
  var inComment = false;

  for (var i = 0; i < source.length; i++) {
    final c = source[i];

    if (inComment) {
      if (c == '\n') inComment = false;
      continue;
    }

    if (c == ';' && !inString) {
      inComment = true;
      continue;
    }

    if (c == '"' && (i == 0 || source[i - 1] != '\\')) {
      inString = !inString;
      continue;
    }

    if (inString) continue;

    if (c == '(') {
      if (depth == 0) start = i;
      depth++;
    } else if (c == ')') {
      depth--;
      if (depth == 0 && start >= 0) {
        exprs.add(source.substring(start, i + 1).trim());
        start = -1;
      }
    }
  }

  return exprs;
}

/// Build an enriched error result with context for self-evolution.
CallToolResult buildErrorResult(
    EvalEntry entry, LispEngine engine, String projectRoot) {
  final error = entry.error!;
  final buf = StringBuffer('Error: $error\n');

  // Detect "unknown function" style errors and enrich with context
  final isUnknownFn = error.contains('not defined') ||
      error.contains('unknown') ||
      error.contains('Undefined');

  if (isUnknownFn) {
    buf.writeln('\n── Self-Evolution Hint ──');
    buf.writeln(
        'The function is not defined. To add it, use the Level 2 workflow:');
    buf.writeln(
        '1. dart_edit: read $projectRoot/lib/widgets/widget_bindings.dart');
    buf.writeln(
        '2. dart_edit: write the file with the new binding added '
        '(follow the existing pattern with extractKeywords)');
    buf.writeln('3. dart_analyze: verify no compile errors');
    buf.writeln('4. save_session: persist current state');
    buf.writeln('5. hot_reload: reload the app');
    buf.writeln('6. Retry this eval_expression call');

    // Include available widget-related functions
    final env = engine.getEnvironment();
    final widgetFns = env.keys
        .where((k) =>
            !k.startsWith('#') &&
            !k.startsWith('_') &&
            !{'def!', 'deref', 'swap!', 'reset!', 'watch', 'toggle-theme'}
                .contains(k))
        .toList()
      ..sort();
    if (widgetFns.isNotEmpty) {
      buf.writeln('\nAvailable bindings: ${widgetFns.join(', ')}');
    }
  }

  return CallToolResult(
    content: [TextContent(text: buf.toString())],
    isError: true,
  );
}
