import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:hive/hive.dart';
import 'package:zangetsu_source_bridge/zangetsu_source_bridge.dart';

import '../app_config.dart';
import '../hive/safe_box.dart';
import '../lnreader/lnreader_extension_service.dart';
import '../lnreader/lnreader_manager.dart';
import '../mangayomi/mangayomi_manager.dart';
import '../profiles/profile_sources.dart';
import '../stremio/stremio_manager.dart';
import 'default_sources_seeder.dart';

/// Silently seeds default Mangayomi, LNReader, and Stremio sources on first
/// launch off the boot critical path.
///
/// By default only curated IDs ([defaultMangayomiIds], [defaultLnReaderIds])
/// plus [stremioAddonUrls] are installed. Passing `installAll: true` (or
/// enabling [DefaultSourcesSeeder.installAllPrefKey] in Source Settings)
/// installs every non-NSFW source from the seeded Mangayomi and LNReader repos.
class EcosystemSourcesSeeder {
  EcosystemSourcesSeeder({
    MangayomiManager? mangayomi,
    LnReaderManager? lnreader,
    StremioManager? stremio,
    Box? prefsBox,
    ProfileSources? profiles,
    bool Function()? includeNsfw,
    List<String> mangayomiRepoUrls = kDefaultMangayomiRepoUrls,
    Set<int> defaultMangayomiIds = kDefaultMangayomiSourceIds,
    String lnReaderRepoUrl = kDefaultLnReaderRepoUrl,
    Set<String> defaultLnReaderIds = kDefaultLnReaderPluginIds,
    List<String> stremioAddonUrls = kDefaultStremioAddonUrls,
    bool enabled = kAutoSeedDefaultSources,
    Duration perRepoTimeout = const Duration(seconds: 15),
    Duration perSourceTimeout = const Duration(seconds: 12),
    void Function()? onSeeded,
  }) : _mangayomi = mangayomi,
       _lnreader = lnreader,
       _stremio = stremio,
       _prefsBox = prefsBox,
       _profiles = profiles,
       _includeNsfw = includeNsfw ?? (() => false),
       _mangayomiRepoUrls = [
         for (final u in mangayomiRepoUrls)
           if (u.trim().isNotEmpty) u.trim(),
       ],
       _defaultMangayomiIds = defaultMangayomiIds,
       _lnReaderRepoUrl = lnReaderRepoUrl.trim(),
       _defaultLnReaderIds = defaultLnReaderIds,
       _stremioAddonUrls = [
         for (final u in stremioAddonUrls)
           if (u.trim().isNotEmpty) u.trim(),
       ],
       _enabled = enabled,
       _perRepoTimeout = perRepoTimeout,
       _perSourceTimeout = perSourceTimeout,
       _onSeeded = onSeeded;

  static const String mangayomiSeededPrefKey =
      'mangayomi_default_sources_seeded';
  static const String lnReaderSeededPrefKey = 'lnreader_default_sources_seeded';
  static const String stremioSeededPrefKey = 'stremio_default_addons_seeded';
  static const String _lnrReposBoxName = 'lnreader_repos';

  final MangayomiManager? _mangayomi;
  final LnReaderManager? _lnreader;
  final StremioManager? _stremio;
  final Box? _prefsBox;
  final ProfileSources? _profiles;
  final bool Function() _includeNsfw;
  final List<String> _mangayomiRepoUrls;
  final Set<int> _defaultMangayomiIds;
  final String _lnReaderRepoUrl;
  final Set<String> _defaultLnReaderIds;
  final List<String> _stremioAddonUrls;
  final bool _enabled;
  final Duration _perRepoTimeout;
  final Duration _perSourceTimeout;
  final void Function()? _onSeeded;

  Future<bool>? _inFlight;

  bool get installAllEnabled =>
      _prefsBox?.get(DefaultSourcesSeeder.installAllPrefKey) == true;

  bool _isSeeded(String key) => _prefsBox?.get(key) == true;

