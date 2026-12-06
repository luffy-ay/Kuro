import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:hive/hive.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:watch_app/core/hive/safe_box.dart';

import '../app_config.dart';

/// A newer release found on GitHub (or the Codeberg backup).
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.notes,
    required this.apkUrl,
    required this.assetName,
    required this.apkSize,
    this.isPrerelease = false,
  });

  /// Normalised version, e.g. "1.3.0".
  final String version;

  /// Release notes (the GitHub release body).
  final String notes;

  /// Direct download URL of the chosen .apk asset.
  final String apkUrl;

  /// File name of the chosen asset (shown while downloading).
  final String assetName;

  /// Expected byte size of the asset (from the GitHub API), used to verify the
  /// download completed intact. 0 when unknown.
  final int apkSize;

  /// True when the chosen release is a GitHub pre-release (beta).
  final bool isPrerelease;
}

/// In-app updater: checks the public GitHub Releases of the app repo, compares
/// the latest tag to the running build, downloads the matching package (`.apk`
/// on Android, `.exe`/`.msi` installer or portable `.zip` on Windows), and
/// triggers installation. The repo is public, so no token is needed.
class UpdateService {
  static const String _repo = 'Spyou/Zangetsu';
  // GitHub first, Codeberg as a backup if GitHub is unreachable. Both return
  // the same release JSON shape (Forgejo mirrors GitHub's API).
  static const List<String> _latestUrls = [
    'https://api.github.com/repos/$_repo/releases/latest',
    'https://codeberg.org/api/v1/repos/VIP-Potato/Zangetsu/releases/latest',
  ];
  static const List<String> _releasesUrls = [
    'https://api.github.com/repos/$_repo/releases?per_page=10',
    'https://codeberg.org/api/v1/repos/VIP-Potato/Zangetsu/releases?limit=10',
  ];
  static const String _boxName = 'updates';
  static const String _skipKey = 'skippedVersion';
  static const String _betaKey = 'betaOptIn';

  UpdateService({
    Dio? dio,
    bool? isWindows,
    String? windowsRepo,
    Future<String> Function()? currentVersionOverride,
    void Function(int code)? onExit,
  }) : _dio = dio ?? Dio(),
       _isWindows = isWindows ?? Platform.isWindows,
       _windowsRepo = (windowsRepo ?? kWindowsUpdateRepo).trim(),
       _currentVersionOverride = currentVersionOverride,
       _onExit = onExit ?? exit;

  final Dio _dio;
  final bool _isWindows;
  final String _windowsRepo;
  final Future<String> Function()? _currentVersionOverride;
  final void Function(int code) _onExit;

  bool get hasConfiguredUpdateSource =>
      !_isWindows ||
      (_windowsRepo.isNotEmpty &&
          _windowsRepo != 'OWNER/Kuro' &&
          _windowsRepo.contains('/'));

  List<String> get _activeLatestUrls => _isWindows
      ? ['https://api.github.com/repos/$_windowsRepo/releases/latest']
      : _latestUrls;

  List<String> get _activeReleasesUrls => _isWindows
      ? ['https://api.github.com/repos/$_windowsRepo/releases?per_page=10']
      : _releasesUrls;

