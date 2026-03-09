import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutterlisp/engine/donjure/engine.dart';
import 'package:flutterlisp/widgets/state_atoms.dart';
import 'package:flutterlisp/widgets/widget_bindings.dart';

void main() {
  late DonjureEngine engine;

  setUp(() async {
    engine = DonjureEngine();
    await engine.ensureInitialized();
    StateAtoms().installInto(engine);
    installWidgetBindings(engine);
  });

  group('DonjureEngine with widget bindings', () {
    test('basic text widget', () async {
      final result = await engine.eval('(text "hello")');
      expect(result, isA<Widget>());
    });

    test('text with keyword args applies size', () async {
      final result = await engine.eval('(text "hello" :size 24)');
      expect(result, isA<Text>());
      final text = result as Text;
      expect(text.style?.fontSize, equals(24.0));
    });

    test('column with children', () async {
      final result = await engine.eval(
        '(column (text "a") (text "b"))',
      );
      expect(result, isA<Widget>());
    });

    test('center with text', () async {
      final result = await engine.eval('(center (text "hi"))');
      expect(result, isA<Widget>());
    });

    test('def and atom/deref work', () async {
      await engine.eval('(def counter (atom 0))');
      final result = await engine.eval('(deref counter)');
      expect(result, equals(0));
    });

    test('str function works', () async {
      final result = await engine.eval('(str "hello" " " "world")');
      expect(result, equals('hello world'));
    });
  });
}
