import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../theme/app_colors.dart';

LiquidGlassSettings liquidNavGlassSettings(
  double tint, {
  bool extraBlur = true,
  double glassVisibility = 0,
  double effectStrength = 1,
}) {
  final shade = glassVisibility.isFinite
      ? glassVisibility.clamp(0.0, 1.0)
      : 0.0;
  final strength = effectStrength.isFinite
      ? effectStrength.clamp(0.0, 1.0)
      : 1.0;
  final tintedGlass = Color.lerp(
    Color.lerp(
      AppColors.glassHighlight,
      Colors.black,
      tint,
    )!.withValues(alpha: 0.12),
    Colors.black.withValues(alpha: 0.72),
    shade,
  )!;
  return LiquidGlassSettings(
    glassColor: Color.lerp(AppColors.surface, tintedGlass, strength)!,
    bodyMode: GlassBodyMode.clear,
    blur: (extraBlur ? 3 : 0.6) * strength,
    thickness: 26 * strength,
    chromaticAberration: 0,
    lightIntensity: 0.16 * strength,
    refractiveIndex: 1 + 0.24 * strength,
    saturation: 1 + 0.15 * strength,
    ambientStrength: 0.06 * strength,
    fresnelStrength: 0.55 * strength,
    glowIntensity: 0.12 * strength,
    rimShade: 0.45 * strength,
    rimShadeEnds: 0.1 * strength,
    rimLight: 0.12 * strength,
    bodyShade: 0.12 * strength,
  );
}
