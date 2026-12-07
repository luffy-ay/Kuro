import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/brand/kuro_mark.dart';
import '../../core/theme/app_colors.dart';

double _easeOutCubic(double t) => 1 - math.pow(1 - t, 3).toDouble();

double _segment(double t, double start, double end) =>
    ((t - start) / (end - start)).clamp(0.0, 1.0);

/// Geometric aperture trace boot animation matching [KuroMark].
///
/// Sweeps the segmented outer arcs around center `(256, 256)`, ignites the
/// ember prism node, and reveals the geometric `K` blades behind a subtle
/// expanding shutter ring.
class ApertureSplash extends StatelessWidget {
  const ApertureSplash({
    super.key,
    required this.progress,
    this.size = 220,
    this.accent,
  });

  /// Animation progress from `0.0` (hidden) to `1.0` (settled mark).
  final double progress;
  final double size;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: AperturePainter(
          progress,
          accent: accent ?? AppColors.accent,
        ),
      ),
    );
  }
}

/// Minimal fade + slight scale pulse boot animation for quick starts.
class PulseSplash extends StatelessWidget {
  const PulseSplash({
    super.key,
    required this.progress,
    this.size = 200,
    this.accent,
  });

  final double progress;
  final double size;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final t = _easeOutCubic(_segment(progress, 0.0, 0.65));
    final pulse = 1.0 + 0.06 * math.sin(_segment(progress, 0.3, 0.9) * math.pi);
    final effectiveAccent = accent ?? AppColors.accent;
    return Opacity(
      opacity: t,
      child: Transform.scale(
        scale: (0.86 + 0.14 * t) * pulse,
        child: KuroMarkView(
          size: size * 0.72,
          accentColor: effectiveAccent,
        ),
      ),
    );
  }
}

/// CustomPainter driving [ApertureSplash]; kept public for unit/golden tests.
class AperturePainter extends CustomPainter {
  AperturePainter(this.t, {required this.accent});

  final double t;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / KuroMark.side;
    canvas.save();
    canvas.scale(s);

    final arcProgress = _easeOutCubic(_segment(t, 0.04, 0.56));
    final markReveal = _easeOutCubic(_segment(t, 0.24, 0.72));
    final emberIgnition = _easeOutCubic(_segment(t, 0.36, 0.80));
    final flareFade = 1.0 - _easeOutCubic(_segment(t, 0.56, 0.98));

    // Faint obsidian guide circle so the shutter sweep feels anchored.
    final guideAlpha = (0.08 * _easeOutCubic(_segment(t, 0.0, 0.25)));
    if (guideAlpha > 0) {
      canvas.drawCircle(
        KuroMark.center,
        KuroMark.apertureRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: guideAlpha),
      );
    }

    // Soft radial ember bloom behind the core.
    final glowStrength = _easeOutCubic(_segment(t, 0.12, 0.62));
    if (glowStrength > 0.01) {
      final bloomRadius = 175 + 45 * glowStrength;
      canvas.drawCircle(
        KuroMark.center,
        bloomRadius,
        Paint()
          ..shader = ui.Gradient.radial(
            KuroMark.center,
            bloomRadius,
            [
              accent.withValues(alpha: 0.26 * glowStrength),
              accent.withValues(alpha: 0.07 * glowStrength),
              Colors.transparent,
            ],
            const [0.0, 0.45, 1.0],
          ),
      );
    }

    // Progressive segmented aperture arcs.
    if (arcProgress > 0) {
      _drawTracedPath(
        canvas,
        KuroMark.upperArc,
        arcProgress,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 24
          ..strokeCap = ui.StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.88),
      );

      final accentStroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24
        ..strokeCap = ui.StrokeCap.round
        ..color = accent;
      if (flareFade > 0.04) {
        _drawTracedPath(
          canvas,
          KuroMark.lowerArc,
          arcProgress,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 28
            ..strokeCap = ui.StrokeCap.round
            ..color = accent.withValues(alpha: 0.42 * flareFade)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 * flareFade),
        );
      }
      _drawTracedPath(canvas, KuroMark.lowerArc, arcProgress, accentStroke);
    }

    // Monogram reveal with slight crisp scale-in.
    if (markReveal > 0) {
      canvas.save();
      final scale = 0.86 + 0.14 * markReveal;
      canvas.translate(KuroMark.center.dx, KuroMark.center.dy);
      canvas.scale(scale);
      canvas.translate(-KuroMark.center.dx, -KuroMark.center.dy);

      final monoColor = Color.lerp(
        accent,
        Colors.white,
        _easeOutCubic(_segment(t, 0.38, 0.82)),
      )!
          .withValues(alpha: markReveal);
      final monoPaint = Paint()..color = monoColor;
      canvas.drawPath(KuroMark.stem, monoPaint);
      canvas.drawPath(KuroMark.upperBlade, monoPaint);
      canvas.drawPath(KuroMark.lowerBlade, monoPaint);
      canvas.restore();
    }

    // Glowing ember apex facet.
    if (emberIgnition > 0) {
      final emberScale = 0.4 + 0.6 * emberIgnition;
      canvas.save();
      canvas.translate(KuroMark.emberNodeCenter.dx, KuroMark.emberNodeCenter.dy);
      canvas.scale(emberScale);
      canvas.translate(
        -KuroMark.emberNodeCenter.dx,
        -KuroMark.emberNodeCenter.dy,
      );
      final aura = 0.25 + 0.55 * flareFade;
      canvas.drawPath(
        KuroMark.emberFacet,
        Paint()
          ..color = accent.withValues(alpha: (aura * emberIgnition).clamp(0, 1))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 + 18 * flareFade),
      );
      canvas.drawPath(
        KuroMark.emberFacet,
        Paint()..color = accent.withValues(alpha: emberIgnition),
      );
      canvas.restore();
    }

    // Subtle aperture shockwave ring settling outward.
    final ringP = _segment(t, 0.46, 0.94);
    if (ringP > 0 && ringP < 1) {
      final easeRing = _easeOutCubic(ringP);
      canvas.drawCircle(
        KuroMark.center,
        KuroMark.apertureRadius + 58 * easeRing,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * (1 - easeRing)
          ..color = accent.withValues(alpha: 0.45 * (1 - easeRing)),
      );
    }

    canvas.restore();
  }

  void _drawTracedPath(
    Canvas canvas,
    Path source,
    double fraction,
    Paint paint,
  ) {
    final p = fraction.clamp(0.0, 1.0);
    if (p <= 0) return;
    if (p >= 1) {
      canvas.drawPath(source, paint);
      return;
    }
    for (final metric in source.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * p), paint);
    }
  }

  @override
  bool shouldRepaint(AperturePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.accent != accent;
}
