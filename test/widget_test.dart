import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutterlisp/main.dart';

void main() {
  testWidgets('HomunculusApp shows loading then canvas', (tester) async {
    await tester.pumpWidget(const HomunculusApp());

    // Initially shows loading indicator while engine initializes.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Pump enough frames for engine init (async) to complete.
    // Cannot use pumpAndSettle — the Matrix rain animation never settles.
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('(s-express yourself)'), findsOneWidget);
    expect(find.text('HOMUNCULUS'), findsOneWidget);
  });
}
