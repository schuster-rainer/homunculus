import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'theme.dart';

/// Cinematic Matrix rain with depth layers and GPU post-processing.
///
/// Three parallax layers (far/dim, mid, near/bright) create depth.
/// A GLSL fragment shader adds bloom, scanlines, chromatic aberration,
/// phosphor trails, and vignette when Impeller is available.
class MatrixRain extends StatefulWidget {
  final double opacity;
  const MatrixRain({super.key, this.opacity = 1.0});

  @override
  State<MatrixRain> createState() => _MatrixRainState();
}

class _MatrixRainState extends State<MatrixRain>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  final _layers = <_RainLayer>[];
  final _rng = Random();
  Size _lastSize = Size.zero;

  // Pointer-driven parallax
  Offset _pointer = Offset.zero; // normalized -1..1 from center
  Offset _smoothPointer = Offset.zero; // lerped for smoothness

  // Shader post-processing
  ui.FragmentProgram? _shaderProgram;
  ui.FragmentShader? _shader;
  bool _shaderFailed = false;

  // Glyph sets per layer — denser glyphs in foreground
  static const _glyphsFar = 'λΛΣΔΩψφ01∴∵⊕⊗∞≡';
  static const _glyphsMid = '()λΛΣΔΩψφαβγδεζηθ01アイウエオ∴∵⊕⊗∞≡≠∈∅';
  static const _glyphsNear =
      '()λΛΣΔΩψφαβγδεζηθκμνξπρστ01アイウエオカキクケコ∴∵⊕⊗∞≡≠∈∅⟐⟑';

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
    _ticker.addListener(_onTick);
    _loadShader();
  }

  Future<void> _loadShader() async {
    try {
      _shaderProgram =
          await ui.FragmentProgram.fromAsset('shaders/matrix_post.frag');
      _shader = _shaderProgram!.fragmentShader();
      debugPrint('[MatrixRain] Shader loaded. '
          'ImageFilter.shader supported: ${ui.ImageFilter.isShaderFilterSupported}');
    } catch (e) {
      _shaderFailed = true;
      debugPrint('[MatrixRain] Shader failed to load: $e');
    }
  }

  void _onTick() {
    if (!mounted) return;
    setState(() {
      // Smooth pointer lerp for buttery parallax
      _smoothPointer = Offset(
        _smoothPointer.dx + (_pointer.dx - _smoothPointer.dx) * 0.08,
        _smoothPointer.dy + (_pointer.dy - _smoothPointer.dy) * 0.08,
      );

      for (final layer in _layers) {
        for (final col in layer.columns) {
          col.tick(_rng, layer.glyphs, _lastSize.height);
        }
      }
    });
  }

  void _initLayers(Size size) {
    if (size == _lastSize && _layers.isNotEmpty) return;
    _lastSize = size;
    _layers.clear();

    // Layer 0: Far — sparse, slow, dim, small
    _layers.add(_buildLayer(
      size: size,
      glyphs: _glyphsFar,
      cellW: 28.0,
      fontSize: 10.0,
      speedRange: (0.3, 1.0),
      lengthRange: (6, 14),
      brightnessRange: (0.15, 0.3),
      sparsity: 0.4, // 40% of columns active
    ));

    // Layer 1: Mid — moderate density, medium speed
    _layers.add(_buildLayer(
      size: size,
      glyphs: _glyphsMid,
      cellW: 20.0,
      fontSize: 12.0,
      speedRange: (0.6, 1.8),
      lengthRange: (8, 18),
      brightnessRange: (0.35, 0.6),
      sparsity: 0.6,
    ));

    // Layer 2: Near — dense, fast, bright, large
    _layers.add(_buildLayer(
      size: size,
      glyphs: _glyphsNear,
      cellW: 18.0,
      fontSize: 14.0,
      speedRange: (1.0, 3.0),
      lengthRange: (10, 25),
      brightnessRange: (0.6, 1.0),
      sparsity: 0.7,
    ));
  }

  _RainLayer _buildLayer({
    required Size size,
    required String glyphs,
    required double cellW,
    required double fontSize,
    required (double, double) speedRange,
    required (int, int) lengthRange,
    required (double, double) brightnessRange,
    required double sparsity,
  }) {
    final count = (size.width / cellW).ceil();
    final columns = <_RainColumn>[];

    for (int i = 0; i < count; i++) {
      if (_rng.nextDouble() > sparsity) continue;

      columns.add(_RainColumn(
        x: i * cellW + (_rng.nextDouble() - 0.5) * cellW * 0.3,
        speed: speedRange.$1 +
            _rng.nextDouble() * (speedRange.$2 - speedRange.$1),
        length:
            lengthRange.$1 + _rng.nextInt(lengthRange.$2 - lengthRange.$1),
        offset: _rng.nextDouble() * size.height * 1.5,
        brightness: brightnessRange.$1 +
            _rng.nextDouble() * (brightnessRange.$2 - brightnessRange.$1),
        glyphs: glyphs,
        rng: _rng,
        hasSpark: _rng.nextDouble() < 0.08, // 8% chance of a neon spark
      ));
    }

    return _RainLayer(
      columns: columns,
      glyphs: glyphs,
      fontSize: fontSize,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<HomunculusColors>()!;
    final elapsed = DateTime.now().millisecondsSinceEpoch / 1000.0;

    return MouseRegion(
      onHover: (event) {
        final size = _lastSize;
        if (size.isEmpty) return;
        // Normalize to -1..1 from center
        _pointer = Offset(
          (event.localPosition.dx / size.width - 0.5) * 2.0,
          (event.localPosition.dy / size.height - 0.5) * 2.0,
        );
      },
      onExit: (_) => _pointer = Offset.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          _initLayers(size);

          // Parallax offsets: far=4px, mid=10px, near=20px
          const layerShifts = [4.0, 10.0, 20.0];

          final rainPaint = CustomPaint(
            size: size,
            painter: _MatrixPainter(
              layers: _layers,
              baseColor: colors.matrixColor,
              sparkColors: [
                HomunculusTheme.neonCyan,
                HomunculusTheme.neonPink,
                HomunculusTheme.neonYellow,
              ],
              opacity: widget.opacity,
              parallax: _smoothPointer,
              layerShifts: layerShifts,
              time: elapsed,
            ),
          );

          // Apply shader post-processing if available
          if (_shader != null &&
              !_shaderFailed &&
              ui.ImageFilter.isShaderFilterSupported) {
            _shader!
              ..setFloat(0, size.width) // u_size.x
              ..setFloat(1, size.height) // u_size.y
              // sampler 0 is auto-injected
              ..setFloat(2, elapsed); // u_time

            return ImageFiltered(
              imageFilter: ui.ImageFilter.shader(_shader!),
              child: rainPaint,
            );
          }

          return rainPaint;
        },
      ),
    );
  }
}

