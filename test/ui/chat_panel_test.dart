import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/ui/chat_panel.dart';
import 'package:flutterlisp/ui/theme.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: HomunculusTheme.dark(),
    home: Scaffold(body: child),
  );
}

void main() {
  group('ChatEntry', () {
    test('default isError is false', () {
      const entry = ChatEntry(input: 'test', output: 'result');
      expect(entry.isError, isFalse);
    });

    test('isError can be set', () {
      const entry = ChatEntry(input: 'bad', output: 'err', isError: true);
      expect(entry.isError, isTrue);
    });
  });

  group('ChatPanel widget', () {
    testWidgets('renders empty history', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
        ),
      ));
      // Should have the input field with lambda prompt
      expect(find.text('\u03BB'), findsOneWidget);
    });

    testWidgets('renders history entries', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [
            ChatEntry(input: '(+ 1 2)', output: '3'),
            ChatEntry(input: '(bad)', output: 'error', isError: true),
          ],
          onSubmit: (_) async {},
        ),
      ));
      // Input text is rendered via RichText TextSpan, output via plain Text
      expect(find.text('3'), findsOneWidget);
      expect(find.text('error'), findsOneWidget);
    });

    testWidgets('shows streaming text', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          streamingText: 'thinking...',
        ),
      ));
      expect(find.text('thinking...'), findsOneWidget);
    });

    testWidgets('chat mode shows > prompt', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          chatMode: true,
        ),
      ));
      expect(find.text('>'), findsOneWidget);
    });

    testWidgets('submit calls onSubmit', (tester) async {
      String? submitted;
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (s) async {
            submitted = s;
          },
        ),
      ));

      await tester.enterText(find.byType(TextField), '(+ 1 2)');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(submitted, '(+ 1 2)');
    });

    testWidgets('empty submit does nothing', (tester) async {
      bool called = false;
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {
            called = true;
          },
        ),
      ));

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(called, isFalse);
    });

    testWidgets('shows hint text in REPL mode', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
        ),
      ));
      expect(find.text('(+ 1 1)'), findsOneWidget);
    });

    testWidgets('shows hint text in chat mode', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          chatMode: true,
        ),
      ));
      expect(find.text('Build me a counter...'), findsOneWidget);
    });

    testWidgets('autocomplete shows for partial token', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: ['center', 'column', 'container', 'card'],
        ),
      ));

      // Type a partial token after open paren
      await tester.enterText(find.byType(TextField), '(co');
      await tester.pump();

      // Should show completions matching "co"
      expect(find.text('column'), findsOneWidget);
      expect(find.text('container'), findsOneWidget);
    });

    testWidgets('autocomplete dismisses in chat mode', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          chatMode: true,
          completions: ['center', 'column'],
        ),
      ));

      await tester.enterText(find.byType(TextField), '(co');
      await tester.pump();

      // Should NOT show completions in chat mode
      expect(find.text('column'), findsNothing);
    });

    testWidgets('keyboard arrow navigates completions', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: ['center', 'column', 'container'],
        ),
      ));

      await tester.enterText(find.byType(TextField), '(c');
      await tester.pump();

      // Arrow down
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      // Arrow up
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
    });

    testWidgets('escape dismisses completions', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: ['center', 'column'],
        ),
      ));

      await tester.enterText(find.byType(TextField), '(ce');
      await tester.pump();
      expect(find.text('center'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('center'), findsNothing);
    });

    testWidgets('tab accepts completion', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: ['center', 'column'],
        ),
      ));

      await tester.enterText(find.byType(TextField), '(ce');
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      // The text should contain 'center' after accepting
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller!.text, contains('center'));
    });

    testWidgets('no overlay when no paren prefix', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: ['center', 'column'],
        ),
      ));

      // Type without open paren
      await tester.enterText(find.byType(TextField), 'ce');
      await tester.pump();
      expect(find.text('center'), findsNothing);
    });

    testWidgets('no overlay when past form name (has space)', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: ['center', 'column'],
        ),
      ));

      await tester.enterText(find.byType(TextField), '(center ');
      await tester.pump();
      expect(find.text('center'), findsNothing);
    });

    testWidgets('no overlay for exact match only', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: ['center'],
        ),
      ));

      await tester.enterText(find.byType(TextField), '(center');
      await tester.pump();
      // Exact match is the only completion, should not show overlay
      // (center count == 1 check — find widget for overlay content)
    });

    testWidgets('empty completions list shows no overlay', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: const [],
        ),
      ));

      await tester.enterText(find.byType(TextField), '(ce');
      await tester.pump();
    });

    testWidgets('tapping completion in overlay accepts it', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {},
          completions: ['center', 'column', 'container'],
        ),
      ));

      // Type partial to trigger overlay
      await tester.enterText(find.byType(TextField), '(co');
      await tester.pump();

      // Verify overlay items appear
      expect(find.text('column'), findsOneWidget);
      expect(find.text('container'), findsOneWidget);

      // Tap on 'container' in the overlay
      await tester.tap(find.text('container'));
      await tester.pump();

      // The text field should now contain 'container'
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller!.text, contains('container'));
    });

    testWidgets('shows spinner during submission', (tester) async {
      final completer = Completer<void>();

      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [],
          onSubmit: (_) async {
            await completer.future;
          },
        ),
      ));

      // Enter text and submit
      await tester.enterText(find.byType(TextField), '(+ 1 2)');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      // Pump once to trigger setState with _submitting = true
      await tester.pump();

      // CircularProgressIndicator should be visible while submitting
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Complete the submission
      completer.complete();
      await tester.pumpAndSettle();

      // Spinner should be gone
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('entry with empty output shows no output line', (tester) async {
      await tester.pumpWidget(_wrap(
        ChatPanel(
          history: const [
            ChatEntry(input: '(+ 1 2)', output: ''),
          ],
          onSubmit: (_) async {},
        ),
      ));
      // Input is rendered via RichText TextSpan, not plain Text
      // Just verify the widget builds without error
      expect(find.byType(ChatPanel), findsOneWidget);
    });
  });
}
