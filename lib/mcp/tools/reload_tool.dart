import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:vm_service/vm_service.dart';
import 'package:vm_service/vm_service_io.dart' show vmServiceConnectUri;

import '../../engine/lisp_engine.dart';
import '../../persistence/session_store.dart';

/// Connects to the Dart VM service and returns a client.
///
/// The VM service URI is discovered via `dart:developer`.
/// Returns `null` if not available (e.g. release mode, no observatory).
Future<VmService?> _connectToVmService() async {
  final info = await developer.Service.getInfo();
  final uri = info.serverUri;
  if (uri == null) return null;

  // Convert HTTP observatory URI to WebSocket URI
  final wsScheme = uri.scheme == 'https' ? 'wss' : 'ws';
  final wsUri = uri.replace(scheme: wsScheme, path: '${uri.path}ws');
  return vmServiceConnectUri(wsUri.toString());
}

/// Gets the main isolate ID from the VM service.
Future<String> _getMainIsolateId(VmService service) async {
  final vm = await service.getVM();
  return vm.isolates!.first.id!;
}

/// Registers hot_reload, hot_restart, and pubspec_add MCP tools.
///
/// These are Level 2 tools — disabled in release mode.
/// hot_reload and hot_restart use the VM service protocol
/// to programmatically trigger reloads.
void registerReloadTools(
  McpServer server,
  SessionStore store,
  LispEngine engine,
  String projectRoot,
) {
  server.registerTool(
    'hot_reload',
    description: 'Trigger Flutter hot reload via VM service protocol. '
        'Preserves VM state — Lisp env and atoms survive. '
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
        final service = await _connectToVmService();
        if (service == null) {
          return CallToolResult(
            content: [
              TextContent(
                text: 'VM service not available. '
                    'Make sure the app is running in debug mode with '
                    '--observatory-port or via flutter run.',
              ),
            ],
            isError: true,
          );
        }

        try {
          final isolateId = await _getMainIsolateId(service);

          // Step 1: Reload sources (the actual hot reload at VM level)
          final report = await service.reloadSources(isolateId);

          if (report.success != true) {
            return CallToolResult(
              content: [
                TextContent(
                  text: 'Hot reload failed. Run dart_analyze to check '
                      'for compile errors, fix them, and retry.',
                ),
              ],
              isError: true,
            );
          }

          // Step 2: Trigger Flutter's reassemble (rebuild widget tree)
          await service.callServiceExtension(
            'ext.flutter.reassemble',
            isolateId: isolateId,
          );

          return CallToolResult.fromContent([
            TextContent(
              text: 'Hot reload succeeded. New bindings are now available. '
                  'Retry your eval_expression call.',
            ),
          ]);
        } finally {
          await service.dispose();
        }
      } catch (e) {
        return CallToolResult(
          content: [
            TextContent(
              text: 'Hot reload error: $e\n\n'
                  'If this is a compile error, run dart_analyze to see details, '
                  'fix with dart_edit, and retry hot_reload.',
            ),
          ],
          isError: true,
        );
      }
    },
  );

  server.registerTool(
    'hot_restart',
    description: 'Trigger Flutter hot restart via VM service protocol. '
        'Resets all state — current.lisp will be replayed via boot sequence. '
        'Use after adding new packages with pubspec_add. '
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

      try {
        final service = await _connectToVmService();
        if (service == null) {
          return CallToolResult(
            content: [
              TextContent(text: 'VM service not available.'),
            ],
            isError: true,
          );
        }

        try {
          final isolateId = await _getMainIsolateId(service);

          // callServiceExtension for restart — Flutter registers this
          await service.callServiceExtension(
            'ext.flutter.exit',
            isolateId: isolateId,
          );

          return CallToolResult.fromContent([
            TextContent(
              text: 'Hot restart triggered. The app will restart and replay '
                  'current.lisp via the boot sequence. Wait a few seconds '
                  'before sending new commands.',
            ),
          ]);
        } finally {
          await service.dispose();
        }
      } catch (e) {
        return CallToolResult(
          content: [TextContent(text: 'Hot restart error: $e')],
          isError: true,
        );
      }
    },
  );

  server.registerTool(
    'pubspec_add',
    description: 'Add a dependency to pubspec.yaml and run flutter pub get. '
        'After adding, use hot_restart (not hot_reload) since new packages '
        'require a full restart. Level 2 — debug mode only.',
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
          TextContent(
            text: 'Added $package. Now call save_session then hot_restart '
                '(new packages require a full restart).\n\nOutput: $output',
          ),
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
