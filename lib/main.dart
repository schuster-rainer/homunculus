import 'package:flutter/material.dart';

import 'engine/nukata/nukata_engine.dart';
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
  final _engine = NukataEngine();
  final _atoms = StateAtoms();
  bool _ready = false;
  ThemeMode _themeMode = ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    _initEngine();
  }

  Future<void> _initEngine() async {
    await _engine.ensureInitialized();
    _atoms.installInto(_engine);
    installWidgetBindings(_engine);

    // Expose theme toggle to the Lisp layer
    _engine.defineFunction('toggle-theme', (args) {
      setState(() {
        _themeMode =
            _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
      });
      return _themeMode == ThemeMode.dark ? 'dark' : 'light';
    });

    setState(() => _ready = true);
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
          ? CanvasScreen(engine: _engine)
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
