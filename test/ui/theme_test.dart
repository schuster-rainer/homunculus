import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/ui/theme.dart';

void main() {
  group('HomunculusTheme.dark()', () {
    test('returns dark theme', () {
      final theme = HomunculusTheme.dark();
      expect(theme.brightness, Brightness.dark);
    });

    test('has HomunculusColors extension', () {
      final theme = HomunculusTheme.dark();
      final colors = theme.extension<HomunculusColors>();
      expect(colors, isNotNull);
      expect(colors!.accent, HomunculusTheme.neonCyan);
      expect(colors.glowOpacity, 0.15);
    });
  });

  group('HomunculusTheme.light()', () {
    test('returns light theme', () {
      final theme = HomunculusTheme.light();
      expect(theme.brightness, Brightness.light);
    });

    test('has HomunculusColors extension', () {
      final theme = HomunculusTheme.light();
      final colors = theme.extension<HomunculusColors>();
      expect(colors, isNotNull);
      expect(colors!.glowOpacity, 0.08);
    });
  });

  group('HomunculusColors', () {
    const dark = HomunculusColors(
      canvasBg: Color(0xFF0A0A0F),
      panelBg: Color(0xFF12121A),
      panelBgHigh: Color(0xFF1A1A25),
      inputBg: Color(0xFF1A1A25),
      accent: Color(0xFF00F0FF),
      accentSecondary: Color(0xFFFF2D7B),
      accentTertiary: Color(0xFFFFE14D),
      matrixColor: Color(0xFF00FF41),
      promptPrefix: Color(0xFFFF2D7B),
      resultText: Color(0xFF00F0FF),
      errorText: Color(0xFFFF2D7B),
      mutedText: Color(0xFF505060),
      glowOpacity: 0.15,
    );

    const light = HomunculusColors(
      canvasBg: Color(0xFFF8F7F4),
      panelBg: Color(0xFFFFFFFF),
      panelBgHigh: Color(0xFFF0EFEC),
      inputBg: Color(0xFFF0EFEC),
      accent: Color(0xFF0099A8),
      accentSecondary: Color(0xFFCC1A5E),
      accentTertiary: Color(0xFFB89A00),
      matrixColor: Color(0xFF00994D),
      promptPrefix: Color(0xFFCC1A5E),
      resultText: Color(0xFF0099A8),
      errorText: Color(0xFFCC1A5E),
      mutedText: Color(0xFFB0B0B8),
      glowOpacity: 0.08,
    );

    group('copyWith', () {
      test('no args returns identical', () {
        final copy = dark.copyWith();
        expect(copy.canvasBg, dark.canvasBg);
        expect(copy.accent, dark.accent);
        expect(copy.glowOpacity, dark.glowOpacity);
      });

      test('overrides single field', () {
        final copy = dark.copyWith(accent: Colors.red);
        expect(copy.accent, Colors.red);
        expect(copy.canvasBg, dark.canvasBg); // others unchanged
      });

      test('overrides all fields', () {
        final copy = dark.copyWith(
          canvasBg: Colors.white,
          panelBg: Colors.white,
          panelBgHigh: Colors.white,
          inputBg: Colors.white,
          accent: Colors.red,
          accentSecondary: Colors.blue,
          accentTertiary: Colors.green,
          matrixColor: Colors.green,
          promptPrefix: Colors.blue,
          resultText: Colors.red,
          errorText: Colors.red,
          mutedText: Colors.grey,
          glowOpacity: 0.5,
        );
        expect(copy.canvasBg, Colors.white);
        expect(copy.accent, Colors.red);
        expect(copy.glowOpacity, 0.5);
      });
    });

    group('lerp', () {
      test('t=0 returns this', () {
        final result = dark.lerp(light, 0);
        expect(result.canvasBg, dark.canvasBg);
        expect(result.glowOpacity, dark.glowOpacity);
      });

      test('t=1 returns other', () {
        final result = dark.lerp(light, 1);
        expect(result.canvasBg, light.canvasBg);
        expect(result.glowOpacity, closeTo(light.glowOpacity, 0.001));
      });

      test('t=0.5 interpolates', () {
        final result = dark.lerp(light, 0.5);
        // glowOpacity: 0.15 → 0.08, midpoint ~0.115
        expect(result.glowOpacity, closeTo(0.115, 0.001));
      });

      test('null other returns this', () {
        final result = dark.lerp(null, 0.5);
        expect(result.canvasBg, dark.canvasBg);
        expect(result.glowOpacity, dark.glowOpacity);
      });
    });
  });
}
