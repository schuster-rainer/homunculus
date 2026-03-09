import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/ui/matrix_rain.dart';
import 'package:flutterlisp/ui/theme.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: HomunculusTheme.dark(),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('MatrixRain builds and renders', (tester) async {
    await tester.pumpWidget(_wrap(const MatrixRain()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(MatrixRain), findsOneWidget);
    // Should contain a CustomPaint for the rain painter
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('MatrixRain accepts opacity parameter', (tester) async {
    await tester.pumpWidget(_wrap(const MatrixRain(opacity: 0.5)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(MatrixRain), findsOneWidget);
  });

  testWidgets('mouse hover dispatches pointer events', (tester) async {
    await tester.pumpWidget(_wrap(const MatrixRain()));
    await tester.pump(const Duration(milliseconds: 100));

    // Find the MatrixRain widget and get its center
    final matrixRain = find.byType(MatrixRain);
    expect(matrixRain, findsOneWidget);
    final center = tester.getCenter(matrixRain);

    // Create a TestPointer for mouse events
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: center);
    addTearDown(gesture.removePointer);

    // Move the pointer to trigger onHover
    await gesture.moveTo(center + const Offset(10, 10));
    await tester.pump();

    // Move again to verify continued hover works
    await gesture.moveTo(center + const Offset(50, 50));
    await tester.pump();

    // Widget should still be rendering fine
    expect(find.byType(MatrixRain), findsOneWidget);
  });

  testWidgets('mouse exit resets pointer', (tester) async {
    await tester.pumpWidget(_wrap(const MatrixRain()));
    await tester.pump(const Duration(milliseconds: 100));

    final matrixRain = find.byType(MatrixRain);
    final center = tester.getCenter(matrixRain);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: center);
    addTearDown(gesture.removePointer);

    // Hover into the widget
    await gesture.moveTo(center);
    await tester.pump();

    // Move pointer far outside to trigger onExit
    await gesture.moveTo(const Offset(-100, -100));
    await tester.pump();

    // Widget should still render correctly after exit
    expect(find.byType(MatrixRain), findsOneWidget);
  });
}
