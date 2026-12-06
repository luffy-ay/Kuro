import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/models/media_detail.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/core/zmode/official_links.dart';

MediaItem _item({
  required String url,
  ProviderType type = ProviderType.anime,
  int? malId,
  int? anilistId,
}) => MediaItem(
  id: '1',
  title: 'Test Title',
  url: url,
  type: type,
  sourceId: 'zm',
  malId: malId,
  anilistId: anilistId,
);

void main() {
  test('returns AniList and MAL anime URLs with AniList first by default', () {
    final item = _item(
      url: 'zm://anime/al:21',
      malId: 21,
      anilistId: 21,
    );
    final detail = MediaDetail(
      id: 'al:21',
      title: 'One Piece',
      url: item.url,
      type: ProviderType.anime,
      sourceId: 'zm',
      malId: 21,
    );

    final links = officialLinksFor(item, detail);
    expect(links.map((l) => l.label).toList(), ['AniList', 'MyAnimeList']);
    expect(links[0].uri.toString(), 'https://anilist.co/anime/21');
    expect(links[1].uri.toString(), 'https://myanimelist.net/anime/21');
  });

  test('orders MyAnimeList first when preferMal is true', () {
    final item = _item(
      url: 'zm://anime/mal:5114',
      malId: 5114,
      anilistId: 5114,
    );
    final links = officialLinksFor(item, null, preferMal: true);
    expect(links.map((l) => l.label).toList(), ['MyAnimeList', 'AniList']);
  });

  test('maps manga and novel types to /manga/ path', () {
    final manga = _item(
      url: 'zm://manga/al:30013',
      type: ProviderType.manga,
      malId: 13,
    );
    final novel = _item(
      url: 'zm://novel/mal:55215',
      type: ProviderType.novel,
    );

    final mangaLinks = officialLinksFor(manga, null);
    expect(mangaLinks[0].uri.toString(), 'https://anilist.co/manga/30013');
    expect(mangaLinks[1].uri.toString(), 'https://myanimelist.net/manga/13');

    final novelLinks = officialLinksFor(novel, null);
    expect(novelLinks.single.label, 'MyAnimeList');
    expect(novelLinks.single.uri.toString(), 'https://myanimelist.net/manga/55215');
  });

  test('returns empty for TMDB-only non-anime titles', () {
    final movie = _item(
      url: 'zm://movie/tmdb:550',
      type: ProviderType.movie,
    );
    expect(officialLinksFor(movie, null), isEmpty);
  });
}
