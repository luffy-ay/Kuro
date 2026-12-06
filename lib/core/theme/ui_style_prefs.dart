import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/hive/safe_box.dart';

import 'app_colors.dart';

/// How navigation chrome is arranged on desktop screens.
enum DesktopNavMode {
  sidebar('Left sidebar'),
  dock('Floating dock'),
  topBar('Top bar');

  const DesktopNavMode(this.label);
  final String label;
}

/// Global corner roundness preset across cards, dialogs, and posters.
enum CornerPreset {
  sharp('Sharp', 0.55),
  balanced('Balanced', 1.0),
  soft('Soft', 1.4);

  const CornerPreset(this.label, this.scale);
  final String label;
  final double scale;
}

/// Visual treatment for containers and cards (`SettingsCard`, desktop bars).
enum SurfaceStyle {
  glass('Obsidian glass'),
  solid('Solid slate'),
  outlined('Outlined');

  const SurfaceStyle(this.label);
  final String label;
}

/// Control padding & layout spacing density.
enum UiDensity {
  comfortable('Comfortable', 1.0),
  compact('Compact', 0.78);

  const UiDensity(this.label, this.scale);
  final String label;
  final double scale;
}

/// Persistent visual-customization preferences (corner radius, card surfaces,
/// spacing density, and desktop navigation layout).
///
/// Safe to read even when Hive boxes have not been opened (e.g. standalone
/// widget tests), returning Obsidian defaults without throwing.
class UiStylePrefs {
  UiStylePrefs._();

  static const String boxName = 'ui_style_prefs';
  static const String _desktopNavKey = 'desktopNavMode';
  static const String _cornerKey = 'cornerPreset';
  static const String _surfaceKey = 'surfaceStyle';
  static const String _densityKey = 'uiDensity';
  static const String _sidebarCollapsedKey = 'sidebarCollapsed';

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static DesktopNavMode? _desktopNavCache;
  static CornerPreset? _cornerCache;
  static SurfaceStyle? _surfaceCache;
  static UiDensity? _densityCache;
  static bool? _sidebarCollapsedCache;

  static bool get isDesktop => !(Platform.isAndroid || Platform.isIOS);

  static Future<void> init() async {
    _desktopNavCache = null;
    _cornerCache = null;
    _surfaceCache = null;
    _densityCache = null;
    _sidebarCollapsedCache = null;
    if (!Hive.isBoxOpen(boxName)) {
      await openBoxSafely(boxName);
    }
  }

  static Box? get _box => Hive.isBoxOpen(boxName) ? Hive.box(boxName) : null;

  static DesktopNavMode get desktopNavMode {
    final box = _box;
    if (box == null) return DesktopNavMode.sidebar;
    final cached = _desktopNavCache;
    if (cached != null) return cached;
    final raw = box.get(_desktopNavKey);
    return _desktopNavCache =
        DesktopNavMode.values.where((m) => m.name == raw).firstOrNull ??
        DesktopNavMode.sidebar;
  }

  static Future<void> setDesktopNavMode(DesktopNavMode mode) async {
    _desktopNavCache = mode;
    revision.value++;
    await _box?.put(_desktopNavKey, mode.name);
  }

  static CornerPreset get cornerPreset {
    final box = _box;
    if (box == null) return CornerPreset.balanced;
    final cached = _cornerCache;
    if (cached != null) return cached;
    final raw = box.get(_cornerKey);
    return _cornerCache =
        CornerPreset.values.where((c) => c.name == raw).firstOrNull ??
        CornerPreset.balanced;
  }

  static Future<void> setCornerPreset(CornerPreset preset) async {
    _cornerCache = preset;
    revision.value++;
    await _box?.put(_cornerKey, preset.name);
  }

  static SurfaceStyle get surfaceStyle {
    final box = _box;
    if (box == null) return SurfaceStyle.glass;
    final cached = _surfaceCache;
    if (cached != null) return cached;
    final raw = box.get(_surfaceKey);
    return _surfaceCache =
        SurfaceStyle.values.where((s) => s.name == raw).firstOrNull ??
        SurfaceStyle.glass;
  }

  static Future<void> setSurfaceStyle(SurfaceStyle style) async {
    _surfaceCache = style;
    revision.value++;
    await _box?.put(_surfaceKey, style.name);
  }

  static UiDensity get density {
    final box = _box;
    if (box == null) return UiDensity.comfortable;
    final cached = _densityCache;
    if (cached != null) return cached;
    final raw = box.get(_densityKey);
    return _densityCache =
        UiDensity.values.where((d) => d.name == raw).firstOrNull ??
        UiDensity.comfortable;
  }

  static Future<void> setDensity(UiDensity value) async {
    _densityCache = value;
    revision.value++;
    await _box?.put(_densityKey, value.name);
  }

  static bool get sidebarCollapsed {
    final box = _box;
    if (box == null) return false;
    return _sidebarCollapsedCache ??=
        (box.get(_sidebarCollapsedKey) as bool?) ?? false;
  }

  static Future<void> setSidebarCollapsed(bool collapsed) async {
    _sidebarCollapsedCache = collapsed;
    revision.value++;
    await _box?.put(_sidebarCollapsedKey, collapsed);
  }

  /// Scales any nominal border radius according to [cornerPreset].
  static double radius(double base) =>
      (base * cornerPreset.scale).clamp(2.0, 32.0);

  /// Scales padding distances according to [density].
  static double spacing(double base) => base * density.scale;

  /// Effective surface fill color for grouped cards & chrome.
  static Color cardFill(Color base) => switch (surfaceStyle) {
    SurfaceStyle.glass => base.withValues(alpha: 0.78),
    SurfaceStyle.solid => base,
    SurfaceStyle.outlined => Color.lerp(AppColors.bg, base, 0.38) ?? base,
  };

  /// Subtle card outline based on [surfaceStyle] (null for flat solid cards).
  static BorderSide? cardBorderSide({bool accentTint = false}) =>
      switch (surfaceStyle) {
        SurfaceStyle.glass => BorderSide(
          color: accentTint
              ? AppColors.accent.withValues(alpha: 0.34)
              : Colors.white.withValues(alpha: 0.08),
        ),
        SurfaceStyle.solid => null,
        SurfaceStyle.outlined => BorderSide(
          color: accentTint
              ? AppColors.accent.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.14),
          width: 1.1,
        ),
      };
}