  /// Seeds Mangayomi, LNReader, and Stremio in parallel. Safe to invoke
  /// concurrently; deduplicates via [_inFlight] and never throws.
  Future<bool> seedIfNeeded({bool force = false, bool? installAll}) {
    final running = _inFlight;
    if (running != null) return running;
    final op = _runSeed(
      force: force,
      installAll: installAll ?? installAllEnabled,
    ).whenComplete(() {
      _inFlight = null;
    });
    _inFlight = op;
    return op;
  }

  Future<bool> _runSeed({required bool force, required bool installAll}) async {
    if (!force && !_enabled) return false;
    if (_profiles?.isLocked ?? false) return false;

    final results = await Future.wait<bool>([
      _seedMangayomi(force: force, installAll: installAll),
      _seedLnReader(force: force, installAll: installAll),
      _seedStremio(force: force),
    ]);
    final anyChanged = results.any((changed) => changed);
    if (anyChanged) {
      try {
        _onSeeded?.call();
      } catch (e) {
        debugPrint('[ecosystem-sources] onSeeded hook failed: $e');
      }
    }
    return anyChanged;
  }

  Future<bool> _seedMangayomi({
    required bool force,
    required bool installAll,
  }) async {
    final manager = _mangayomi;
    if (manager == null || _mangayomiRepoUrls.isEmpty) return false;
    if (!force && _isSeeded(mangayomiSeededPrefKey)) return false;

    try {
      await manager.init();
    } catch (e) {
      debugPrint('[ecosystem-sources] mangayomi init failed: $e');
      return false;
    }

    final allowNsfw = _includeNsfw();
    final filterByAllowlist = !installAll && _defaultMangayomiIds.isNotEmpty;
    final installedKeys = {for (final item in manager.installed) item.source.key};

    var installedCount = 0;
    var alreadyPresentCount = 0;

    for (final rawUrl in _mangayomiRepoUrls) {
      final Uri uri;
      try {
        uri = Uri.parse(rawUrl);
      } catch (_) {
        continue;
      }

      final List<MangayomiSource> catalog;
      try {
        catalog = manager.repositories.contains(uri)
            ? await manager.refreshRepository(uri).timeout(_perRepoTimeout)
            : await manager.addRepository(uri).timeout(_perRepoTimeout);
      } catch (e) {
        debugPrint('[ecosystem-sources] mangayomi repo failed ($rawUrl): $e');
        continue;
      }

      final toInstall = <MangayomiSource>[];
      for (final source in catalog) {
        if (source.isNsfw && !allowNsfw) continue;
        if (filterByAllowlist && !_defaultMangayomiIds.contains(source.id)) {
          continue;
        }
        if (installedKeys.contains(source.key)) {
          alreadyPresentCount++;
          continue;
        }
        toInstall.add(source);
      }

      final added = await _installBatched<MangayomiSource>(
        toInstall,
        (source) async {
          await manager.install(source).timeout(_perSourceTimeout);
          installedKeys.add(source.key);
        },
        label: 'mangayomi',
        nameOf: (s) => '${s.name} (${s.id})',
        batchSize: 1,
      );
      installedCount += added;
    }

    if (installedCount == 0 && alreadyPresentCount == 0) return false;
    await _markSeeded(mangayomiSeededPrefKey);
    if (installedCount > 0) {
      debugPrint('[ecosystem-sources] installed $installedCount Mangayomi source(s)');
    }
    return installedCount > 0;
  }

