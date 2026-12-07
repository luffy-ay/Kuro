import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app_config.dart';
import '../theme/app_colors.dart';

/// Geometric Obsidian & Ember mark for Kuro, drawn procedurally in a
/// `{0, 0, 512, 512}` box so icons, headers, and the boot splash stay crisp at
/// every DPI without bitmap or SVG overhead.
class KuroMark {
  KuroMark._();

  static const double side = 512;
  static const Offset center = Offset(256, 256);
  static const double apertureRadius = 194;
  static const Offset emberNodeCenter = Offset(338, 256);
  static const double emberNodeRadius = 17;

  static Path? _stem;
  static Path? _upperBlade;
  static Path? _lowerBlade;
  static Path? _upperArc;
  static Path? _lowerArc;
  static Path? _diamondAccent;

  /// Vertical prism pillar forming the left spine of the `K` monogram.
  static Path get stem => _stem ??= (Path()
    ..moveTo(166, 154)
    ..lineTo(192, 134)
    ..lineTo(214, 134)
    ..lineTo(214, 378)
    ..lineTo(166, 358)
    ..close());

  /// Upper diagonal prism blade of the `K`.
  static Path get upperBlade => _upperBlade ??= (Path()
    ..moveTo(228, 224)
    ..lineTo(318, 134)
    ..lineTo(366, 134)
    ..lineTo(260, 240)
    ..lineTo(228, 240)
    ..close());

  /// Lower diagonal prism blade of the `K`.
  static Path get lowerBlade => _lowerBlade ??= (Path()
    ..moveTo(228, 268)
    ..lineTo(264, 268)
    ..lineTo(366, 378)
    ..lineTo(316, 378)
    ..lineTo(228, 286)
    ..close());

  /// Top-left segmented aperture arc around the monogram.
  static Path get upperArc => _upperArc ??= (Path()
    ..addArc(
      Rect.fromCircle(center: center, radius: apertureRadius),
      math.pi * 1.06,
      math.pi * 0.84,
    ));

  /// Bottom-right segmented aperture arc around the monogram.
  static Path get lowerArc => _lowerArc ??= (Path()
    ..addArc(
      Rect.fromCircle(center: center, radius: apertureRadius),
      math.pi * 0.06,
      math.pi * 0.84,
    ));

  /// Small chamfered ember facet tucked inside the right apex of the `K`.
  static Path get emberFacet => _diamondAccent ??= (Path()
    ..moveTo(334, 232)
    ..lineTo(362, 256)
    ..lineTo(334, 280)
    ..lineTo(310, 256)
    ..close());
}

/// Crisp vector rendering of [KuroMark] at any logical [size].
class KuroMarkView extends StatelessWidget {
  const KuroMarkView({
    super.key,
    this.size = 28,
    this.color,
    this.accentColor,
    this.showArcs = true,
  });

  final double size;
  final Color? color;
  final Color? accentColor;
  final bool showArcs;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _KuroMarkPainter(
          primary: color ?? Colors.white,
          accent: accentColor ?? AppColors.accent,
          showArcs: showArcs,
        ),
      ),
    );
  }
}

class _KuroMarkPainter extends CustomPainter {
  const _KuroMarkPainter({
    required this.primary,
    required this.accent,
    required this.showArcs,
  });

  final Color primary;
  final Color accent;
  final bool showArcs;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / KuroMark.side;
    canvas.save();
    canvas.scale(s);

    if (showArcs) {
      final upperPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24
        ..strokeCap = ui.StrokeCap.round
        ..color = primary.withValues(alpha: 0.86);
      final lowerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24
        ..strokeCap = ui.StrokeCap.round
        ..color = accent;
      canvas.drawPath(KuroMark.upperArc, upperPaint);
      canvas.drawPath(KuroMark.lowerArc, lowerPaint);
    }

    final monoPaint = Paint()..color = primary;
    canvas.drawPath(KuroMark.stem, monoPaint);
    canvas.drawPath(KuroMark.upperBlade, monoPaint);
    canvas.drawPath(KuroMark.lowerBlade, monoPaint);

    final glowPaint = Paint()
      ..color = accent.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.drawPath(KuroMark.emberFacet, glowPaint);
    canvas.drawPath(KuroMark.emberFacet, Paint()..color = accent);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_KuroMarkPainter oldDelegate) =>
      oldDelegate.primary != primary ||
      oldDelegate.accent != accent ||
      oldDelegate.showArcs != showArcs;
}

/// Horizontal lockup combining [KuroMarkView] and sleek tracked brand text.
class KuroBrandLockup extends StatelessWidget {
  const KuroBrandLockup({
    super.key,
    this.markSize = 34,
    this.fontSize = 24,
    this.accentColor,
    this.showArcs = true,
  });

  final double markSize;
  final double fontSize;
  final Color? accentColor;
  final bool showArcs;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? AppColors.accent;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (markSize > 0) ...[
          KuroMarkView(
            size: markSize,
            accentColor: accent,
            showArcs: showArcs,
          ),
          SizedBox(width: markSize * 0.34),
        ],
        Text(
          kAppName.toUpperCase(),
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: fontSize * 0.22,
            color: AppColors.textPrimary,
            height: 1,
          ),
        ),
      ],
    );
  }
}