  /// Query GitHub for the latest release. Returns an [UpdateInfo] when it is
  /// newer than the installed version (and, when [respectSkip] is true, not the
  /// version the user chose to skip). Returns null on no-update or any error —
  /// callers must treat null as "nothing to do" (never throws).
  Future<UpdateInfo?> checkForUpdate({bool respectSkip = false}) async {
    if (!hasConfiguredUpdateSource) return null;
    try {
      final beta = await betaOptIn();
      final release = beta
          ? await _newestBetaRelease()
          : await _latestStableRelease();
      if (release == null) return null;

      final rawTag = ((release['tag_name'] as String?) ?? '').trim();
      if (rawTag.isEmpty) return null;
      final version = rawTag.startsWith('v') ? rawTag.substring(1) : rawTag;

      final installed = await currentVersion();
      if (installed.isEmpty || compareVersions(version, installed) <= 0) {
        return null;
      }
      if (respectSkip && await _skippedVersion() == version) return null;

      final assets = (release['assets'] as List?) ?? const [];
      final asset = _isWindows
          ? pickWindowsAsset(assets)
          : pickApk(assets, await _deviceAbis());
      if (asset == null) return null;

      return UpdateInfo(
        version: version,
        notes: ((release['body'] as String?) ?? '').trim(),
        apkUrl: asset.$2,
        assetName: asset.$1,
        apkSize: asset.$3,
        isPrerelease: release['prerelease'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  /// GET the first URL that answers; later ones are only tried if it throws.
  @visibleForTesting
  Future<T?> getFirst<T>(List<String> urls) async {
    Object? last;
    for (final url in urls) {
      try {
        final res = await _dio.get<T>(
          url,
          options: Options(
            headers: const {'Accept': 'application/vnd.github+json'},
            receiveTimeout: const Duration(seconds: 12),
            sendTimeout: const Duration(seconds: 12),
          ),
        );
        return res.data;
      } catch (e) {
        last = e;
      }
    }
    throw last!;
  }

  /// Latest **stable** release — GitHub's /releases/latest excludes
  /// pre-releases, so this is the toggle-off behaviour (unchanged from before).
  Future<Map<String, dynamic>?> _latestStableRelease() async {
    return getFirst<Map<String, dynamic>>(_activeLatestUrls);
  }

  /// Newest release **including pre-releases** — the toggle-on behaviour.
  /// Scans the recent releases list and returns the highest version by
  /// [compareVersions]; skips drafts.
  Future<Map<String, dynamic>?> _newestBetaRelease() async {
    final list = await getFirst<List<dynamic>>(_activeReleasesUrls);
    if (list == null || list.isEmpty) return null;
    Map<String, dynamic>? best;
    var bestVer = '';
    for (final item in list) {
      if (item is! Map) continue;
      final m = item.cast<String, dynamic>();
      if (m['draft'] == true) continue;
      final tag = ((m['tag_name'] as String?) ?? '').trim();
      if (tag.isEmpty) continue;
      final v = tag.startsWith('v') ? tag.substring(1) : tag;
      if (best == null || compareVersions(v, bestVer) > 0) {
        best = m;
        bestVer = v;
      }
    }
    return best;
  }

  /// The installed version string (e.g. "1.2.0"), for display.
  Future<String> currentVersion() async {
    try {
      final override = _currentVersionOverride;
      if (override != null) return await override();
      return (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      return '';
    }
  }

  /// Download the release package for the active platform.
  ///
  /// Delegates `.apk` downloads to [downloadApk] so existing tests and Android
  /// overrides continue to work unchanged.
  Future<File> downloadUpdate(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) {
    final lower = info.assetName.toLowerCase();
    if (lower.isEmpty || lower.endsWith('.apk')) {
      return downloadApk(
        info.apkUrl,
        expectedSize: info.apkSize,
        onProgress: onProgress,
      );
    }
    final fallbackName = _isWindows ? 'kuro-update.zip' : 'zangetsu-update.apk';
    final name = info.assetName.trim().isEmpty ? fallbackName : info.assetName;
    return _downloadToTempFile(
      info.apkUrl,
      fileName: name,
      expectedSize: info.apkSize,
      onProgress: onProgress,
    );
  }

  /// Download the APK to the cache dir, reporting 0..1 progress. Throws on
  /// failure so the dialog can surface an error.
  Future<File> downloadApk(
    String url, {
    int expectedSize = 0,
    void Function(double progress)? onProgress,
  }) => _downloadToTempFile(
    url,
    fileName: 'zangetsu-update.apk',
    expectedSize: expectedSize,
    onProgress: onProgress,
  );

  Future<File> _downloadToTempFile(
    String url, {
    required String fileName,
    int expectedSize = 0,
    void Function(double progress)? onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '${dir.path}${Platform.pathSeparator}$safeName';
    final file = File(path);
    if (await file.exists()) await file.delete(); // drop any stale partial
    await _dio.download(
      url,
      path,
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress?.call(received / total);
      },
    );
    // Integrity guard: a truncated/corrupt download would otherwise be handed to
    // the installer and rejected as corrupt. Fail loudly so the user retries.
    if (expectedSize > 0) {
      final actual = await file.length();
      if (actual != expectedSize) {
        await file.delete();
        throw Exception(
          'Download incomplete ($actual/$expectedSize bytes) — please retry.',
        );
      }
    }
    return file;
  }

  /// Install a downloaded release package (APK on Android, `.exe`/`.msi` or
  /// self-updating portable `.zip` on Windows).
  Future<bool> installUpdate(File packageFile) async {
    if (_isWindows && !packageFile.path.toLowerCase().endsWith('.apk')) {
      return _installWindowsPackage(packageFile);
    }
    return installApk(packageFile);
  }

  /// Hand the APK to the system installer. Requests the "install unknown apps"
  /// permission first. Returns false if the permission was denied or the
  /// installer couldn't be launched.
  Future<bool> installApk(File apk) async {
    if (Platform.isAndroid) {
      final status = await Permission.requestInstallPackages.request();
      if (!status.isGranted) return false;
    }
    final res = await OpenFilex.open(
      apk.path,
      type: 'application/vnd.android.package-archive',
    );
    return res.type == ResultType.done;
  }

  Future<bool> _installWindowsPackage(File packageFile) async {
    final lower = packageFile.path.toLowerCase();
    try {
      if (lower.endsWith('.msi')) {
        await Process.start('msiexec', [
          '/i',
          packageFile.path,
        ], mode: ProcessStartMode.detached);
        _scheduleAppExit();
        return true;
      }
      if (lower.endsWith('.exe')) {
        await Process.start(
          packageFile.path,
          const [],
          mode: ProcessStartMode.detached,
        );
        _scheduleAppExit();
        return true;
      }
      if (!lower.endsWith('.zip')) return false;

      final currentExe = File(Platform.resolvedExecutable);
      final targetDir = currentExe.parent;
      final currentExeName = currentExe.path.split(RegExp(r'[/\\]')).last;
      final candidateExes = <String>{
        currentExeName,
        'kuro.exe',
        'watch_app.exe',
      }.toList();

      final tempDir = await getTemporaryDirectory();
      final stagingDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}kuro_update_staged',
      );
      final payloadRoot = await Isolate.run(
        () => stageWindowsZipUpdate(
          packageFile,
          stagingDir,
          candidateExeNames: candidateExes,
        ),
      );
      final relaunchExeName = await _resolveStagedExeName(
        payloadRoot,
        candidateExes,
      );
      if (relaunchExeName == null) return false;

      final relaunchPath =
          '${targetDir.path}${Platform.pathSeparator}$relaunchExeName';
      final scriptFile = File(
        '${tempDir.path}${Platform.pathSeparator}kuro_apply_update.ps1',
      );
      await scriptFile.writeAsString(_windowsUpdaterScript, flush: true);

      final scriptArgs = [
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-WindowStyle',
        'Hidden',
        '-File',
        scriptFile.path,
        '-AppPid',
        '$pid',
        '-SourceDir',
        payloadRoot.path,
        '-TargetDir',
        targetDir.path,
        '-ExePath',
        relaunchPath,
      ];

      if (await _isDirectoryWritable(targetDir)) {
        await Process.start(
          'powershell.exe',
          scriptArgs,
          mode: ProcessStartMode.detached,
        );
      } else {
        final quotedArgs = scriptArgs.map(_psQuote).join(', ');
        await Process.start('powershell.exe', [
          '-NoProfile',
          '-ExecutionPolicy',
          'Bypass',
          '-WindowStyle',
          'Hidden',
          '-Command',
          'Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden '
              '-ArgumentList @($quotedArgs)',
        ], mode: ProcessStartMode.detached);
      }
      _scheduleAppExit();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _scheduleAppExit() {
    Future<void>.delayed(
      const Duration(milliseconds: 250),
      () => _onExit(0),
    );
  }

  static String _psQuote(String value) =>
      "'${value.replaceAll("'", "''")}'";

  static const String _windowsUpdaterScript = r'''
param(
  [int]$AppPid,
  [string]$SourceDir,
  [string]$TargetDir,
  [string]$ExePath
)
$deadline = (Get-Date).AddSeconds(30)
while ((Get-Date) -lt $deadline) {
  if (-not (Get-Process -Id $AppPid -ErrorAction SilentlyContinue)) { break }
  Start-Sleep -Milliseconds 200
}
$robocopy = Get-Command robocopy.exe -ErrorAction SilentlyContinue
if ($robocopy) {
  & robocopy $SourceDir $TargetDir /E /IS /IT /R:8 /W:1 | Out-Null
} else {
  Copy-Item -Path (Join-Path $SourceDir '*') -Destination $TargetDir -Recurse -Force
}
if (Test-Path $ExePath) {
  Start-Process -FilePath $ExePath -WorkingDirectory $TargetDir
}
Remove-Item -Path $SourceDir -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path $PSCommandPath -Force -ErrorAction SilentlyContinue
''';

  static Future<bool> _isDirectoryWritable(Directory dir) async {
    final probe = File(
      '${dir.path}${Platform.pathSeparator}.kuro_write_probe_$pid',
    );
    try {
      await probe.writeAsString('ok', flush: true);
      await probe.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Extracts a portable Windows release zip into [stagingDir], guards against
  /// Zip-Slip paths, unwraps a single wrapper directory if present, and
  /// verifies an expected executable exists inside.
  @visibleForTesting
  static Future<Directory> stageWindowsZipUpdate(
    File zipFile,
    Directory stagingDir, {
    List<String> candidateExeNames = const ['kuro.exe'],
  }) async {
    if (await stagingDir.exists()) {
      await stagingDir.delete(recursive: true);
    }
    await stagingDir.create(recursive: true);

    final rootPath = _normalizeDirPath(stagingDir.absolute.path);
    final input = InputFileStream(zipFile.path);
    try {
      final archive = ZipDecoder().decodeStream(input);
      for (final entry in archive) {
        final rawName = entry.name.replaceAll('\\', '/');
        if (rawName.isEmpty) continue;
        final segments = rawName
            .split('/')
            .where((s) => s.isNotEmpty && s != '.')
            .toList();
        if (segments.isEmpty || segments.any((s) => s == '..')) {
          throw FileSystemException('Unsafe zip entry path', entry.name);
        }
        final targetPath =
            '${stagingDir.path}${Platform.pathSeparator}${segments.join(Platform.pathSeparator)}';
        final targetAbs = _normalizeDirPath(File(targetPath).absolute.path);
        if (!targetAbs.startsWith('$rootPath/')) {
          throw FileSystemException('Zip entry escapes staging dir', entry.name);
        }
        if (entry.isFile) {
          final outFile = File(targetPath);
          await outFile.parent.create(recursive: true);
          final out = OutputFileStream(targetPath);
          try {
            entry.writeContent(out);
          } finally {
            await out.close();
          }
        } else {
          await Directory(targetPath).create(recursive: true);
        }
      }
    } finally {
      await input.close();
    }

    var payloadRoot = stagingDir;
    for (var depth = 0; depth < 3; depth++) {
      if (await _resolveStagedExeName(payloadRoot, candidateExeNames) != null) {
        return payloadRoot;
      }
      final children = await payloadRoot.list().toList();
      final dirs = children.whereType<Directory>().toList();
      final files = children.whereType<File>().toList();
      if (files.isEmpty && dirs.length == 1) {
        payloadRoot = dirs.first;
      } else {
        break;
      }
    }
    if (await _resolveStagedExeName(payloadRoot, candidateExeNames) == null) {
      throw FileSystemException(
        'Update archive does not contain ${candidateExeNames.join(' or ')}',
        zipFile.path,
      );
    }
    return payloadRoot;
  }

  static Future<String?> _resolveStagedExeName(
    Directory root,
    List<String> candidates,
  ) async {
    final entries = await root.list().toList();
    final fileNames = <String, String>{};
    for (final entry in entries) {
      if (entry is File) {
        final name = entry.path.split(RegExp(r'[/\\]')).last;
        fileNames[name.toLowerCase()] = name;
      }
    }
    for (final candidate in candidates) {
      final match = fileNames[candidate.toLowerCase()];
      if (match != null) return match;
    }
    return null;
  }

  static String _normalizeDirPath(String path) {
    final slash = path.replaceAll('\\', '/');
    return slash.endsWith('/') ? slash.substring(0, slash.length - 1) : slash;
  }

  /// Remember a version the user chose to skip (so auto-check won't re-prompt).
  Future<void> skipVersion(String version) async {
    (await _box()).put(_skipKey, version);
  }

  Future<String?> _skippedVersion() async =>
      (await _box()).get(_skipKey) as String?;

  /// Whether the user opted into pre-release (beta) updates. Defaults to false.
  Future<bool> betaOptIn() async =>
      (await _box()).get(_betaKey, defaultValue: false) as bool;

  /// Persist the beta opt-in choice.
  Future<void> setBetaOptIn(bool value) async =>
      (await _box()).put(_betaKey, value);

  Future<Box> _box() async => Hive.isBoxOpen(_boxName)
      ? Hive.box(_boxName)
      : await openBoxSafely(_boxName);

  /// This device's supported ABIs, best-first (e.g. ["arm64-v8a","armeabi-v7a"]).
  /// Empty on non-Android or any error — callers fall back to the universal APK.
  Future<List<String>> _deviceAbis() async {
    try {
      if (!Platform.isAndroid) return const [];
      final info = await DeviceInfoPlugin().androidInfo;
      return info.supportedAbis;
    } catch (_) {
      return const [];
    }
  }

  /// Pick the asset to download. Prefer the per-ABI APK matching THIS device
  /// (in the device's own ABI-preference order) — it's ~40% smaller than the
  /// fat universal, so the download is faster and far less likely to truncate,
  /// and the smaller package installs more reliably (a partial/oversized APK is
  /// what surfaces as "package appears to be invalid"). Fall back to the
  /// universal APK, then any .apk. Returns (name, url, size) or null.
  @visibleForTesting
  (String, String, int)? pickApk(List assets, List<String> abis) {
    final apks = <(String, String, int)>[];
    for (final a in assets) {
      if (a is! Map) continue;
      final name = (a['name'] as String?) ?? '';
      final url = (a['browser_download_url'] as String?) ?? '';
      final size = (a['size'] as num?)?.toInt() ?? 0;
      if (name.toLowerCase().endsWith('.apk') && url.isNotEmpty) {
        apks.add((name, url, size));
      }
    }
    if (apks.isEmpty) return null;
    (String, String, int)? withFrag(String frag) {
      for (final x in apks) {
        if (x.$1.toLowerCase().contains(frag.toLowerCase())) return x;
      }
      return null;
    }

    for (final abi in abis) {
      final match = withFrag(abi);
      if (match != null) return match;
    }
    return withFrag('universal') ?? apks.first;
  }

  /// Pick the best Windows release asset. Prefers an installer (`.exe`/`.msi`)
  /// if attached, falling back to a Windows portable `.zip` archive (such as
  /// `kuro-windows-x64.zip`).
  @visibleForTesting
  (String, String, int)? pickWindowsAsset(List assets) {
    final installers = <(String, String, int)>[];
    final zips = <(String, String, int)>[];
    for (final a in assets) {
      if (a is! Map) continue;
      final name = ((a['name'] as String?) ?? '').trim();
      final url = ((a['browser_download_url'] as String?) ?? '').trim();
      final size = (a['size'] as num?)?.toInt() ?? 0;
      if (name.isEmpty || url.isEmpty) continue;
      final lower = name.toLowerCase();
      if (lower.endsWith('.msi') || lower.endsWith('.exe')) {
        if (!lower.contains('mac') && !lower.contains('linux')) {
          installers.add((name, url, size));
        }
      } else if (lower.endsWith('.zip') &&
          (lower.contains('win') ||
              lower.contains('x64') ||
              lower.contains('kuro'))) {
        zips.add((name, url, size));
      }
    }
    (String, String, int)? withFrag(
      List<(String, String, int)> items,
      String frag,
    ) {
      for (final x in items) {
        if (x.$1.toLowerCase().contains(frag)) return x;
      }
      return null;
    }

    if (installers.isNotEmpty) {
      return withFrag(installers, 'setup') ??
          withFrag(installers, 'installer') ??
          withFrag(installers, 'x64') ??
          withFrag(installers, 'win') ??
          installers.first;
    }
    if (zips.isNotEmpty) {
      return withFrag(zips, 'windows-x64') ??
          withFrag(zips, 'x64') ??
          withFrag(zips, 'win') ??
          zips.first;
    }
    return null;
  }

  /// Compare two version strings with semver pre-release ordering.
  /// Returns <0 if [a] < [b], 0 if equal, >0 if [a] > [b].
  /// A leading "v" is ignored. Rules: higher numeric core wins; on an equal
  /// core a final build (no "-label") outranks a pre-release ("-betaN"); two
  /// pre-releases are ordered by the label's trailing integer (beta2 > beta1).
  static int compareVersions(String a, String b) {
    final pa = _parseVersion(a);
    final pb = _parseVersion(b);
    final len = pa.core.length > pb.core.length
        ? pa.core.length
        : pb.core.length;
    for (var i = 0; i < len; i++) {
      final x = i < pa.core.length ? pa.core[i] : 0;
      final y = i < pb.core.length ? pb.core[i] : 0;
      if (x != y) return x < y ? -1 : 1;
    }
    // Cores equal → a final (pre == null) is greater than any pre-release.
    if (pa.pre == null && pb.pre == null) return 0;
    if (pa.pre == null) return 1;
    if (pb.pre == null) return -1;
    if (pa.pre != pb.pre) return pa.pre! < pb.pre! ? -1 : 1;
    return 0;
  }

  /// "v1.9.2-beta3" → (core: [1,9,2], pre: 3). No label → pre == null. A label
  /// without digits ("beta") → pre == 0.
  static ({List<int> core, int? pre}) _parseVersion(String raw) {
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    final dash = s.indexOf('-');
    final corePart = dash >= 0 ? s.substring(0, dash) : s;
    final label = dash >= 0 ? s.substring(dash + 1) : null;
    final core = corePart
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    int? pre;
    if (label != null) {
      final m = RegExp(r'(\d+)').firstMatch(label);
      pre = m != null ? int.parse(m.group(1)!) : 0;
    }
    return (core: core, pre: pre);
  }
}
