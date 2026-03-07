import 'dart:math';
import 'package:flutter/material.dart';

import 'theme.dart';

/// Falling-glyph Matrix rain rendered via CustomPainter.
///
/// Lightweight: runs a single ticker, draws columns of characters
/// that fade from bright to transparent as they fall. Uses Lisp/Kanji
/// glyphs for the Homunculus aesthetic.
class MatrixRain extends StatefulWidget {
  /// Opacity multiplier for the whole effect (0.0–1.0).
  final double opacity;

  const MatrixRain({super.key, this.opacity = 1.0});

  @override
  State<MatrixRain> createState() => _MatrixRainState();
}

class _MatrixRainState extends State<MatrixRain>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  final _columns = <_RainColumn>[];
  final _rng = Random();
  Size _lastSize = Size.zero;

  // Glyph set: mix of Lisp parens, katakana fragments, alchemical symbols
  static const _glyphs =
      '()λΛΣΔΩψφαβγδεζηθκμνξπρστ01アイウエオカキクケコ∴∵⊕⊗∞≡≠∈∅⟐⟑';

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
    _ticker.addListener(_onTick);
  }

  void _onTick() {
    if (!mounted) return;
    setState(() {
      for (final col in _columns) {
        col.tick(_rng, _glyphs, _lastSize.height);
      }
    });
  }

  void _initColumns(Size size) {
    if (size == _lastSize && _columns.isNotEmpty) return;
    _lastSize = size;
    _columns.clear();

    const cellW = 18.0;
    final count = (size.width / cellW).ceil();
    for (int i = 0; i < count; i++) {
      _columns.add(_RainColumn(
        x: i * cellW,
        speed: 0.8 + _rng.nextDouble() * 2.2,
        length: 8 + _rng.nextInt(20),
        offset: _rng.nextDouble() * size.height,
        glyphs: _glyphs,
        rng: _rng,
      ));
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<HomunculusColors>()!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _initColumns(size);
        return CustomPaint(
          size: size,
          painter: _MatrixPainter(
            columns: _columns,
            color: colors.matrixColor,
            opacity: widget.opacity,
          ),
        );
      },
    );
  }
}

class _RainColumn {
  double x;
  double y;
  double speed;
  int length;
  List<String> chars;

  _RainColumn({
    required this.x,
    required this.speed,
    required this.length,
    required double offset,
    required String glyphs,
    required Random rng,
  })  : y = offset,
        chars = List.generate(
          8 + rng.nextInt(20),
          (_) => String.fromCharCode(
              glyphs.codeUnitAt(rng.nextInt(glyphs.length))),
        );

  void tick(Random rng, String glyphs, double maxH) {
    y += speed;
    if (y - length * 16 > maxH) {
      y = -length * 16.0;
      speed = 0.8 + rng.nextDouble() * 2.2;
    }
    // Randomly mutate one character for flicker
    if (rng.nextInt(4) == 0) {
      final idx = rng.nextInt(chars.length);
      chars[idx] = String.fromCharCode(
          glyphs.codeUnitAt(rng.nextInt(glyphs.length)));
    }
  }
}

class _MatrixPainter extends CustomPainter {
  final List<_RainColumn> columns;
  final Color color;
  final double opacity;

  _MatrixPainter({
    required this.columns,
    required this.color,
    required this.opacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const cellH = 16.0;

    for (final col in columns) {
      for (int i = 0; i < col.chars.length; i++) {
        final cy = col.y - i * cellH;
        if (cy < -cellH || cy > size.height + cellH) continue;

        // Head glyph is brightest, trail fades out
        final fade = 1.0 - (i / col.chars.length);
        final alpha = (fade * 0.7 * opacity).clamp(0.0, 1.0);
        if (alpha < 0.02) continue;

        final isHead = i == 0;
        final glyphColor = isHead
            ? Color.fromRGBO(255, 255, 255, alpha)
            : color.withValues(alpha: alpha);

        final tp = TextPainter(
          text: TextSpan(
            text: col.chars[i],
            style: TextStyle(
              color: glyphColor,
              fontSize: 13,
              fontFamily: 'monospace',
              fontWeight: isHead ? FontWeight.bold : FontWeight.w300,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(col.x, cy));
      }
    }
  }

  @override
  bool shouldRepaint(_MatrixPainter old) => true;
}
