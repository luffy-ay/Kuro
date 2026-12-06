import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/update/update_service.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.routes);
  final Map<String, Object> routes;
  final List<String> asked = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final url = options.uri.toString();
    asked.add(url);
    for (final entry in routes.entries) {
      if (!url.startsWith(entry.key)) continue;
      final value = entry.value;
      if (value is int) return ResponseBody.fromString('{}', value);
      return ResponseBody.fromString(
        jsonEncode(value),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<File> _writeZip(
  Directory dir,
  String name,
  Map<String, List<int>> entries,
) async {
  final archive = Archive();
  for (final e in entries.entries) {
    archive.addFile(ArchiveFile(e.key, e.value.length, e.value));
  }
  final bytes = ZipEncoder().encode(archive);
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('windows_update_test');
    Hive.init(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('placeholder Windows repo stays disabled and makes no requests', () async {
    final adapter = _FakeAdapter({});
    final svc = UpdateService(
      dio: Dio()..httpClientAdapter = adapter,
      isWindows: true,
      windowsRepo: 'OWNER/Kuro',
      currentVersionOverride: () async => '2.3.7',
    );

    expect(svc.hasConfiguredUpdateSource, isFalse);
    expect(await svc.checkForUpdate(), isNull);
    expect(adapter.asked, isEmpty);
  });

  test('detects newer stable Windows release from configured GitHub repo', () async {
    final adapter = _FakeAdapter({
      'https://api.github.com/repos/example/Kuro/releases/latest': {
        'tag_name': 'v2.4.0',
        'prerelease': false,
        'body': '## Windows fixes\n- Self updater',
        'assets': [
          {
            'name': 'kuro-windows-x64.zip',
            'size': 424242,
            'browser_download_url':
                'https://github.com/example/Kuro/releases/download/v2.4.0/kuro-windows-x64.zip',
          },
          {
            'name': 'zangetsu-2.4.0-universal.apk',
            'size': 999999,
            'browser_download_url':
                'https://github.com/example/Kuro/releases/download/v2.4.0/zangetsu-2.4.0-universal.apk',
          },
        ],
      },
    });
    final svc = UpdateService(
      dio: Dio()..httpClientAdapter = adapter,
      isWindows: true,
      windowsRepo: 'example/Kuro',
      currentVersionOverride: () async => '2.3.7',
    );

    expect(svc.hasConfiguredUpdateSource, isTrue);
    final info = await svc.checkForUpdate();
    expect(info, isNotNull);
    expect(info!.version, '2.4.0');
    expect(info.assetName, 'kuro-windows-x64.zip');
    expect(info.apkSize, 424242);
    expect(info.isPrerelease, isFalse);
    expect(adapter.asked, [
      'https://api.github.com/repos/example/Kuro/releases/latest',
    ]);
  });

  test('returns null when installed version is up to date', () async {
    final adapter = _FakeAdapter({
      'https://api.github.com/repos/example/Kuro/releases/latest': {
        'tag_name': 'v2.3.7',
        'assets': [
          {
            'name': 'kuro-windows-x64.zip',
            'size': 100,
            'browser_download_url': 'https://example.invalid/kuro-windows-x64.zip',
          },
        ],
      },
    });
    final svc = UpdateService(
      dio: Dio()..httpClientAdapter = adapter,
      isWindows: true,
      windowsRepo: 'example/Kuro',
      currentVersionOverride: () async => '2.3.7',
    );

    expect(await svc.checkForUpdate(), isNull);
  });

  test('beta opt-in queries releases list and picks newest pre-release', () async {
    final adapter = _FakeAdapter({
      'https://api.github.com/repos/example/Kuro/releases?per_page=10': [
        {
          'tag_name': 'v2.4.0-beta2',
          'prerelease': true,
          'draft': false,
          'assets': [
            {
              'name': 'kuro-windows-x64.zip',
              'size': 555,
              'browser_download_url': 'https://example.invalid/beta2.zip',
            },
          ],
        },
        {
          'tag_name': 'v2.3.7',
          'prerelease': false,
          'draft': false,
          'assets': [
            {
              'name': 'kuro-windows-x64.zip',
              'size': 444,
              'browser_download_url': 'https://example.invalid/stable.zip',
            },
          ],
        },
      ],
    });
    final svc = UpdateService(
      dio: Dio()..httpClientAdapter = adapter,
      isWindows: true,
      windowsRepo: 'example/Kuro',
      currentVersionOverride: () async => '2.3.7',
    );
    await svc.setBetaOptIn(true);

    final info = await svc.checkForUpdate();
    expect(info, isNotNull);
    expect(info!.version, '2.4.0-beta2');
    expect(info.isPrerelease, isTrue);
  });

  test('pickWindowsAsset prefers installer over zip and ignores non-Windows', () {
    final svc = UpdateService(isWindows: true, windowsRepo: 'example/Kuro');
    final picked = svc.pickWindowsAsset([
      {
        'name': 'kuro-macos.zip',
        'size': 10,
        'browser_download_url': 'https://example.invalid/mac.zip',
      },
      {
        'name': 'kuro-windows-x64.zip',
        'size': 200,
        'browser_download_url': 'https://example.invalid/win.zip',
      },
      {
        'name': 'kuro-setup-x64.exe',
        'size': 300,
        'browser_download_url': 'https://example.invalid/setup.exe',
      },
    ]);
    expect(picked?.$1, 'kuro-setup-x64.exe');
    expect(picked?.$3, 300);
  });

  test('stageWindowsZipUpdate extracts flat and nested zips safely', () async {
    final flatZip = await _writeZip(tempDir, 'flat.zip', {
      'kuro.exe': [1, 2, 3],
      'data/app.txt': utf8.encode('hello'),
    });
    final stage1 = Directory('${tempDir.path}${Platform.pathSeparator}stage1');
    final root1 = await UpdateService.stageWindowsZipUpdate(flatZip, stage1);
    expect(root1.path, stage1.path);
    expect(
      File('${root1.path}${Platform.pathSeparator}kuro.exe').existsSync(),
      isTrue,
    );
    expect(
      File('${root1.path}${Platform.pathSeparator}data${Platform.pathSeparator}app.txt')
          .readAsStringSync(),
      'hello',
    );

    final nestedZip = await _writeZip(tempDir, 'nested.zip', {
      'Release/kuro.exe': [4, 5],
      'Release/flutter_windows.dll': [6, 7],
    });
    final stage2 = Directory('${tempDir.path}${Platform.pathSeparator}stage2');
    final root2 = await UpdateService.stageWindowsZipUpdate(nestedZip, stage2);
    expect(
      File('${root2.path}${Platform.pathSeparator}kuro.exe').existsSync(),
      isTrue,
    );
    expect(
      File('${root2.path}${Platform.pathSeparator}flutter_windows.dll')
          .existsSync(),
      isTrue,
    );
  });

  test('stageWindowsZipUpdate rejects Zip-Slip and missing executables', () async {
    final traversalZip = await _writeZip(tempDir, 'evil.zip', {
      '../escaped.txt': [1, 2, 3],
      'kuro.exe': [1],
    });
    await expectLater(
      UpdateService.stageWindowsZipUpdate(
        traversalZip,
        Directory('${tempDir.path}${Platform.pathSeparator}stage_evil'),
      ),
      throwsA(isA<FileSystemException>()),
    );

    final noExeZip = await _writeZip(tempDir, 'empty.zip', {
      'readme.txt': utf8.encode('no binary'),
    });
    await expectLater(
      UpdateService.stageWindowsZipUpdate(
        noExeZip,
        Directory('${tempDir.path}${Platform.pathSeparator}stage_noexe'),
      ),
      throwsA(isA<FileSystemException>()),
    );
  });
}
