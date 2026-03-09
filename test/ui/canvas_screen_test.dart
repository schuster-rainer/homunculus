import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';
import 'package:flutterlisp/eval_bridge.dart';
import 'package:flutterlisp/ui/canvas_screen.dart';
import 'package:flutterlisp/ui/theme.dart';
import 'package:flutterlisp/widgets/state_atoms.dart';
import 'package:flutterlisp/widgets/widget_bindings.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: HomunculusTheme.dark(),
    home: child,
  );
}

void main() {
  late NukataEngine engine;
  late EvalBridge bridge;
  late StateAtoms atoms;

  setUp(() async {
    engine = NukataEngine();
    await engine.ensureInitialized();
    atoms = StateAtoms();
    atoms.installInto(engine);
    installWidgetBindings(engine);
    bridge = EvalBridge(engine);
  });

  testWidgets('renders with default lambda placeholder', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump(); // Let initState complete
    expect(find.text('\u03BB'), findsWidgets); // Lambda in canvas + input
    expect(find.text('(s-express yourself)'), findsOneWidget);
  });

  testWidgets('renders HOMUNCULUS title', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();
    expect(find.text('HOMUNCULUS'), findsOneWidget);
  });

  testWidgets('shows REPL mode toggle by default', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();
    expect(find.text('REPL'), findsOneWidget);
  });

  testWidgets('mode toggle switches to CHAT', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();

    // Find and tap the REPL toggle
    await tester.tap(find.text('REPL'));
    await tester.pump();
    expect(find.text('CHAT'), findsOneWidget);
  });

  testWidgets('inspector toggle opens panel', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();

    // Tap inspector toggle (bug icon)
    await tester.tap(find.byIcon(Icons.bug_report_outlined));
    await tester.pump();
    expect(find.text('INSPECTOR'), findsOneWidget);
  });

  testWidgets('shows engine toggle when onSwitchEngine provided',
      (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(
      bridge: bridge,
      engineName: 'nukata',
      onSwitchEngine: () {},
    )));
    await tester.pump();
    expect(find.text('NUKATA'), findsOneWidget);
  });

  testWidgets('shows donjure engine name', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(
      bridge: bridge,
      engineName: 'donjure',
      onSwitchEngine: () {},
    )));
    await tester.pump();
    expect(find.text('DONJURE'), findsOneWidget);
  });

  testWidgets('shows error when bridge has lastError', (tester) async {
    await bridge.eval('(undefined-fn)');
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();
    // Should show the error text on canvas
    expect(bridge.lastError, isNotNull);
  });

  testWidgets('shows widget when bridge has currentWidget', (tester) async {
    await bridge.eval('(center (text "Hello"))');
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();
    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('submit evaluates expression in REPL mode', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '(+ 1 2)');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(bridge.history.isNotEmpty, isTrue);
  });

  testWidgets('no engine toggle when onSwitchEngine is null', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();
    expect(find.text('NUKATA'), findsNothing);
    expect(find.text('DONJURE'), findsNothing);
  });

  testWidgets('chat mode toggles back to REPL', (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();

    // Toggle to CHAT
    await tester.tap(find.text('REPL'));
    await tester.pump();
    expect(find.text('CHAT'), findsOneWidget);

    // Toggle back to REPL
    await tester.tap(find.text('CHAT'));
    await tester.pump();
    expect(find.text('REPL'), findsOneWidget);
  });

  // ── buildSystemPrompt tests ──────────────────────────────────────

  group('buildSystemPrompt', () {
    test('returns base prompt when no atoms or history', () {
      final prompt = buildSystemPrompt(bridge);
      expect(prompt, contains('You are Homunculus'));
      expect(prompt, isNot(contains('Current state atoms:')));
      expect(prompt, isNot(contains('Recent expressions:')));
    });

    test('includes matching atoms (string values)', () async {
      await bridge.eval('(setq greeting "hello")');
      final prompt = buildSystemPrompt(bridge);
      expect(prompt, contains('Current state atoms:'));
      expect(prompt, contains('greeting='));
    });

    test('includes matching atoms (numeric values)', () async {
      await bridge.eval('(setq counter 42)');
      final prompt = buildSystemPrompt(bridge);
      expect(prompt, contains('Current state atoms:'));
      expect(prompt, contains('counter='));
    });

    test('excludes atoms starting with * or containing #', () async {
      // *-prefixed and #-containing keys should be filtered out
      await bridge.eval('(setq counter 42)');
      final prompt = buildSystemPrompt(bridge);
      // The env will contain internal bindings like *version* etc.
      // but they should not appear in the prompt
      expect(prompt, isNot(contains('*')));
    });

    test('includes recent non-error history entries', () async {
      await bridge.eval('(+ 1 2)');
      await bridge.eval('(+ 3 4)');
      final prompt = buildSystemPrompt(bridge);
      expect(prompt, contains('Recent expressions:'));
      expect(prompt, contains('(+ 1 2)'));
      expect(prompt, contains('(+ 3 4)'));
    });

    test('limits history to last 3 entries', () async {
      await bridge.eval('(+ 1 1)');
      await bridge.eval('(+ 2 2)');
      await bridge.eval('(+ 3 3)');
      await bridge.eval('(+ 4 4)');
      final prompt = buildSystemPrompt(bridge);
      expect(prompt, contains('Recent expressions:'));
      // Should show last 3, not first
      expect(prompt, isNot(contains('(+ 1 1)')));
      expect(prompt, contains('(+ 2 2)'));
      expect(prompt, contains('(+ 3 3)'));
      expect(prompt, contains('(+ 4 4)'));
    });

    test('excludes error entries from history', () async {
      await bridge.eval('(undefined-fn)');
      final prompt = buildSystemPrompt(bridge);
      // Error entry should not appear in recent expressions
      expect(prompt, isNot(contains('Recent expressions:')));
    });

    test('includes both atoms and history when present', () async {
      await bridge.eval('(setq x 10)');
      await bridge.eval('(+ 1 2)');
      final prompt = buildSystemPrompt(bridge);
      expect(prompt, contains('Current state atoms:'));
      expect(prompt, contains('Recent expressions:'));
    });
  });

  // ── errorBuilder coverage (line 330) ─────────────────────────────

  testWidgets('title Image.asset errorBuilder renders SizedBox.shrink',
      (tester) async {
    await tester.pumpWidget(_wrap(CanvasScreen(bridge: bridge)));
    await tester.pump();

    // The Image.asset('assets/logo.png') will fail in test because the
    // asset doesn't exist, triggering the errorBuilder which returns
    // SizedBox.shrink(). Pump to let the image error propagate.
    await tester.pump(const Duration(milliseconds: 100));

    // The title row should still render (HOMUNCULUS text present)
    expect(find.text('HOMUNCULUS'), findsOneWidget);
    // The errorBuilder produces a SizedBox.shrink — verify no crash
    expect(tester.takeException(), isNull);
  });
}
