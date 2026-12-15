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

enum _SearchFilter { songs, albums, artists, books, podcasts }

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  _SearchFilter? _filter;
  SearchResults _results = const SearchResults();
  DiscoveryBundle _discovery = const DiscoveryBundle();

  Widget _buildRequestIconButton({
    required String itemKey,
    required String title,
    String artist = '',
    String? album,
    String kind = 'music',
    String? externalId,
    String? sourceUrl,
  }) {
    ref.watch(mediaRequestsProvider);
    final requested = ref.read(mediaRequestsProvider.notifier).findMatch(
              externalId: externalId ?? itemKey,
              title: title,
              artist: artist,
            ) !=
        null;
    return IconButton(
      tooltip: requested ? 'Requested (tap to remove)' : 'Request',
      icon: Icon(
        requested
            ? Icons.check_circle_rounded
            : Icons.add_circle_outline_rounded,
        size: 20,
        color: requested ? Theme.of(context).colorScheme.primary : null,
      ),
      onPressed: () {
        unawaited(
          toggleMediaRequest(
            context,
            ref,
            title: title,
            artist: artist,
            album: album,
            kind: kind,
            externalId: externalId ?? itemKey,
            sourceUrl: sourceUrl,
          ),
        );
      },
    );
  }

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
    final offlineMode = ref.read(settingsProvider).offlineMode;

    // 1. Instant 0ms local SQLite search first
    final local = await db.searchLocal(query, headers: jf.streamHeaders);
    if (!mounted || gen != _searchGen) return;
    setState(() {
      _results = local;
      _loading = !offlineMode && local.isEmpty;
      if (offlineMode) _discovery = const DiscoveryBundle();
    });

    if (offlineMode) return;

    var jfDone = !jf.isAuthenticated;
    var podDone = false;

    if (jf.isAuthenticated) {
      unawaited(
        jf.search(query).then((jfRes) {
          if (!mounted || gen != _searchGen) return;
          jfDone = true;
          setState(() {
            _results = SearchResults(
              songs: jfRes.songs.isNotEmpty ? jfRes.songs : _results.songs,
              albums: jfRes.albums.isNotEmpty ? jfRes.albums : _results.albums,
              artists:
                  jfRes.artists.isNotEmpty ? jfRes.artists : _results.artists,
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
        }),
      );
    }

    unawaited(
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
      }),
    );

    unawaited(
      ref.read(discoveryServiceProvider).searchAll(query).then((bundle) {
        if (!mounted || gen != _searchGen) return;
        setState(() => _discovery = bundle);
      }).catchError((_) {}),
    );
  }

  SearchResults _buildOfflineSearchResults(
    String query,
    SearchResults local,
    Iterable<dynamic> downloadedItems,
    List<PodcastShow> subs,
  ) {
    final q = query.toLowerCase();
    final dlList = downloadedItems.cast<dynamic>().toList();
    final dlIds = <String>{for (final d in dlList) d.trackId as String};

    bool matchesText(String? a, String? b, [String? c]) =>
        (a != null && a.toLowerCase().contains(q)) ||
        (b != null && b.toLowerCase().contains(q)) ||
        (c != null && c.toLowerCase().contains(q));

    final songs = <AudioTrack>[
      ...local.songs.where((s) => dlIds.contains(s.id)),
    ];
    final seenSongIds = songs.map((s) => s.id).toSet();
    for (final d in dlList) {
      if (d.kind == MediaKind.music &&
          !seenSongIds.contains(d.trackId) &&
          matchesText(d.title as String?, d.artist as String?, d.album as String?)) {
        seenSongIds.add(d.trackId as String);
        songs.add(d.toAudioTrack() as AudioTrack);
      }
    }

    final albums = <AlbumItem>[
      ...local.albums.where(
        (a) => dlList.any((d) => d.albumId == a.id),
      ),
    ];
    final seenAlbumKeys = albums.map((a) => a.id).toSet();
    for (final d in dlList) {
      if (d.kind != MediaKind.music) continue;
      final albumTitle = (d.album as String?) ?? '';
      if (albumTitle.isEmpty) continue;
      final key = (d.albumId as String?) ?? 'dl_album:$albumTitle:${d.artist}';
      if (!seenAlbumKeys.contains(key) &&
          matchesText(albumTitle, d.artist as String?)) {
        seenAlbumKeys.add(key);
        albums.add(
          AlbumItem(
            id: key,
            title: albumTitle,
            artist: d.artist as String,
            artistId: d.artistId as String?,
            artworkUrl: d.artworkUrl as String?,
          ),
        );
      }
    }

    final artists = <ArtistItem>[
      ...local.artists.where(
        (a) => dlList.any((d) => d.artistId == a.id),
      ),
    ];
    final seenArtistKeys = artists.map((a) => a.name.toLowerCase()).toSet();
    for (final d in dlList) {
      if (d.kind != MediaKind.music) continue;
      final artistName = d.artist as String;
      if (artistName.isEmpty) continue;
      if (!seenArtistKeys.contains(artistName.toLowerCase()) &&
          artistName.toLowerCase().contains(q)) {
        seenArtistKeys.add(artistName.toLowerCase());
        artists.add(
          ArtistItem(
            id: (d.artistId as String?) ?? 'dl_artist:$artistName',
            name: artistName,
            artworkUrl: d.artworkUrl as String?,
          ),
        );
      }
    }

    final audiobooks = <AlbumItem>[
      ...local.audiobooks.where(
        (b) => dlList.any((d) => d.albumId == b.id),
      ),
    ];
    final seenBookKeys = audiobooks.map((b) => b.id).toSet();
    for (final d in dlList) {
      if (d.kind != MediaKind.audiobook) continue;
      final bookTitle = (d.album as String?) ?? (d.title as String);
      final key = (d.albumId as String?) ?? (d.trackId as String);
      if (!seenBookKeys.contains(key) &&
          matchesText(d.title as String?, d.artist as String?, d.album as String?)) {
        seenBookKeys.add(key);
        audiobooks.add(
          AlbumItem(
            id: key,
            title: bookTitle,
            artist: d.artist as String,
            artistId: d.artistId as String?,
            artworkUrl: d.artworkUrl as String?,
            kind: MediaKind.audiobook,
          ),
        );
      }
    }

    final podcasts = subs.where((s) {
      final hasDl = dlList.any(
        (d) =>
            d.kind == MediaKind.podcast &&
            ((d.artist as String).toLowerCase() == s.title.toLowerCase() ||
                ((d.album as String?)?.toLowerCase() == s.title.toLowerCase())),
      );
      if (!hasDl) return false;
      if (matchesText(s.title, s.author)) return true;
      return dlList.any(
        (d) =>
            d.kind == MediaKind.podcast &&
            ((d.artist as String).toLowerCase() == s.title.toLowerCase() ||
                ((d.album as String?)?.toLowerCase() == s.title.toLowerCase())) &&
            (d.title as String).toLowerCase().contains(q),
      );
    }).toList();

    return SearchResults(
      songs: songs,
      albums: albums,
      artists: artists,
      audiobooks: audiobooks,
      podcasts: podcasts,
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _ctrl.text.trim();
    final subs = ref.watch(podcastsProvider);
    final settings = ref.watch(settingsProvider);
    final offlineMode = settings.offlineMode;
    final dlState = ref.watch(downloadsProvider);

    final displayedResults = offlineMode
        ? _buildOfflineSearchResults(query, _results, dlState.items.values, subs)
        : _results;

    final unownedTracks = offlineMode
        ? const <DiscoveryTrack>[]
        : _discovery.tracks
            .where((d) => !displayedResults.songs.any((s) =>
                s.title.toLowerCase() == d.title.toLowerCase() &&
                s.artist.toLowerCase().contains(d.artist.toLowerCase())))
            .toList();
    final unownedAudioTracks =
        unownedTracks.map((d) => d.toPreviewAudioTrack()).toList();
    final unownedAlbums = offlineMode
        ? const <AlbumItem>[]
        : _discovery.albums
            .where((a) => !displayedResults.albums.any((owned) =>
                owned.title.toLowerCase() == a.title.toLowerCase() &&
                owned.artist.toLowerCase().contains(a.artist.toLowerCase())))
            .toList();
    final unownedArtists = offlineMode
        ? const <ArtistItem>[]
        : _discovery.artists
            .where((a) => !displayedResults.artists.any(
                (owned) => owned.name.toLowerCase() == a.name.toLowerCase()))
            .toList();
    final unownedBooks = offlineMode
        ? const <AlbumItem>[]
        : _discovery.audiobooks
            .where((b) => !displayedResults.audiobooks.any(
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
                        final show = feed.show;
                        if (context.mounted && show != null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Subscribed to ${show.title}'),
                            ),
                          );
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  PodcastDetailScreen(show: show),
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
                  (_SearchFilter.songs, 'Songs'),
                  (_SearchFilter.albums, 'Albums'),
                  (_SearchFilter.artists, 'Artists'),
                  (_SearchFilter.books, 'Books'),
                  (_SearchFilter.podcasts, 'Podcasts'),
                ]) ...[
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _filter == entry.$1,
                    showCheckmark: false,
                    onSelected: (sel) => setState(
                      () => _filter = sel ? entry.$1 : null,
                    ),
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
                    : (displayedResults.isEmpty && !hasAnyDiscovery)
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    offlineMode
                                        ? 'No downloaded matches for "$query".'
                                        : 'No matches for "$query".',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                  if (offlineMode) ...[
                                    const SizedBox(height: 16),
                                    FilledButton.tonalIcon(
                                      icon: const Icon(Icons.cloud_off_rounded),
                                      label: const Text('Turn off offline mode'),
                                      onPressed: () {
                                        ref
                                            .read(settingsProvider.notifier)
                                            .update(settings.copyWith(
                                                offlineMode: false));
                                        _runSearch(query);
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.only(bottom: 160),
                            children: [
                              if ((_filter == null ||
                                      _filter == _SearchFilter.songs) &&
                                  (displayedResults.songs.isNotEmpty ||
                                      unownedTracks.isNotEmpty)) ...[
                                const _Header('Songs'),
                                for (var i = 0;
                                    i < displayedResults.songs.length;
                                    i++)
                                  ListTile(
                                    leading: ArtworkImage(
                                      url: displayedResults.songs[i].artworkUrl,
                                      size: 48,
                                    ),
                                    title: Text(
                                      displayedResults.songs[i].title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      displayedResults.songs[i].artist,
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
                                        displayedResults.songs[i],
                                      ),
                                    ),
                                    onTap: () => unawaited(
                                      playTrackWithRadio(
                                        ref,
                                        displayedResults.songs[i],
                                      ),
                                    ),
                                  ),
                                // Unowned discovery tracks rendered in clean black & white (grayscale)
                                for (var i = 0; i < unownedTracks.length; i++)
                                  GrayscaleIf(
                                    enabled: true,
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
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _buildRequestIconButton(
                                            itemKey: unownedAudioTracks[i].id,
                                            title: unownedTracks[i].title,
                                            artist: unownedTracks[i].artist,
                                            album: unownedAudioTracks[i].album,
                                            externalId:
                                                unownedAudioTracks[i].id,
                                            sourceUrl: unownedAudioTracks[i]
                                                .externalUrl,
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.more_vert_rounded,
                                              size: 20,
                                            ),
                                            onPressed: () =>
                                                showTrackOptionsSheet(
                                              context,
                                              ref,
                                              unownedAudioTracks[i],
                                            ),
                                          ),
                                        ],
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
                              if ((_filter == null ||
                                      _filter == _SearchFilter.albums) &&
                                  (displayedResults.albums.isNotEmpty ||
                                      unownedAlbums.isNotEmpty)) ...[
                                const _Header('Albums'),
                                for (final album in displayedResults.albums)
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
                                  GrayscaleIf(
                                    enabled: true,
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
                                      trailing: _buildRequestIconButton(
                                        itemKey: album.id,
                                        title: album.title,
                                        artist: album.artist,
                                        album: album.title,
                                        kind: 'album',
                                        externalId: album.id,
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
                              if ((_filter == null ||
                                      _filter == _SearchFilter.artists) &&
                                  (displayedResults.artists.isNotEmpty ||
                                      unownedArtists.isNotEmpty)) ...[
                                const _Header('Artists'),
                                for (final artist in displayedResults.artists)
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
                                  GrayscaleIf(
                                    enabled: true,
                                    child: ListTile(
                                      leading: ArtworkImage(
                                        url: artist.artworkUrl,
                                        size: 48,
                                        circular: true,
                                      ),
                                      title: Text(artist.name),
                                      trailing: _buildRequestIconButton(
                                        itemKey: artist.id,
                                        title: artist.name,
                                        artist: artist.name,
                                        kind: 'artist',
                                        externalId: artist.id,
                                      ),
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
                              if ((_filter == null ||
                                      _filter == _SearchFilter.books) &&
                                  (displayedResults.audiobooks.isNotEmpty ||
                                      unownedBooks.isNotEmpty)) ...[
                                const _Header('Books'),
                                for (final book in displayedResults.audiobooks)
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
                                  GrayscaleIf(
                                    enabled: true,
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
                              if ((_filter == null ||
                                      _filter == _SearchFilter.podcasts) &&
                                  displayedResults.podcasts.isNotEmpty) ...[
                                const _Header('Podcasts'),
                                for (final show in displayedResults.podcasts)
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
