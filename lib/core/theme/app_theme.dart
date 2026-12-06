import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text.dart';

ThemeData buildAppTheme() {
  final scheme = ColorScheme.dark(
    surface: AppColors.bg,
    onSurface: AppColors.textPrimary,
    primary: AppColors.accent,
    onPrimary: AppColors.textPrimary,
    secondary: AppColors.glassHighlight,
    onSecondary: AppColors.bg,
    outline: AppColors.textTertiary,
    outlineVariant: AppColors.hairline,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: AppText.fontFamily,
    fontFamilyFallback: AppText.fontFamilyFallback,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.hairline,
      thickness: 0.5,
      space: 0.5,
    ),
  );
}
