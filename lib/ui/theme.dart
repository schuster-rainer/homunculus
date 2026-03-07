import 'package:flutter/material.dart';

/// Homunculus retrowave theme — vibrant neon on deep dark / crisp light.
abstract final class HomunculusTheme {
  // ── Retrowave palette ──────────────────────────────────────────────
  static const neonCyan = Color(0xFF00F0FF);
  static const neonPink = Color(0xFFFF2D7B);
  static const neonYellow = Color(0xFFFFE14D);
  static const matrixGreen = Color(0xFF00FF41);

  // Dark surfaces
  static const _darkBg = Color(0xFF0A0A0F);
  static const _darkSurface = Color(0xFF12121A);
  static const _darkSurfaceHigh = Color(0xFF1A1A25);

  // Light surfaces
  static const _lightBg = Color(0xFFF8F7F4);
  static const _lightSurface = Color(0xFFFFFFFF);
  static const _lightSurfaceHigh = Color(0xFFF0EFEC);

  // ── Shared typography ──────────────────────────────────────────────
  static const _mono = TextStyle(
    fontFamily: 'JetBrains Mono',
    fontFamilyFallback: ['SF Mono', 'Fira Code', 'monospace'],
    letterSpacing: -0.3,
  );

  static const _display = TextStyle(
    fontFamily: 'JetBrains Mono',
    fontFamilyFallback: ['SF Mono', 'Fira Code', 'monospace'],
    fontWeight: FontWeight.w700,
    letterSpacing: 4.0,
  );

