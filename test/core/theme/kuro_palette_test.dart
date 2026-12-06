import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/theme/app_colors.dart';
import 'package:watch_app/core/theme/app_theme.dart';

void main() {
  test('Kuro color roles keep text and primary actions legible', () {
    final scheme = buildAppTheme().colorScheme;

    expect(
      _contrast(AppColors.textPrimary, AppColors.bg),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(AppColors.textSecondary, AppColors.bg),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(AppColors.textTertiary, AppColors.bg),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(scheme.onPrimary, scheme.primary),
      greaterThanOrEqualTo(4.5),
    );
    expect(_contrast(scheme.primary, AppColors.bg), greaterThanOrEqualTo(3));
  });
}

double _contrast(Color foreground, Color background) {
  final first = _luminance(foreground);
  final second = _luminance(background);
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}

double _luminance(Color color) {
  double linear(int channel) {
    final value = channel / 255;
    return value <= 0.04045
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * linear((color.r * 255).round()) +
      0.7152 * linear((color.g * 255).round()) +
      0.0722 * linear((color.b * 255).round());
}
