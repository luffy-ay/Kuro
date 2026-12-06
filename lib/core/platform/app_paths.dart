import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'apple_tv.dart';

/// Writable app-private directory for durable-ish files (logs, staged fonts,
/// extension payloads, …).
///
/// iOS/macOS/Android use Application Support. Physical Apple TV cannot create
/// that directory (errno 1) — only Library/Caches and tmp are writable, so we
/// store under Caches instead. The tvOS simulator allows Application Support,
/// but using Caches on all Apple TV builds keeps device behavior consistent.
Future<Directory> getWritableAppDirectory() async {
  if (isAppleTv) {
    final cache = await getApplicationCacheDirectory();
    final dir = Directory('${cache.path}/app');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }
  return getApplicationSupportDirectory();
}

/// A named subdirectory under [getWritableAppDirectory], created if missing.
Future<Directory> writableAppSubdir(String name) async {
  final root = await getWritableAppDirectory();
  final dir = Directory('${root.path}/$name');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  return dir;
}

/// True on desktop platforms where `background_downloader` / Android SAF do not apply.
bool get isDesktopPlatform => !(Platform.isAndroid || Platform.isIOS);

/// Resolves the root folder for desktop exports/downloads (`keepPrivate` -> Documents,
/// custom picked directory -> that directory, otherwise OS Downloads with Documents fallback).
Future<Directory> desktopDownloadsRoot({
  String? customLocation,
  bool keepPrivate = false,
}) async {
  if (!keepPrivate &&
      customLocation != null &&
      customLocation.isNotEmpty &&
      !customLocation.startsWith('content://')) {
    return Directory(customLocation);
  }
  if (keepPrivate) {
    return getApplicationDocumentsDirectory();
  }
  return (await getDownloadsDirectory()) ??
      await getApplicationDocumentsDirectory();
}

/// Moves [file] into [dir], falling back to copy+delete across volumes/drives.
Future<String> moveFileToDirectory(File file, Directory dir) async {
  await dir.create(recursive: true);
  final parts = file.path.split(RegExp(r'[/\\]'));
  final name = parts.lastWhere(
    (s) => s.isNotEmpty,
    orElse: () => file.uri.pathSegments.lastWhere(
      (s) => s.isNotEmpty,
      orElse: () => 'file',
    ),
  );
  final destPath = '${dir.path}${Platform.pathSeparator}$name';
  final destFile = File(destPath);
  if (await destFile.exists()) {
    await destFile.delete();
  }
  try {
    return (await file.rename(destPath)).path;
  } on FileSystemException {
    await file.copy(destPath);
    await file.delete();
    return destPath;
  }
}