// ── Data ────────────────────────────────────────────────────────────

class _RainLayer {
  final List<_RainColumn> columns;
  final String glyphs;
  final double fontSize;

  _RainLayer({
    required this.columns,
    required this.glyphs,
    required this.fontSize,
  });
}

class _RainColumn {
  double x;
  double y;
  double speed;
  int length;
  double brightness;
  bool hasSpark;
  int sparkIndex;
  int sparkTimer;
  List<String> chars;

  _RainColumn({
    required this.x,
    required this.speed,
    required this.length,
    required double offset,
    required this.brightness,
    required String glyphs,
    required Random rng,
    this.hasSpark = false,
  })  : y = offset,
        sparkIndex = 0,
        sparkTimer = 0,
        chars = List.generate(
          8 + rng.nextInt(20),
          (_) => String.fromCharCode(
              glyphs.codeUnitAt(rng.nextInt(glyphs.length))),
        );

  void tick(Random rng, String glyphs, double maxH) {
    y += speed;
    if (y - length * 16 > maxH) {
      y = -length * 16.0;
      speed *= 0.9 + rng.nextDouble() * 0.2; // slight speed drift
      hasSpark = rng.nextDouble() < 0.08;
    }

    // Randomly mutate characters — faster mutation = more flicker
    final mutations = 1 + rng.nextInt(3);
    for (int m = 0; m < mutations; m++) {
      final idx = rng.nextInt(chars.length);
      chars[idx] = String.fromCharCode(
          glyphs.codeUnitAt(rng.nextInt(glyphs.length)));
    }

    // Spark cycling
    if (hasSpark) {
      sparkTimer++;
      if (sparkTimer > 3) {
        sparkTimer = 0;
        sparkIndex = rng.nextInt(min(5, chars.length));
      }
    }
  }
}

