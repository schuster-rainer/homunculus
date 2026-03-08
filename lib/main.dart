import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'engine/donjure/engine.dart';
import 'engine/lisp_engine.dart';
import 'engine/nukata/nukata_engine.dart';
import 'eval_bridge.dart';
import 'mcp/server.dart';
import 'persistence/session_store.dart';
import 'widgets/state_atoms.dart';
import 'widgets/widget_bindings.dart';
import 'ui/canvas_screen.dart';
import 'ui/theme.dart';

void main() {
  runApp(const HomunculusApp());
}

class HomunculusApp extends StatefulWidget {
  const HomunculusApp({super.key});

  @override
  State<HomunculusApp> createState() => _HomunculusAppState();
}

class _HomunculusAppState extends State<HomunculusApp> {
  LispEngine _engine = DonjureEngine();
  final _atoms = StateAtoms();
  final _sessionStore = SessionStore();
  late EvalBridge _bridge;
  HomunculusMcpServer? _mcpServer;
  bool _ready = false;
  bool _useDonjure = true;
  ThemeMode _themeMode = ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    _initEngine();
  }

  Future<void> _initEngine() async {
    if (_engine is NukataEngine) {
      await (_engine as NukataEngine).ensureInitialized();
    } else {
      await (_engine as DonjureEngine).ensureInitialized();
    }
    _atoms.installInto(_engine);
    installWidgetBindings(_engine);
    _bridge = EvalBridge(_engine);

    // Expose theme toggle to the Lisp layer
    _engine.defineFunction('toggle-theme', (args) {
      setState(() {
        _themeMode =
            _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
      });
      return _themeMode == ThemeMode.dark ? 'dark' : 'light';
    });

    setState(() => _ready = true);

    // Initialize session store and MCP server (non-blocking).
    runZonedGuarded(_initServices, (e, _) {
      debugPrint('[Homunculus] Services init error: $e');
    });
  }

  /// Switches between nukata and donjure engines. Resets all state.
  Future<void> _switchEngine() async {
    _mcpServer?.stop();
    _mcpServer = null;
    setState(() => _ready = false);

    _useDonjure = !_useDonjure;
    _engine = _useDonjure ? DonjureEngine() : NukataEngine();
    await _initEngine();
  }

  Future<void> _initServices() async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      await _sessionStore.init('${docsDir.path}/homunculus');
      _bridge.attachStore(_sessionStore);
      await _bridge.replayBoot();
      await _sessionStore.autoSave();
    } catch (e) {
      debugPrint('[Homunculus] path_provider unavailable: $e');
      return;
    }

    if (!kReleaseMode) {
      try {
        _mcpServer = HomunculusMcpServer(
          engine: _engine,
          bridge: _bridge,
          atoms: _atoms,
          store: _sessionStore,
          projectRoot: const String.fromEnvironment(
            'PROJECT_ROOT',
            defaultValue: '.',
          ),
        );
        await _mcpServer!.start();
      } catch (e) {
        debugPrint('[Homunculus] MCP server failed to start: $e');
      }
    }
  }

  @override
  void dispose() {
    _mcpServer?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Homunculus',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: HomunculusTheme.light(),
      darkTheme: HomunculusTheme.dark(),
      home: _ready
          ? CanvasScreen(
              bridge: _bridge,
              engineName: _engine.name,
              onSwitchEngine: _switchEngine,
            )
          : Scaffold(
              body: Center(
                child: CircularProgressIndicator(
                  color: HomunculusTheme.neonCyan,
                  strokeWidth: 1.5,
                ),
              ),
            ),
    );
  }
}
