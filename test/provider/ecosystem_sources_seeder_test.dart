import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/lnreader/lnreader_extension_service.dart';
import 'package:watch_app/core/lnreader/lnreader_manager.dart';
import 'package:watch_app/core/lnreader/lnreader_runtime.dart';
import 'package:watch_app/core/mangayomi/mangayomi_manager.dart';
import 'package:watch_app/core/profiles/profile_sources.dart';
import 'package:watch_app/core/provider/ecosystem_sources_seeder.dart';
import 'package:watch_app/core/stremio/stremio_manager.dart';
import 'package:zangetsu_source_bridge/zangetsu_source_bridge.dart';

class _MemorySecrets implements StremioSecretStore {
  final Map<String, String> _values = {};

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

void main() {
  const mgRepoUrl = 'https://example.test/mangayomi/index.json';
  const lnrRepoUrl = 'https://example.test/lnreader/plugins.min.json';
  const stremioUrl = 'https://example.test/stremio/manifest.json';

  late Directory tempDir;
  late Box prefsBox;
  late MangayomiManager mangayomi;
  late LnReaderManager lnreader;
  late StremioManager stremio;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('ecosystem_seeder_test');
    Hive.init(tempDir.path);
    await ProfileSources.init();
    prefsBox = await Hive.openBox('test_app_prefs');

    final mgClient = MockClient((req) async {
      if (req.url.toString() == mgRepoUrl) {
        return http.Response(
          jsonEncode([
            {
              'id': 693275080,
              'name': 'Weeb Central',
              'baseUrl': 'https://weebcentral.com',
              'lang': 'en',
              'isNsfw': false,
              'sourceCodeUrl': 'https://example.test/mg/weebcentral.js',
              'version': '1.0.0',
              'itemType': 0,
              'sourceCodeLanguage': 1,
            },
            {
              'id': 999999999,
              'name': 'Extra Manga',
              'baseUrl': 'https://extra.test',
              'lang': 'en',
              'isNsfw': false,
              'sourceCodeUrl': 'https://example.test/mg/extra.js',
              'version': '1.0.0',
              'itemType': 0,
              'sourceCodeLanguage': 1,
            },
            {
              'id': 888888888,
              'name': 'Adult Manga',
              'baseUrl': 'https://adult.test',
              'lang': 'en',
              'isNsfw': true,
              'sourceCodeUrl': 'https://example.test/mg/adult.js',
              'version': '1.0.0',
              'itemType': 0,
              'sourceCodeLanguage': 1,
            },
          ]),
          200,
        );
      }
      if (req.url.toString().endsWith('.js')) {
        return http.Response('// js source', 200);
      }
      return http.Response('not found', 404);
    });

    mangayomi = MangayomiManager(
      MangayomiExtensionService(
        Directory('${tempDir.path}/mg'),
        client: mgClient,
      ),
    );

    final lnrService = LnReaderExtensionService(
      httpGet: (url) async {
        if (url == lnrRepoUrl) {
          return jsonEncode([
            {
              'id': 'novelbin',
              'name': 'Novel Bin',
              'site': 'https://novelbin.xyz',
              'lang': 'English',
              'version': '1.0.0',
              'url': 'https://example.test/lnr/novelbin.js',
              'iconUrl': '',
            },
            {
              'id': 'extra_novel',
              'name': 'Extra Novel',
              'site': 'https://extranovel.test',
              'lang': 'English',
              'version': '1.0.0',
              'url': 'https://example.test/lnr/extra.js',
              'iconUrl': '',
            },
          ]);
        }
        return '// lnr plugin';
      },
    );
    lnreader = LnReaderManager(
      service: lnrService,
      fetch: (_, _) async =>
          const LnReaderHttpResponse(status: 200, body: '', url: '', headers: {}),
    );

    final stremioClient = StremioClient(
      httpClient: MockClient((req) async {
        if (req.url.path.endsWith('/manifest.json')) {
          return http.Response(
            jsonEncode({
              'id': 'com.stremio.torrentio.addon',
              'version': '0.0.15',
              'name': 'Torrentio',
              'types': ['movie', 'series', 'anime'],
              'resources': ['stream'],
              'catalogs': <Object>[],
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      }),
    );
    stremio = StremioManager(client: stremioClient, secrets: _MemorySecrets());
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  test(
    'silently seeds only curated IDs, respects removals, and installs all on opt-in',
    () async {
      final seeder = EcosystemSourcesSeeder(
        mangayomi: mangayomi,
        lnreader: lnreader,
        stremio: stremio,
        prefsBox: prefsBox,
        mangayomiRepoUrls: const [mgRepoUrl],
        defaultMangayomiIds: const {693275080},
        lnReaderRepoUrl: lnrRepoUrl,
        defaultLnReaderIds: const {'novelbin'},
        stremioAddonUrls: const [stremioUrl],
      );

      expect(await seeder.seedIfNeeded(), isTrue);
      expect(mangayomi.installed.map((e) => e.source.id).toSet(), {693275080});
      expect(lnreader.installedMetas().map((e) => e.id).toSet(), {'novelbin'});
      expect(
        stremio.installations.map((i) => i.manifestId).toSet(),
        {'com.stremio.torrentio.addon'},
      );

      // Re-running respects seeded flags even if user removes a source.
      await lnreader.uninstall('novelbin');
      expect(await seeder.seedIfNeeded(), isFalse);
      expect(lnreader.installedMetas(), isEmpty);

      // Opting in to installAll installs all remaining non-NSFW sources.
      expect(await seeder.seedIfNeeded(force: true, installAll: true), isTrue);
      expect(
        mangayomi.installed.map((e) => e.source.id).toSet(),
        {693275080, 999999999},
      );
      expect(
        lnreader.installedMetas().map((e) => e.id).toSet(),
        {'novelbin', 'extra_novel'},
      );
    },
  );
}
