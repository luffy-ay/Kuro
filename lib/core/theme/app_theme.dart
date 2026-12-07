import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text.dart';
import 'ui_style_prefs.dart';

ThemeData buildAppTheme() {
  final scheme = ColorScheme.dark(
    surface: AppColors.bg,
    onSurface: AppColors.textPrimary,
    primary: AppColors.textPrimary, // white primary actions
    secondary: AppColors.accent,
    onPrimary: Colors.black,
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
    cardTheme: CardThemeData(
      color: UiStylePrefs.cardFill(AppColors.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(UiStylePrefs.radius(16)),
        side: UiStylePrefs.cardBorderSide() ?? BorderSide.none,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(UiStylePrefs.radius(22)),
        side: UiStylePrefs.cardBorderSide() ?? BorderSide.none,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(UiStylePrefs.radius(20)),
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.hairline,
      thickness: 0.5,
      space: 0.5,
    ),
  );
}
