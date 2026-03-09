import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/engine.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';
import 'package:flutterlisp/widgets/state_atoms.dart';
import 'package:flutterlisp/widgets/widget_bindings.dart';

void main() {
  late NukataEngine engine;
  late StateAtoms atoms;

  setUp(() async {
    engine = NukataEngine();
    await engine.ensureInitialized();
    atoms = StateAtoms();
    atoms.installInto(engine);
  });

  group('StateAtoms', () {
    test('def! creates an atom and returns value', () async {
      final result = await engine.eval('(def! "counter" 0)');
      expect(result, equals(0));
      expect(atoms.snapshot()['counter'], equals(0));
    });

    test('def! with no initial value defaults to nil', () async {
      await engine.eval('(def! "x")');
      expect(atoms.snapshot()['x'], isNull);
    });

    test('deref reads atom value', () async {
      await engine.eval('(def! "counter" 42)');
      final result = await engine.eval('(deref "counter")');
      expect(result, equals(42));
    });

    test('deref throws on unknown atom', () async {
      expect(
        () => engine.eval('(deref "nonexistent")'),
        throwsA(isA<Exception>()),
      );
    });

    test('reset! sets atom to new value', () async {
      await engine.eval('(def! "counter" 0)');
      final result = await engine.eval('(reset! "counter" 99)');
      expect(result, equals(99));
      expect(atoms.snapshot()['counter'], equals(99));
    });

    test('swap! applies function to current value', () async {
      await engine.eval('(def! "counter" 10)');
      await engine.eval('(swap! "counter" (lambda (x) (+ x 1)))');
      expect(atoms.snapshot()['counter'], equals(11));
    });

    test('multiple swaps accumulate', () async {
      await engine.eval('(def! "counter" 0)');
      await engine.eval('(swap! "counter" (lambda (x) (+ x 1)))');
      await engine.eval('(swap! "counter" (lambda (x) (+ x 1)))');
      await engine.eval('(swap! "counter" (lambda (x) (+ x 1)))');
      expect(atoms.snapshot()['counter'], equals(3));
    });

    test('snapshot returns all atoms', () async {
      await engine.eval('(def! "a" 1)');
      await engine.eval('(def! "b" 2)');
      final snap = atoms.snapshot();
      expect(snap['a'], equals(1));
      expect(snap['b'], equals(2));
    });

    test('clear removes all atoms', () async {
      await engine.eval('(def! "a" 1)');
      atoms.clear();
      expect(atoms.snapshot(), isEmpty);
    });

    test('swap! on unknown atom throws', () async {
      expect(
        () => engine.eval('(swap! "nonexistent" (lambda (x) x))'),
        throwsA(isA<Exception>()),
      );
    });

    test('reset! on unknown atom throws', () async {
      expect(
        () => engine.eval('(reset! "nonexistent" 42)'),
        throwsA(isA<Exception>()),
      );
    });

    test('getAtom returns ValueNotifier for existing atom', () async {
      await engine.eval('(def! "counter" 0)');
      final notifier = atoms.getAtom('counter');
      expect(notifier, isNotNull);
      expect(notifier!.value, 0);
    });

    test('getAtom returns null for unknown atom', () {
      expect(atoms.getAtom('nonexistent'), isNull);
    });

    testWidgets('watch builds widget from atom value', (tester) async {
      await engine.eval('(def! "counter" 42)');
      installWidgetBindings(engine);
      final widget = await engine.eval(
          '(watch "counter" (lambda (v) (text (number->string v))))');
      await tester.pumpWidget(MaterialApp(home: widget as Widget));
      expect(find.text('42'), findsOneWidget);
    });

    test('watch on unknown atom throws', () async {
      expect(
        () => engine.eval('(watch "nonexistent" (lambda (v) v))'),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('StateAtoms Donjure integration', () {
    late DonjureEngine djEngine;
    late StateAtoms djAtoms;

    setUp(() async {
      djEngine = DonjureEngine();
      await djEngine.ensureInitialized();
      djAtoms = StateAtoms();
      djAtoms.installInto(djEngine);
      installWidgetBindings(djEngine);
    });

    test('native atom/deref/swap!/reset! still work', () async {
      await djEngine.eval('(def a (atom 0))');
      final v1 = await djEngine.eval('(deref a)');
      expect(v1, 0);

      await djEngine.eval('(swap! a inc)');
      final v2 = await djEngine.eval('(deref a)');
      expect(v2, 1);

      await djEngine.eval('(reset! a 99)');
      final v3 = await djEngine.eval('(deref a)');
      expect(v3, 99);
    });

    testWidgets('watch bridges DjAtom to Flutter widget', (tester) async {
      await djEngine.eval('(def counter (atom 42))');
      final widget = await djEngine.eval(
          '(watch counter (fn [v] (text (str v))))');
      await tester.pumpWidget(MaterialApp(home: widget as Widget));
      expect(find.text('42'), findsOneWidget);
    });

    testWidgets('watch updates when atom is swapped', (tester) async {
      await djEngine.eval('(def counter (atom 0))');
      final widget = await djEngine.eval(
          '(watch counter (fn [v] (text (str v))))');
      await tester.pumpWidget(MaterialApp(home: widget as Widget));
      expect(find.text('0'), findsOneWidget);

      await djEngine.eval('(swap! counter inc)');
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('watch updates when atom is reset', (tester) async {
      await djEngine.eval('(def counter (atom 0))');
      final widget = await djEngine.eval(
          '(watch counter (fn [v] (text (str v))))');
      await tester.pumpWidget(MaterialApp(home: widget as Widget));

      await djEngine.eval('(reset! counter 99)');
      await tester.pump();
      expect(find.text('99'), findsOneWidget);
    });
  });
}