// ── Painter ─────────────────────────────────────────────────────────

class _MatrixPainter extends CustomPainter {
  final List<_RainLayer> layers;
  final Color baseColor;
  final List<Color> sparkColors;
  final double opacity;
  final Offset parallax;
  final List<double> layerShifts;
  final double time;

  _MatrixPainter({
    required this.layers,
    required this.baseColor,
    required this.sparkColors,
    required this.opacity,
    required this.parallax,
    required this.layerShifts,
    required this.time,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw each layer back-to-front for depth
    for (int li = 0; li < layers.length; li++) {
      final layer = layers[li];
      final cellH = layer.fontSize + 2.0;

      // Parallax shift for this depth layer
      final shift = li < layerShifts.length ? layerShifts[li] : 0.0;
      final px = parallax.dx * shift;
      final py = parallax.dy * shift * 0.5; // less vertical shift

      for (final col in layer.columns) {
        // Organic sway: gentle sine wave per column, unique phase
        final sway = sin(time * 0.4 + col.x * 0.03) * (2.0 + li * 1.5);
        final colX = col.x + px + sway;

        for (int i = 0; i < col.chars.length; i++) {
          final cy = col.y - i * cellH + py;
          if (cy < -cellH || cy > size.height + cellH) continue;

          // Exponential fade for more natural trail
          final t = i / col.chars.length;
          final fade = pow(1.0 - t, 2.2).toDouble();
          final alpha =
              (fade * col.brightness * opacity).clamp(0.0, 1.0);
          if (alpha < 0.015) continue;

          final isHead = i == 0;
          final isSpark = col.hasSpark && i == col.sparkIndex;

          Color glyphColor;
          if (isHead) {
            // Head: bright white with slight green tint
            glyphColor = Color.fromRGBO(220, 255, 230, alpha);
          } else if (isSpark) {
            // Neon spark: random retrowave color at full brightness
            final sparkColor =
                sparkColors[col.sparkTimer % sparkColors.length];
            glyphColor = sparkColor.withValues(
                alpha: (alpha * 1.5).clamp(0.0, 1.0));
          } else {
            glyphColor = baseColor.withValues(alpha: alpha);
          }

          final tp = TextPainter(
            text: TextSpan(
              text: col.chars[i],
              style: TextStyle(
                color: glyphColor,
                fontSize: layer.fontSize,
                fontFamily: 'monospace',
                fontWeight: isHead
                    ? FontWeight.bold
                    : isSpark
                        ? FontWeight.w600
                        : FontWeight.w300,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(colX, cy));

          // Head glow halo — draw a soft circle behind the head glyph
          if (isHead && alpha > 0.3) {
            final glowPaint = Paint()
              ..color = baseColor.withValues(alpha: alpha * 0.15)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
            canvas.drawCircle(
              Offset(colX + layer.fontSize * 0.4, cy + layer.fontSize * 0.5),
              layer.fontSize * 0.8,
              glowPaint,
            );
          }

          // Spark glow
          if (isSpark) {
            final sparkGlow = Paint()
              ..color = glyphColor.withValues(alpha: alpha * 0.25)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
            canvas.drawCircle(
              Offset(colX + layer.fontSize * 0.4, cy + layer.fontSize * 0.5),
              layer.fontSize * 0.6,
              sparkGlow,
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_MatrixPainter old) => true;
}
