import '../models/media_detail.dart';
import '../models/media_item.dart';
import '../models/provider_info.dart';
import 'zmode_ids.dart';

/// An official external catalog page (AniList or MyAnimeList) for a title.
typedef OfficialLink = ({String label, String subtitle, Uri uri});

/// Resolves official AniList and MyAnimeList URLs from [item] and [detail].
///
/// Both AniList and MyAnimeList route light novels under `/manga/`, so
/// manga and novel types map to `/manga/` while anime/movie map to `/anime/`.
/// When [preferMal] is true and both links exist, MyAnimeList is ordered first.
List<OfficialLink> officialLinksFor(
  MediaItem item,
  MediaDetail? detail, {
  bool preferMal = false,
}) {
  final canonical = ZmodeIds.parseShow(item.url);
  final type = detail?.type ?? item.type;
  final pathSegment =
      (type == ProviderType.manga || type == ProviderType.novel)
      ? 'manga'
      : 'anime';

  int? anilistId = item.anilistId;
  if (anilistId == null && canonical != null && canonical.id.startsWith('al:')) {
    anilistId = int.tryParse(canonical.id.substring(3));
  }

  int? malId = detail?.malId ?? item.malId;
  if (malId == null && canonical != null && canonical.id.startsWith('mal:')) {
    malId = int.tryParse(canonical.id.substring(4));
  }

  final alLink = (anilistId != null && anilistId > 0)
      ? (
          label: 'AniList',
          subtitle: 'anilist.co/$pathSegment/$anilistId',
          uri: Uri.https('anilist.co', '/$pathSegment/$anilistId'),
        )
      : null;

  final malLink = (malId != null && malId > 0)
      ? (
          label: 'MyAnimeList',
          subtitle: 'myanimelist.net/$pathSegment/$malId',
          uri: Uri.https('myanimelist.net', '/$pathSegment/$malId'),
        )
      : null;

  return preferMal ? [?malLink, ?alLink] : [?alLink, ?malLink];
}
