import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/discovery/discovery_service.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/external_links.dart';
import 'detail_screens.dart';

enum _SearchFilter { all, songs, albums, artists, audiobooks, podcasts }

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  _SearchFilter _filter = _SearchFilter.all;
  SearchResults _results = const SearchResults();
  DiscoveryBundle _discovery = const DiscoveryBundle();

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _loading = false;
        _results = const SearchResults();
        _discovery = const DiscoveryBundle();
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _runSearch(value.trim());
    });
  }

  int _searchGen = 0;

  Future<void> _runSearch(String query) async {
    final gen = ++_searchGen;
    final jf = ref.read(jellyfinClientProvider);
    final db = ref.read(libraryDbProvider);
    final podcastSvc = ref.read(podcastServiceProvider);

    // 1. Instant 0ms local SQLite search first
    final local = await db.searchLocal(query, headers: jf.streamHeaders);
    if (!mounted || gen != _searchGen) return;
    setState(() {
      _results = local;
      _loading = local.isEmpty;
    });

    var jfDone = !jf.isAuthenticated;
    var podDone = false;

    if (jf.isAuthenticated) {
      jf.search(query).then((jfRes) {
        if (!mounted || gen != _searchGen) return;
        jfDone = true;
        setState(() {
          _results = SearchResults(
            songs: jfRes.songs.isNotEmpty ? jfRes.songs : _results.songs,
            albums: jfRes.albums.isNotEmpty ? jfRes.albums : _results.albums,
            artists: jfRes.artists.isNotEmpty ? jfRes.artists : _results.artists,
            audiobooks: jfRes.audiobooks.isNotEmpty
                ? jfRes.audiobooks
                : _results.audiobooks,
            podcasts: _results.podcasts,
          );
          _loading = !(jfDone && podDone) && _results.isEmpty;
        });
      }).catchError((_) {
        if (!mounted || gen != _searchGen) return;
        jfDone = true;
        setState(() => _loading = !(jfDone && podDone) && _results.isEmpty);
      });
    }

    podcastSvc.searchPodcasts(query).then((podRes) {
      if (!mounted || gen != _searchGen) return;
      podDone = true;
      setState(() {
        _results = SearchResults(
          songs: _results.songs,
          albums: _results.albums,
          artists: _results.artists,
          audiobooks: _results.audiobooks,
          podcasts: podRes,
        );
        _loading = !(jfDone && podDone) && _results.isEmpty;
      });
    }).catchError((_) {
      if (!mounted || gen != _searchGen) return;
      podDone = true;
      setState(() => _loading = !(jfDone && podDone) && _results.isEmpty);
    });

    ref.read(discoveryServiceProvider).searchAll(query).then((bundle) {
      if (!mounted || gen != _searchGen) return;
      setState(() => _discovery = bundle);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final query = _ctrl.text.trim();
    final subs = ref.watch(podcastsProvider);

    final unownedTracks = _discovery.tracks
        .where((d) => !_results.songs.any((s) =>
            s.title.toLowerCase() == d.title.toLowerCase() &&
            s.artist.toLowerCase().contains(d.artist.toLowerCase())))
        .toList();
    final unownedAudioTracks =
        unownedTracks.map((d) => d.toPreviewAudioTrack()).toList();
    final unownedAlbums = _discovery.albums
        .where((a) => !_results.albums.any((owned) =>
            owned.title.toLowerCase() == a.title.toLowerCase() &&
            owned.artist.toLowerCase().contains(a.artist.toLowerCase())))
        .toList();
    final unownedArtists = _discovery.artists
        .where((a) => !_results.artists
            .any((owned) => owned.name.toLowerCase() == a.name.toLowerCase()))
        .toList();
    final unownedBooks = _discovery.audiobooks
        .where((b) => !_results.audiobooks.any(
            (owned) => owned.title.toLowerCase() == b.title.toLowerCase()))
        .toList();
    final hasAnyDiscovery = unownedTracks.isNotEmpty ||
        unownedAlbums.isNotEmpty ||
        unownedArtists.isNotEmpty ||
        unownedBooks.isNotEmpty;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _ctrl,
              onChanged: _onQueryChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: _runSearch,
              decoration: InputDecoration(
                hintText: 'Songs, albums, podcasts, or RSS URL...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _ctrl.clear();
                          _onQueryChanged('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          if (query.startsWith('http://') || query.startsWith('https://'))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.rss_feed_rounded),
                  title: const Text('Subscribe to Podcast RSS'),
                  subtitle: Text(query, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: FilledButton(
                    onPressed: () async {
                      try {
                        final feed = await ref
                            .read(podcastsProvider.notifier)
                            .subscribeByUrl(query);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Subscribed to ${feed.show.title}'),
                            ),
                          );
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  PodcastDetailScreen(show: feed.show),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Could not parse RSS: $e')),
                          );
                        }
                      }
                    },
                    child: const Text('Add'),
                  ),
                ),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Row(
              children: [
                for (final entry in const [
                  (_SearchFilter.all, 'All'),
                  (_SearchFilter.songs, 'Songs'),
                  (_SearchFilter.albums, 'Albums'),
                  (_SearchFilter.artists, 'Artists'),
                  (_SearchFilter.audiobooks, 'Audiobooks'),
                  (_SearchFilter.podcasts, 'Podcasts'),
                ]) ...[
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _filter == entry.$1,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _filter = entry.$1),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : query.isEmpty
                    ? const Center(
                        child: Text(
                          'Search your Jellyfin library or discover podcasts',
                          style: TextStyle(color: Colors.white54),
                        ),
                      )
                    : (_results.isEmpty && !hasAnyDiscovery)
                        ? Center(
                            child: Text(
                              'No matches for "$query".',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.only(bottom: 160),
                            children: [
                              if ((_filter == _SearchFilter.all ||
                                      _filter == _SearchFilter.songs) &&
                                  (_results.songs.isNotEmpty ||
                                      unownedTracks.isNotEmpty)) ...[
                                const _Header('Songs'),
                                for (var i = 0; i < _results.songs.length; i++)
                                  ListTile(
                                    leading: ArtworkImage(
                                      url: _results.songs[i].artworkUrl,
                                      size: 48,
                                    ),
                                    title: Text(
                                      _results.songs[i].title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      _results.songs[i].artist,
                                      maxLines: 1,
                                    ),
                                    trailing: IconButton(
                                      icon: const Icon(
                                        Icons.more_vert_rounded,
                                        size: 20,
                                      ),
                                      onPressed: () => showTrackOptionsSheet(
                                        context,
                                        ref,
                                        _results.songs[i],
                                      ),
                                    ),
                                    onTap: () => ref
                                        .read(audioHandlerProvider)
                                        .playQueue(
                                          _results.songs,
                                          initialIndex: i,
                                        ),
                                  ),
                                // Unowned discovery tracks rendered in clean black & white (grayscale)
                                for (var i = 0; i < unownedTracks.length; i++)
                                  ColorFiltered(
                                    colorFilter: const ColorFilter.matrix(
                                      grayscaleColorMatrix,
                                    ),
                                    child: ListTile(
                                      leading: ArtworkImage(
                                        url: unownedTracks[i].artworkUrl,
                                        size: 48,
                                      ),
                                      title: Text(
                                        unownedTracks[i].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        unownedTracks[i].artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      trailing: IconButton(
                                        icon: const Icon(
                                          Icons.more_vert_rounded,
                                          size: 20,
                                        ),
                                        onPressed: () => showTrackOptionsSheet(
                                          context,
                                          ref,
                                          unownedAudioTracks[i],
                                        ),
                                      ),
                                      onTap: () => ref
                                          .read(audioHandlerProvider)
                                          .playQueue(
                                            unownedAudioTracks,
                                            initialIndex: i,
                                          ),
                                    ),
                                  ),
                              ],
                              if ((_filter == _SearchFilter.all ||
                                      _filter == _SearchFilter.albums) &&
                                  (_results.albums.isNotEmpty ||
                                      unownedAlbums.isNotEmpty)) ...[
                                const _Header('Albums'),
                                for (final album in _results.albums)
                                  ListTile(
                                    leading: Hero(
                                      tag: 'search_album_${album.id}',
                                      child: ArtworkImage(
                                        url: album.artworkUrl,
                                        size: 48,
                                      ),
                                    ),
                                    title: Text(album.title, maxLines: 1),
                                    subtitle: Text(album.artist, maxLines: 1),
                                    onTap: () => Navigator.push(
                                      context,
                                      buildZoomFadeRoute(
                                        AlbumDetailScreen(
                                          album: album,
                                          heroTag: 'search_album_${album.id}',
                                        ),
                                      ),
                                    ),
                                  ),
                                for (final album in unownedAlbums)
                                  ColorFiltered(
                                    colorFilter: const ColorFilter.matrix(
                                      grayscaleColorMatrix,
                                    ),
                                    child: ListTile(
                                      leading: Hero(
                                        tag: 'search_album_${album.id}',
                                        child: ArtworkImage(
                                          url: album.artworkUrl,
                                          size: 48,
                                        ),
                                      ),
                                      title: Text(
                                        album.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        album.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onTap: () => Navigator.push(
                                        context,
                                        buildZoomFadeRoute(
                                          AlbumDetailScreen(
                                            album: album,
                                            heroTag: 'search_album_${album.id}',
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                              if ((_filter == _SearchFilter.all ||
                                      _filter == _SearchFilter.artists) &&
                                  (_results.artists.isNotEmpty ||
                                      unownedArtists.isNotEmpty)) ...[
                                const _Header('Artists'),
                                for (final artist in _results.artists)
                                  ListTile(
                                    leading: ArtworkImage(
                                      url: artist.artworkUrl,
                                      size: 48,
                                      circular: true,
                                    ),
                                    title: Text(artist.name),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ArtistDetailScreen(artist: artist),
                                      ),
                                    ),
                                  ),
                                for (final artist in unownedArtists)
                                  ColorFiltered(
                                    colorFilter: const ColorFilter.matrix(
                                      grayscaleColorMatrix,
                                    ),
                                    child: ListTile(
                                      leading: ArtworkImage(
                                        url: artist.artworkUrl,
                                        size: 48,
                                        circular: true,
                                      ),
                                      title: Text(artist.name),
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ArtistDetailScreen(
                                            artist: artist,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                              if ((_filter == _SearchFilter.all ||
                                      _filter == _SearchFilter.audiobooks) &&
                                  (_results.audiobooks.isNotEmpty ||
                                      unownedBooks.isNotEmpty)) ...[
                                const _Header('Audiobooks'),
                                for (final book in _results.audiobooks)
                                  ListTile(
                                    leading: ArtworkImage(
                                      url: book.artworkUrl,
                                      size: 48,
                                      kind: MediaKind.audiobook,
                                    ),
                                    title: Text(book.title, maxLines: 1),
                                    subtitle: Text(book.artist, maxLines: 1),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            AlbumDetailScreen(album: book),
                                      ),
                                    ),
                                  ),
                                for (final book in unownedBooks)
                                  ColorFiltered(
                                    colorFilter: const ColorFilter.matrix(
                                      grayscaleColorMatrix,
                                    ),
                                    child: ListTile(
                                      leading: ArtworkImage(
                                        url: book.artworkUrl,
                                        size: 48,
                                        kind: MediaKind.audiobook,
                                      ),
                                      title: Text(
                                        book.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        book.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              AlbumDetailScreen(album: book),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                              if ((_filter == _SearchFilter.all ||
                                      _filter == _SearchFilter.podcasts) &&
                                  _results.podcasts.isNotEmpty) ...[
                                const _Header('Podcasts'),
                                for (final show in _results.podcasts)
                                  ListTile(
                                    leading: ArtworkImage(
                                      url: show.artworkUrl,
                                      size: 48,
                                      kind: MediaKind.podcast,
                                    ),
                                    title: Text(
                                      show.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      show.author,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: IconButton(
                                      icon: Icon(
                                        subs.any((s) =>
                                                s.feedUrl == show.feedUrl)
                                            ? Icons.check_circle_rounded
                                            : Icons.add_circle_outline_rounded,
                                      ),
                                      onPressed: () {
                                        final notifier =
                                            ref.read(podcastsProvider.notifier);
                                        if (subs.any((s) =>
                                            s.feedUrl == show.feedUrl)) {
                                          notifier.unsubscribe(show.feedUrl);
                                        } else {
                                          notifier.subscribe(show);
                                        }
                                      },
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            PodcastDetailScreen(show: show),
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }
}
