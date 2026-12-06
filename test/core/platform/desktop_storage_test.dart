import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/download/download_prefs.dart';
import 'package:watch_app/core/platform/app_paths.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('desktop_storage_test');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('desktopDownloadsRoot honors custom non-SAF directory unless private', () async {
    final custom = '${tempDir.path}${Platform.pathSeparator}Custom';
    final publicDir = await desktopDownloadsRoot(
      customLocation: custom,
      keepPrivate: false,
    );
    expect(publicDir.path, custom);
  });

  test('moveFileToDirectory moves and replaces existing destination file', () async {
    final srcDir = Directory('${tempDir.path}${Platform.pathSeparator}src')
      ..createSync();
    final dstDir = Directory('${tempDir.path}${Platform.pathSeparator}dst')
      ..createSync();
    final src = File('${srcDir.path}${Platform.pathSeparator}sample.cbz')
      ..writeAsStringSync('new-bytes');
    File(
      '${dstDir.path}${Platform.pathSeparator}sample.cbz',
    ).writeAsStringSync('old-bytes');

    final movedPath = await moveFileToDirectory(src, dstDir);
    expect(src.existsSync(), isFalse);
    expect(File(movedPath).existsSync(), isTrue);
    expect(File(movedPath).readAsStringSync(), 'new-bytes');
  });

  test('formatAppDownloadLabel maps Zangetsu fallback strings to Kuro', () {
    expect(formatAppDownloadLabel('Downloads › Zangetsu'), 'Downloads › Kuro');
    expect(
      formatAppDownloadLabel('Saved to Downloads › Zangetsu'),
      'Saved to Downloads › Kuro',
    );
    expect(formatAppDownloadLabel('ダウンロード › 斬月'), 'ダウンロード › Kuro');
  });
}
