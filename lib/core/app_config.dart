/// Single source of truth for the product name. Final rename = one
/// find/replace on the token `WATCH_APP` across the repo, plus a bundle-id
/// rename (`flutter pub run rename` or manual android/ios edits).
const String kAppName = 'Kuro';

/// Running app version shown in Settings/About. Populated from the real build
/// (PackageInfo) at boot so it never goes stale; this literal is just the
/// pre-boot fallback.
String kAppVersion = '1.0.0';

/// Build number behind [kAppVersion], e.g. `13108`. Kept separate because
/// [kAppVersion] is user-facing (Settings shows `v2.0.0`) and goes out as the
/// Simkl `app-version` header, and neither wants a build number. A log report
/// does: "2.0.0" spans every build of a release, and knowing which one a
/// report came from is the whole point.
String kAppBuild = '';

/// Stable application id embedded in default provider-repo manifests and
/// checked by the repo guard so a manga-only (Sozo) repo can't be added.
const String kAppId = 'watch_app';

/// Manifest schema version this app speaks. Repos below this are rejected.
const int kManifestSchemaVersion = 2;

/// Default Zangetsu JS provider repository auto-seeded on first launch so the
/// app works out of the box without requiring users to manually paste a repo
/// URL. Override at build time with `--dart-define=KURO_DEFAULT_REPO_URL=...`
/// (empty disables auto-seeding).
const String kDefaultZangetsuRepoUrl = String.fromEnvironment(
  'KURO_DEFAULT_REPO_URL',
  defaultValue:
      'https://raw.githubusercontent.com/Spyou/zangetsu-providers/main/index.json',
);

/// Whether Kuro automatically seeds and installs default sources on first
/// launch when no repos have been configured yet. Override with
/// `--dart-define=KURO_AUTO_SEED_SOURCES=false` if a stripped client is desired.
const bool kAutoSeedDefaultSources = bool.fromEnvironment(
  'KURO_AUTO_SEED_SOURCES',
  defaultValue: true,
);

/// Curated Zangetsu JS provider IDs silently auto-installed on first launch
/// from [kDefaultZangetsuRepoUrl]. Users can opt in to installing the full
/// default-repo catalog from Source Settings.
const Set<String> kDefaultZangetsuSourceIds = {
  'anikoto',
  'hianime',
  'fourkhdhub',
  'uhdmovies',
  'vegamovies',
};

/// Default Mangayomi JSON extension repository URLs (Manga, Anime, Novel)
/// seeded on first launch.
const List<String> kDefaultMangayomiRepoUrls = [
  'https://raw.githubusercontent.com/Mallyd11/mangayomi-anime-extensions/main/index.json',
  'https://raw.githubusercontent.com/Mallyd11/mangayomi-anime-extensions/main/anime_index.json',
  'https://raw.githubusercontent.com/Mallyd11/mangayomi-anime-extensions/main/novel_index.json',
];

/// Curated Mangayomi source IDs silently auto-installed on first launch:
/// Weeb Central (693275080), Mangapill (960321322), Miruro (617345892),
/// AniWave (-367725331), Novelbuddy (2507947282), and NovelFire (1881171594).
const Set<int> kDefaultMangayomiSourceIds = {
  693275080,
  960321322,
  617345892,
  -367725331,
  2507947282,
  1881171594,
};

/// Default LNReader JS/JSON plugin index seeded on first launch.
const String kDefaultLnReaderRepoUrl =
    'https://raw.githubusercontent.com/LNReader/lnreader-plugins/plugins/v3.0.0/.dist/plugins.min.json';

/// Curated LNReader plugin IDs silently auto-installed on first launch
/// (2 general aggregators + 2 original/web-novel platforms).
const Set<String> kDefaultLnReaderPluginIds = {
  'novelbin',
  'novelfire',
  'royalroad',
  'scribblehub',
};

/// Default Stremio stream addon manifest URLs silently installed on first boot.
const List<String> kDefaultStremioAddonUrls = [
  'https://torrentio.strem.fun/manifest.json',
];

/// Community Discord invite. Lived in two places (the launch community sheet
/// and Settings → About) and drifted — the sheet's copy went stale and expired.
/// One const now, so refreshing the invite is a single edit here.
const String kDiscordInviteUrl = 'https://discord.gg/hey6vz9kg6';

/// Where "Send report" posts the diagnostic log — the Cloudflare Worker in
/// `cloudflare/log-intake/` (see its README to deploy). No path, no trailing
/// slash.
///
/// Empty means "not set up" — the report button falls back to the share sheet
/// rather than failing, so a fork with no Worker of its own still works.
///
/// Only the public URL lives here. The Discord webhook stays on the Worker:
/// this app is open source and its APK is public, so anything put in the app
/// can be read straight back out of it.
const String kLogIntakeUrl = 'https://zangetsu-logs.log-intake.workers.dev';

/// Public R2 manifest for the rotating profile-picker backdrops. The manifest
/// contains up to three image filenames stored beside it in this bucket.
const String kProfilePickerArtworkManifestUrl =
    'https://avatars.zangetsu.online/profile-picker/manifest.json';

/// Developer announcements feed (a plain JSON file in the public app repo).
/// The app READS this on launch to show in-app announcements — never writes.
/// Edit + push that file to broadcast a message to every user.
const String kAnnouncementsUrl =
    'https://raw.githubusercontent.com/Spyou/Zangetsu/main/announcements.json';

/// GitHub `owner/repo` queried by `UpdateService` for Windows Kuro releases.
/// Override at build time with `--dart-define=KURO_UPDATE_REPO=owner/repo`
/// (CI injects `github.repository` automatically) or replace the default
/// before distributing local builds.
const String kWindowsUpdateRepo = String.fromEnvironment(
  'KURO_UPDATE_REPO',
  defaultValue: 'OWNER/Kuro',
);

/// TMDB API key for movie/TV trailer lookups (TrailerService). Anime trailers
/// use AniList and need no key. Supply via `--dart-define=TMDB_API_KEY=...`,
/// or paste a literal default below. When empty, movie/TV trailers are
/// gracefully disabled (the Trailer button simply never appears for them).
const String kTmdbApiKey = String.fromEnvironment(
  'TMDB_API_KEY',
  defaultValue: '',
);