  Future<bool> _seedLnReader({
    required bool force,
    required bool installAll,
  }) async {
    final manager = _lnreader;
    if (manager == null || _lnReaderRepoUrl.isEmpty) return false;
    if (!force && _isSeeded(lnReaderSeededPrefKey)) return false;

    try {
      await manager.init();
      if (!Hive.isBoxOpen(_lnrReposBoxName)) {
        await openBoxSafely<String>(_lnrReposBoxName);
      }
      final box = Hive.box<String>(_lnrReposBoxName);
      final existed = box.values.contains(_lnReaderRepoUrl);
      if (!existed) {
        await box.add(_lnReaderRepoUrl);
      }
      await _profiles?.addOwner(
        ProfileSources.nsLnrRepo,
        _lnReaderRepoUrl,
        alreadyOnDevice: existed,
      );
    } catch (e) {
      debugPrint('[ecosystem-sources] lnreader repo init failed: $e');
      return false;
    }

    final List<LnReaderPluginMeta> catalog;
    try {
      catalog = await manager.service
          .fetchIndex(_lnReaderRepoUrl)
          .timeout(_perRepoTimeout);
    } catch (e) {
      debugPrint('[ecosystem-sources] lnreader manifest fetch skipped: $e');
      return false;
    }

    final filterByAllowlist = !installAll && _defaultLnReaderIds.isNotEmpty;
    final toInstall = <LnReaderPluginMeta>[];
    var alreadyPresentCount = 0;

    for (final meta in catalog) {
      if (meta.id.isEmpty) continue;
      if (filterByAllowlist && !_defaultLnReaderIds.contains(meta.id)) continue;
      if (manager.metaFor(meta.id) != null) {
        alreadyPresentCount++;
        continue;
      }
      toInstall.add(meta);
    }

    final installedCount = await _installBatched<LnReaderPluginMeta>(
      toInstall,
      (meta) => manager.install(meta).timeout(_perSourceTimeout),
      label: 'lnreader',
      nameOf: (m) => m.id,
    );

    if (installedCount == 0 && alreadyPresentCount == 0) return false;
    await _markSeeded(lnReaderSeededPrefKey);
    if (installedCount > 0) {
      debugPrint('[ecosystem-sources] installed $installedCount LNReader plugin(s)');
    }
    return installedCount > 0;
  }

  Future<bool> _seedStremio({required bool force}) async {
    final manager = _stremio;
    if (manager == null || _stremioAddonUrls.isEmpty) return false;
    if (!force && _isSeeded(stremioSeededPrefKey)) return false;

    try {
      await manager.init();
    } catch (e) {
      debugPrint('[ecosystem-sources] stremio init failed: $e');
      return false;
    }

    var installedCount = 0;
    var alreadyPresentCount = 0;
    for (final url in _stremioAddonUrls) {
      try {
        await manager.install(url).timeout(_perRepoTimeout);
        installedCount++;
      } on StremioInstallException catch (e) {
        if (e.message == 'addon is already installed') {
          alreadyPresentCount++;
        } else {
          debugPrint('[ecosystem-sources] stremio skip ($url): ${e.message}');
        }
      } catch (e) {
        debugPrint('[ecosystem-sources] stremio install failed ($url): $e');
      }
    }

    if (installedCount == 0 && alreadyPresentCount == 0) return false;
    await _markSeeded(stremioSeededPrefKey);
    if (installedCount > 0) {
      debugPrint('[ecosystem-sources] installed $installedCount Stremio addon(s)');
    }
    return installedCount > 0;
  }

  Future<int> _installBatched<T>(
    List<T> items,
    Future<void> Function(T item) installOne, {
    required String label,
    required String Function(T item) nameOf,
    int batchSize = 6,
  }) async {
    var count = 0;
    for (var i = 0; i < items.length; i += batchSize) {
      final chunk = items.sublist(
        i,
        i + batchSize > items.length ? items.length : i + batchSize,
      );
      await Future.wait(
        chunk.map((item) async {
          try {
            await installOne(item);
            count++;
          } catch (e) {
            debugPrint('[$label] failed to install ${nameOf(item)}: $e');
          }
        }),
      );
    }
    return count;
  }

  Future<void> _markSeeded(String key) async {
    try {
      await _prefsBox?.put(key, true);
    } catch (e) {
      debugPrint('[ecosystem-sources] could not persist $key: $e');
    }
  }
}