  // ── Dark Theme ─────────────────────────────────────────────────────
  static ThemeData dark() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: _darkBg,
      colorScheme: const ColorScheme.dark(
        primary: neonCyan,
        secondary: neonPink,
        tertiary: neonYellow,
        surface: _darkSurface,
        onSurface: Color(0xFFE0E0E0),
        onPrimary: _darkBg,
      ),
      textTheme: TextTheme(
        displaySmall: _display.copyWith(color: neonCyan, fontSize: 16),
        bodyMedium: _mono.copyWith(color: const Color(0xFFB0B0B0), fontSize: 13),
        bodySmall: _mono.copyWith(color: const Color(0xFF707070), fontSize: 12),
        labelLarge: _mono.copyWith(color: neonCyan, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      dividerColor: const Color(0xFF2A2A35),
      inputDecorationTheme: InputDecorationTheme(
        border: InputBorder.none,
        hintStyle: _mono.copyWith(color: const Color(0xFF404050), fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      iconTheme: const IconThemeData(color: neonPink, size: 18),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: neonCyan),
      extensions: const [
        HomunculusColors(
          canvasBg: _darkBg,
          panelBg: _darkSurface,
          panelBgHigh: _darkSurfaceHigh,
          inputBg: _darkSurfaceHigh,
          accent: neonCyan,
          accentSecondary: neonPink,
          accentTertiary: neonYellow,
          matrixColor: matrixGreen,
          promptPrefix: neonPink,
          resultText: neonCyan,
          errorText: neonPink,
          mutedText: Color(0xFF505060),
          glowOpacity: 0.15,
        ),
      ],
    );
  }

  // ── Light Theme ────────────────────────────────────────────────────
  static ThemeData light() {
    // Deeper neon variants for light backgrounds
    const deepCyan = Color(0xFF0099A8);
    const deepPink = Color(0xFFCC1A5E);
    const deepYellow = Color(0xFFB89A00);

    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: _lightBg,
      colorScheme: ColorScheme.light(
        primary: deepCyan,
        secondary: deepPink,
        tertiary: deepYellow,
        surface: _lightSurface,
        onSurface: const Color(0xFF1A1A25),
        onPrimary: Colors.white,
      ),
      textTheme: TextTheme(
        displaySmall: _display.copyWith(color: deepCyan, fontSize: 16),
        bodyMedium: _mono.copyWith(color: const Color(0xFF3A3A4A), fontSize: 13),
        bodySmall: _mono.copyWith(color: const Color(0xFF8A8A9A), fontSize: 12),
        labelLarge: _mono.copyWith(color: deepCyan, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      dividerColor: const Color(0xFFE0DFD8),
      inputDecorationTheme: InputDecorationTheme(
        border: InputBorder.none,
        hintStyle: _mono.copyWith(color: const Color(0xFFB0B0B8), fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      iconTheme: IconThemeData(color: deepPink, size: 18),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: deepCyan),
      extensions: [
        HomunculusColors(
          canvasBg: _lightBg,
          panelBg: _lightSurface,
          panelBgHigh: _lightSurfaceHigh,
          inputBg: _lightSurfaceHigh,
          accent: deepCyan,
          accentSecondary: deepPink,
          accentTertiary: deepYellow,
          matrixColor: const Color(0xFF00994D),
          promptPrefix: deepPink,
          resultText: deepCyan,
          errorText: deepPink,
          mutedText: const Color(0xFFB0B0B8),
          glowOpacity: 0.08,
        ),
      ],
    );
  }
}

/// Custom semantic colors accessible via `Theme.of(context).extension<HomunculusColors>()`.
@immutable
class HomunculusColors extends ThemeExtension<HomunculusColors> {
  final Color canvasBg;
  final Color panelBg;
  final Color panelBgHigh;
  final Color inputBg;
  final Color accent;
  final Color accentSecondary;
  final Color accentTertiary;
  final Color matrixColor;
  final Color promptPrefix;
  final Color resultText;
  final Color errorText;
  final Color mutedText;
  final double glowOpacity;

  const HomunculusColors({
    required this.canvasBg,
    required this.panelBg,
    required this.panelBgHigh,
    required this.inputBg,
    required this.accent,
    required this.accentSecondary,
    required this.accentTertiary,
    required this.matrixColor,
    required this.promptPrefix,
    required this.resultText,
    required this.errorText,
    required this.mutedText,
    required this.glowOpacity,
  });

  @override
  HomunculusColors copyWith({
    Color? canvasBg,
    Color? panelBg,
    Color? panelBgHigh,
    Color? inputBg,
    Color? accent,
    Color? accentSecondary,
    Color? accentTertiary,
    Color? matrixColor,
    Color? promptPrefix,
    Color? resultText,
    Color? errorText,
    Color? mutedText,
    double? glowOpacity,
  }) {
    return HomunculusColors(
      canvasBg: canvasBg ?? this.canvasBg,
      panelBg: panelBg ?? this.panelBg,
      panelBgHigh: panelBgHigh ?? this.panelBgHigh,
      inputBg: inputBg ?? this.inputBg,
      accent: accent ?? this.accent,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      accentTertiary: accentTertiary ?? this.accentTertiary,
      matrixColor: matrixColor ?? this.matrixColor,
      promptPrefix: promptPrefix ?? this.promptPrefix,
      resultText: resultText ?? this.resultText,
      errorText: errorText ?? this.errorText,
      mutedText: mutedText ?? this.mutedText,
      glowOpacity: glowOpacity ?? this.glowOpacity,
    );
  }

  @override
  HomunculusColors lerp(HomunculusColors? other, double t) {
    if (other is! HomunculusColors) return this;
    return HomunculusColors(
      canvasBg: Color.lerp(canvasBg, other.canvasBg, t)!,
      panelBg: Color.lerp(panelBg, other.panelBg, t)!,
      panelBgHigh: Color.lerp(panelBgHigh, other.panelBgHigh, t)!,
      inputBg: Color.lerp(inputBg, other.inputBg, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      accentTertiary: Color.lerp(accentTertiary, other.accentTertiary, t)!,
      matrixColor: Color.lerp(matrixColor, other.matrixColor, t)!,
      promptPrefix: Color.lerp(promptPrefix, other.promptPrefix, t)!,
      resultText: Color.lerp(resultText, other.resultText, t)!,
      errorText: Color.lerp(errorText, other.errorText, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      glowOpacity: glowOpacity + (other.glowOpacity - glowOpacity) * t,
    );
  }
}
