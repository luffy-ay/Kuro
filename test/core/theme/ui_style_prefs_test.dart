import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/theme/app_colors.dart';
import 'package:watch_app/core/theme/ui_style_prefs.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('ui_style_prefs');
    Hive.init(tmp.path);
    await UiStylePrefs.init();
  });

  tearDown(() async {
    await Hive.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('defaults match Obsidian & Ember baseline cleanly', () {
    expect(UiStylePrefs.desktopNavMode, DesktopNavMode.sidebar);
    expect(UiStylePrefs.cornerPreset, CornerPreset.balanced);
    expect(UiStylePrefs.surfaceStyle, SurfaceStyle.glass);
    expect(UiStylePrefs.density, UiDensity.comfortable);
    expect(UiStylePrefs.sidebarCollapsed, isFalse);
    expect(UiStylePrefs.radius(16), 16.0);
    expect(AppColors.defaultAccent, const Color(0xFFFF6B35));
    expect(AppColors.defaultBg, const Color(0xFF0A0C10));
  });

  test('persists desktop nav mode, corner preset, surface, and density', () async {
    await UiStylePrefs.setDesktopNavMode(DesktopNavMode.topBar);
    await UiStylePrefs.setCornerPreset(CornerPreset.sharp);
    await UiStylePrefs.setSurfaceStyle(SurfaceStyle.outlined);
    await UiStylePrefs.setDensity(UiDensity.compact);
    await UiStylePrefs.setSidebarCollapsed(true);

    expect(UiStylePrefs.desktopNavMode, DesktopNavMode.topBar);
    expect(UiStylePrefs.cornerPreset, CornerPreset.sharp);
    expect(UiStylePrefs.surfaceStyle, SurfaceStyle.outlined);
    expect(UiStylePrefs.density, UiDensity.compact);
    expect(UiStylePrefs.sidebarCollapsed, isTrue);
    expect(UiStylePrefs.radius(20), lessThan(20));
    expect(UiStylePrefs.spacing(10), lessThan(10));
  });

  test('returns defaults safely when box is closed', () async {
    await Hive.close();
    expect(() => UiStylePrefs.desktopNavMode, returnsNormally);
    expect(UiStylePrefs.desktopNavMode, DesktopNavMode.sidebar);
    expect(UiStylePrefs.cornerPreset, CornerPreset.balanced);
  });
}
