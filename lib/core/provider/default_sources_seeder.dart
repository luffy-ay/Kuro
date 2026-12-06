import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:hive/hive.dart';

import '../app_config.dart';
import '../profiles/profile_sources.dart';
import 'provider_registry.dart';
import 'provider_repo_registry.dart';

/// Seeds and installs the default Zangetsu JS provider repository on first run
/// so users can stream immediately without hunting for and pasting a repo URL.
///
/// Runs asynchronously off the boot critical path and persists [seededPrefKey]
/// once at least one source is installed (or already tracked from the default
/// repo), so subsequent user choices (uninstalling sources or removing the repo)
/// are always respected.
class DefaultSourcesSeeder {
  DefaultSourcesSeeder({
    required ProviderReposRegistry repos,
    required ProviderRegistry registry,
    Box? prefsBox,
    ProfileSources? profiles,
    bool Function()? includeNsfw,
    String repoUrl = kDefaultZangetsuRepoUrl,
    Set<String> defaultSourceIds = const {},
    bool enabled = kAutoSeedDefaultSources,
    Duration perSourceTimeout = const Duration(seconds: 12),
    void Function()? onSeeded,
  }) : _repos = repos,
       _registry = registry,
       _prefsBox = prefsBox,
       _profiles = profiles,
       _includeNsfw = includeNsfw ?? (() => false),
       _repoUrl = repoUrl.trim(),
       _defaultSourceIds = defaultSourceIds,
       _enabled = enabled,
       _perSourceTimeout = perSourceTimeout,
       _onSeeded = onSeeded;

  /// Hive key inside `app_prefs` recording whether initial default-repo
  /// seeding has already completed at least once on this install.
  static const String seededPrefKey = 'default_sources_seeded';

  /// Hive key recording whether the user opted in to installing every
  /// non-NSFW source from the default repositories.
  static const String installAllPrefKey = 'install_all_default_sources';

  final ProviderReposRegistry _repos;
  final ProviderRegistry _registry;
  final Box? _prefsBox;
  final ProfileSources? _profiles;
  final bool Function() _includeNsfw;
  final String _repoUrl;
  final Set<String> _defaultSourceIds;
  final bool _enabled;
  final Duration _perSourceTimeout;
  final void Function()? _onSeeded;

  Future<bool>? _inFlight;

  bool get isConfigured => _repoUrl.isNotEmpty;
  bool get isSeeded => _prefsBox?.get(seededPrefKey) == true;
  bool get installAllEnabled => _prefsBox?.get(installAllPrefKey) == true;

  /// Ensures the default repository is fetched and its selected (or all, when
  /// [installAll] or [installAllEnabled] is true) non-NSFW sources are
  /// installed. Safe to invoke multiple times concurrently — deduplicates via
  /// [_inFlight]. Returns `true` when new sources were installed or a cached
  /// default catalog was reconciled.
  ///
  /// When [force] is `true` (e.g., an explicit UI "Sync default sources" tap),
  /// bypasses both the [enabled] build flag and [isSeeded] so users can restore
  /// the default catalog on demand. Never throws.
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
    if (_repoUrl.isEmpty) return false;
    if (!force && (!_enabled || isSeeded)) return false;

    final installedBefore = _registry.getAllInstalled();
    final nonBundledCount = installedBefore.where((e) => !e.isBundled).length;
    if (!force && _repos.has(_repoUrl) && nonBundledCount > 0) {
      await _markSeeded();
      return false;
    }

    final claim = !(_profiles?.isLocked ?? false);
    final ProviderRepo repo;
    try {
      repo = await _repos.fetchAndCache(_repoUrl, claim: claim);
    } catch (e) {
      debugPrint('[default-sources] manifest fetch skipped: $e');
      return false;
    }

    final allowNsfw = _includeNsfw();
    final filterByAllowlist = !installAll && _defaultSourceIds.isNotEmpty;
    final bundledById = <String, ProviderRegistryEntry>{
      for (final e in installedBefore)
        if (e.isBundled) e.name: e,
    };

    var installedCount = 0;
    var alreadyPresentCount = 0;
    for (final source in repo.sources) {
      if (source.nsfw && !allowNsfw) continue;
      if (filterByAllowlist && !_defaultSourceIds.contains(source.id)) continue;
      final key = ProviderRegistry.providerKey(repo.url, source.id);
      final bundledEntry = bundledById[source.id];
      if (_registry.isInstalledOnDevice(key)) {
        alreadyPresentCount++;
        if (bundledEntry != null) {
          await _registry.removeBundled(source.id);
        }
        continue;
      }

      try {
        await _registry
            .install(
              sourceId: source.id,
              fileUrl: _repos.resolveFileUrl(repo, source),
              logoUrl: ProviderReposRegistry.resolveLogoUrl(repo, source) ?? '',
              repoUrl: repo.url,
              displayName: source.name,
              version: source.version,
              force: true,
              claim: claim,
            )
            .timeout(_perSourceTimeout);
        installedCount++;
        if (bundledEntry != null) {
          if (!bundledEntry.enabled && claim) {
            await _registry.setEnabled(key, false);
          }
          await _registry.removeBundled(source.id);
        }
      } catch (e) {
        debugPrint('[default-sources] failed to install ${source.id}: $e');
      }
    }

    if (installedCount == 0 && alreadyPresentCount == 0) {
      return false;
    }

    await _markSeeded();
    if (installedCount > 0) {
      debugPrint(
        '[default-sources] installed $installedCount default source(s) from ${repo.displayName}',
      );
      try {
        _onSeeded?.call();
      } catch (e) {
        debugPrint('[default-sources] onSeeded hook failed: $e');
      }
    }
    return installedCount > 0 || alreadyPresentCount > 0;
  }

  Future<void> _markSeeded() async {
    try {
      await _prefsBox?.put(seededPrefKey, true);
    } catch (e) {
      debugPrint('[default-sources] could not persist seeded flag: $e');
    }
  }
}
