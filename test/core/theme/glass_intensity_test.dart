import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/theme/theme_controller.dart';

void main() {
  late Directory hiveDirectory;

  setUp(() async {
    hiveDirectory = await Directory.systemTemp.createTemp('zangetsu-glass-');
    Hive.init(hiveDirectory.path);
    await Hive.openBox(ThemeController.boxName);
  });

  tearDown(() async {
    await Hive.close();
    await hiveDirectory.delete(recursive: true);
  });

  test(
    'glass intensity defaults to full and persists bounded values',
    () async {
      expect(
        ThemeController.glassIntensity,
        ThemeController.defaultGlassIntensity,
      );

      await ThemeController.setGlassIntensity(0.35);
      expect(ThemeController.glassIntensity, 0.35);

      await ThemeController.setGlassIntensity(2);
      expect(ThemeController.glassIntensity, 1);

      await ThemeController.setGlassIntensity(-1);
      expect(ThemeController.glassIntensity, 0);

      await ThemeController.setGlassIntensity(double.nan);
      expect(
        ThemeController.glassIntensity,
        ThemeController.defaultGlassIntensity,
      );
    },
  );
}
