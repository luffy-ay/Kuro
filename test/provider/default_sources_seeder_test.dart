import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/profiles/profile_sources.dart';
import 'package:watch_app/core/provider/default_sources_seeder.dart';
import 'package:watch_app/core/provider/provider_downloader.dart';
import 'package:watch_app/core/provider/provider_manager.dart';
import 'package:watch_app/core/provider/provider_registry.dart';
import 'package:watch_app/core/provider/provider_repo_registry.dart';

class _FakeManager implements ProviderRuntimeLoader {
  final Set<String> loaded = {};

  @override
  JsProvider? get(String id) => null;

  @override
  Future<void> load({
    required String sourceId,
    required String jsSource,
    String originRepoUrl = '',
    String displayName = '',
  }) async {
    loaded.add(sourceId);
  }

  @override
  void setSettings(String sourceId, Map<String, dynamic> settings) {}

  @override
  void remove(String id) => loaded.remove(id);
}

class _FakeFetcher implements ProviderJsFetcher {
  final Set<String> failingIds = {};

  @override
  Future<CachedProvider> fetch({
    required String name,
    required String url,
    bool force = false,
  }) async {
    if (failingIds.contains(name)) {
      throw Exception('download failed for $name');
    }
    return CachedProvider(
      name: name,
      jsCode: '// $name',
      url: url,
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<void> remove(String name) async {}
}

class _StubRepoHttpAdapter implements HttpClientAdapter {
  bool fail = false;
  int requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    if (fail) {
      return ResponseBody.fromString('error', 503);
    }
    final payload = jsonEncode({
      'name': 'Default Zangetsu Repo',
      'description': 'Official sources',
      'sources': [
        {
          'id': 'allanime',
          'name': 'AllAnime',
          'version': '1.2.0',
          'type': 'anime',
          'lang': 'en',
          'file': 'allanime.js',
        },
        {
          'id': 'hianime',
          'name': 'HiAnime',
          'version': '2.0.0',
          'type': 'anime',
          'lang': 'en',
          'file': 'hianime.js',
        },
        {
          'id': 'adult_source',
          'name': 'Adult Source',
          'version': '1.0.0',
          'type': 'anime',
          'lang': 'en',
          'file': 'adult.js',
          'nsfw': true,
        },
      ],
    });
    return ResponseBody.fromString(
      payload,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const repoUrl = 'https://example.test/providers/index.json';

  late Directory tempDir;
  late _FakeManager manager;
  late _FakeFetcher fetcher;
  late _StubRepoHttpAdapter httpAdapter;
  late Box prefsBox;
  late ProviderReposRegistry repos;
  late ProviderRegistry registry;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('default_seeder_test');
    Hive.init(tempDir.path);
    await ProviderReposRegistry.init();
    await ProviderRegistry.init();
    await ProfileSources.init();
    prefsBox = await Hive.openBox('test_app_prefs');

    manager = _FakeManager();
    fetcher = _FakeFetcher();
    httpAdapter = _StubRepoHttpAdapter();
    repos = ProviderReposRegistry(dio: Dio()..httpClientAdapter = httpAdapter);
    registry = ProviderRegistry(
      downloader: fetcher,
      manager: manager,
      repos: repos,
    );
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  test(
    'seeds non-NSFW sources once and replaces temporary bundled starter',
    () async {
      await registry.installFromBundled(
        name: 'allanime',
        jsSource: '// bundled',
        displayName: 'AllAnime',
        sourceType: 'anime',
      );
      var seededCallbacks = 0;

      final seeder = DefaultSourcesSeeder(
        repos: repos,
        registry: registry,
        prefsBox: prefsBox,
        repoUrl: repoUrl,
        onSeeded: () => seededCallbacks++,
      );

      final changed = await seeder.seedIfNeeded();
      expect(changed, isTrue);
      expect(seeder.isSeeded, isTrue);
      expect(seededCallbacks, 1);

      final installed = registry.getAllInstalled();
      expect(installed.map((e) => e.name).toSet(), {'allanime', 'hianime'});
      expect(installed.every((e) => !e.isBundled), isTrue);
      expect(manager.loaded, containsAll(['allanime', 'hianime']));

      // Removing a source afterward must be respected on future launches.
      await registry.uninstall(ProviderRegistry.providerKey(repoUrl, 'hianime'));
      expect(await seeder.seedIfNeeded(), isFalse);
      expect(httpAdapter.requests, 1);
      expect(
        registry.getAllInstalled().map((e) => e.name).toSet(),
        {'allanime'},
      );

      // Force sync restores missing sources from the default repository.
      expect(await seeder.seedIfNeeded(force: true), isTrue);
      expect(
        registry.getAllInstalled().map((e) => e.name).toSet(),
        {'allanime', 'hianime'},
      );
    },
  );

  test(
    'network error leaves default_sources_seeded unset and keeps bundled starter',
    () async {
      await registry.installFromBundled(
        name: 'allanime',
        jsSource: '// bundled',
        displayName: 'AllAnime',
        sourceType: 'anime',
      );
      httpAdapter.fail = true;

      final seeder = DefaultSourcesSeeder(
        repos: repos,
        registry: registry,
        prefsBox: prefsBox,
        repoUrl: repoUrl,
      );

      expect(await seeder.seedIfNeeded(), isFalse);
      expect(seeder.isSeeded, isFalse);
      expect(registry.getAllInstalled().single.isBundled, isTrue);

      // Once connectivity recovers, the next run completes seeding.
      httpAdapter.fail = false;
      expect(await seeder.seedIfNeeded(), isTrue);
      expect(seeder.isSeeded, isTrue);
      expect(
        registry.getAllInstalled().map((e) => e.name).toSet(),
        {'allanime', 'hianime'},
      );
    },
  );

  test('concurrent seedIfNeeded invocations share one network pass', () async {
    final seeder = DefaultSourcesSeeder(
      repos: repos,
      registry: registry,
      prefsBox: prefsBox,
      repoUrl: repoUrl,
    );

    final results = await Future.wait([
      seeder.seedIfNeeded(),
      seeder.seedIfNeeded(),
      seeder.seedIfNeeded(),
    ]);

    expect(results.every((r) => r), isTrue);
    expect(httpAdapter.requests, 1);
  });

  test('works without throwing when active profile is locked to primary',
      () async {
    final profiles = ProfileSources(activeProfileId: () => 'kid_profile');
    expect(profiles.isLocked, isTrue);

    final profileRepos = ProviderReposRegistry(
      dio: Dio()..httpClientAdapter = httpAdapter,
      profiles: profiles,
    );
    final profileRegistry = ProviderRegistry(
      downloader: fetcher,
      manager: manager,
      repos: profileRepos,
      profiles: profiles,
    );
    await profileRegistry.installFromBundled(
      name: 'allanime',
      jsSource: '// bundled',
      displayName: 'AllAnime',
      sourceType: 'anime',
    );

    final seeder = DefaultSourcesSeeder(
      repos: profileRepos,
      registry: profileRegistry,
      prefsBox: prefsBox,
      profiles: profiles,
      repoUrl: repoUrl,
    );

    expect(await seeder.seedIfNeeded(), isTrue);
    expect(
      profileRegistry.getAll().map((e) => e.name).toSet(),
      {'allanime', 'hianime'},
    );
    // Bundled temporary entry was promoted cleanly despite locked profile.
    expect(
      profileRegistry.getAllInstalled().every((e) => !e.isBundled),
      isTrue,
    );
  });

  test(
    'allowlist installs only selected IDs until installAll is requested',
    () async {
      final seeder = DefaultSourcesSeeder(
        repos: repos,
        registry: registry,
        prefsBox: prefsBox,
        repoUrl: repoUrl,
        defaultSourceIds: const {'hianime'},
      );

      expect(await seeder.seedIfNeeded(), isTrue);
      expect(seeder.isSeeded, isTrue);
      expect(registry.getAllInstalled().map((e) => e.name).toSet(), {'hianime'});

      // Opting into all sources installs the remaining non-NSFW entries.
      expect(await seeder.seedIfNeeded(force: true, installAll: true), isTrue);
      expect(
        registry.getAllInstalled().map((e) => e.name).toSet(),
        {'allanime', 'hianime'},
      );
    },
  );
}
