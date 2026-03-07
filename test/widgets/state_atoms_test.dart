import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';
import 'package:flutterlisp/widgets/state_atoms.dart';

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
  });
}
