import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/discovery/discovery_service.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/account_sheet.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/edge_safe_dismissible.dart';
import '../widgets/external_links.dart';
import '../widgets/media_context_menu.dart';
import 'detail_screens.dart';

const double _kSearchRowHeight = 68.0;

enum SearchCategory { songs, albums, artists, books, podcasts }

class SearchMatchCandidate {
  const SearchMatchCandidate({
    required this.primary,
    this.secondary = '',
    required this.owned,
  });

  final String primary;
  final String secondary;
  final bool owned;
}

double scoreSearchCandidate(String query, SearchMatchCandidate c) {
  final q = query.trim().toLowerCase();
  final p = c.primary.trim().toLowerCase();
  final s = c.secondary.trim().toLowerCase();
  if (q.isEmpty) return c.owned ? 30.0 : 0.0;

  double matchScore = 0.0;
  if (p == q) {
    matchScore = 100.0;
  } else if (p.startsWith(q)) {
    matchScore = 75.0;
  } else if (p.contains(' $q')) {
    matchScore = 55.0;
  } else {
    final substringScore = p.contains(q) ? 35.0 : 0.0;
    final tokens =
        q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.length > 1) {
      final combined = '$p $s';
      final matched = tokens.where(combined.contains).length;
      final ratio = matched / tokens.length;
      final tokenScore =
          50.0 * ratio + (matched == tokens.length ? 15.0 : 0.0);
      matchScore = math.max(substringScore, tokenScore);
    } else {
      matchScore = substringScore;
    }
  }

  if (matchScore == 0.0) {
    matchScore = s.contains(q) ? 20.0 : 5.0;
  }
  return matchScore + (c.owned ? 30.0 : 0.0);
}

List<SearchCategory> rankSearchCategories(
  String query,
  Map<SearchCategory, List<SearchMatchCandidate>> byCategory,
) {
  final scored = <(SearchCategory, double)>[];
  for (final cat in SearchCategory.values) {
    final list = byCategory[cat];
    if (list == null || list.isEmpty) continue;
    final scores = list
        .map((c) => scoreSearchCandidate(query, c))
        .toList()
      ..sort((a, b) => b.compareTo(a));
    final top = scores[0];
    final second = scores.length > 1 ? scores[1] : 0.0;
    final third = scores.length > 2 ? scores[2] : 0.0;
    scored.add((cat, top + 0.12 * second + 0.06 * third));
  }
  scored.sort((a, b) {
    final cmp = b.$2.compareTo(a.$2);
    if (cmp != 0) return cmp;
    return a.$1.index.compareTo(b.$1.index);
  });
  return [for (final entry in scored) entry.$1];
}

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    this.tabIndexListenable,
    this.focusTickListenable,
    this.onOpenLogin,
  });

  final ValueListenable<int>? tabIndexListenable;
  final ValueListenable<int>? focusTickListenable;
  final VoidCallback? onOpenLogin;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;
  bool _loading = false;
  bool _libraryOnly = false;
  SearchCategory? _filter;
  SearchResults _results = const SearchResults();
  DiscoveryBundle _discovery = const DiscoveryBundle();
  List<String> _recentQueries = const [];
  List<RecentSearchSelection> _recentSelections = const [];

  @override
  void initState() {
    super.initState();
    final storage = ref.read(appStorageProvider);
    _recentQueries = storage.loadRecentSearchQueries();
    _recentSelections = storage.loadRecentSearchSelections();
    widget.tabIndexListenable?.addListener(_handleTabOrFocusChange);
    widget.focusTickListenable?.addListener(_handleTabOrFocusChange);
    if (widget.tabIndexListenable?.value == 1) {
      _requestSearchKeyboard();
    }
  }

  void _handleTabOrFocusChange() {
    if (!mounted) return;
    if (widget.tabIndexListenable?.value == 1) {
      _requestSearchKeyboard();
    } else {
      _focusNode.unfocus();
    }
  }

  void _requestSearchKeyboard() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.tabIndexListenable != null &&
          widget.tabIndexListenable!.value != 1) {
        return;
      }
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      _focusNode.requestFocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    });
  }

  void _refreshRecents() {
    final storage = ref.read(appStorageProvider);
    if (!mounted) return;
    setState(() {
      _recentQueries = storage.loadRecentSearchQueries();
      _recentSelections = storage.loadRecentSearchSelections();
    });
  }

  Future<void> _recordQuery(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    await ref.read(appStorageProvider).addRecentSearchQuery(q);
    _refreshRecents();
  }

  Future<void> _recordSelection(RecentSearchSelection item) async {
    final q = _ctrl.text.trim();
    final storage = ref.read(appStorageProvider);
    if (q.isNotEmpty) {
      await storage.addRecentSearchQuery(q);
    }
    await storage.addRecentSearchSelection(item);
    _refreshRecents();
  }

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
    widget.tabIndexListenable?.removeListener(_handleTabOrFocusChange);
    widget.focusTickListenable?.removeListener(_handleTabOrFocusChange);
    _debounce?.cancel();
    _focusNode.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      _searchGen++;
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

    final hideExternal = offlineMode || _libraryOnly;
    final subFeedUrls = subs.map((s) => s.feedUrl).toSet();
    final displayedResults = offlineMode
        ? _buildOfflineSearchResults(query, _results, dlState.items.values, subs)
        : (_libraryOnly
            ? SearchResults(
                songs: _results.songs,
                albums: _results.albums,
                artists: _results.artists,
                audiobooks: _results.audiobooks,
                podcasts: _results.podcasts
                    .where((p) => subFeedUrls.contains(p.feedUrl))
                    .toList(),
              )
            : _results);

    final unownedTracks = hideExternal
        ? const <DiscoveryTrack>[]
        : _discovery.tracks
            .where((d) => !displayedResults.songs.any((s) =>
                s.title.toLowerCase() == d.title.toLowerCase() &&
                s.artist.toLowerCase().contains(d.artist.toLowerCase())))
            .toList();
    final unownedAudioTracks =
        unownedTracks.map((d) => d.toPreviewAudioTrack()).toList();
    final unownedAlbums = hideExternal
        ? const <AlbumItem>[]
        : _discovery.albums
            .where((a) => !displayedResults.albums.any((owned) =>
                owned.title.toLowerCase() == a.title.toLowerCase() &&
                owned.artist.toLowerCase().contains(a.artist.toLowerCase())))
            .toList();
    final unownedArtists = hideExternal
        ? const <ArtistItem>[]
        : _discovery.artists
            .where((a) => !displayedResults.artists.any(
                (owned) => owned.name.toLowerCase() == a.name.toLowerCase()))
            .toList();
    final unownedBooks = hideExternal
        ? const <AlbumItem>[]
        : _discovery.audiobooks
            .where((b) => !displayedResults.audiobooks.any(
                (owned) => owned.title.toLowerCase() == b.title.toLowerCase()))
            .toList();
    final hasAnyDiscovery = unownedTracks.isNotEmpty ||
        unownedAlbums.isNotEmpty ||
        unownedArtists.isNotEmpty ||
        unownedBooks.isNotEmpty;

    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
              child: Row(
                children: [
                  AccountAvatarButton(
                    onOpenLogin: widget.onOpenLogin ?? () {},
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 34,
                      child: TextField(
                        controller: _ctrl,
                        focusNode: _focusNode,
                        onChanged: _onQueryChanged,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (q) {
                          unawaited(_recordQuery(q));
                          unawaited(_runSearch(q));
                        },
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                          ),
                          hintText: _libraryOnly
                              ? 'Search your library...'
                              : 'Songs, albums, podcasts, or RSS URL...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 34,
                          ),
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _ctrl.clear();
                                    _onQueryChanged('');
                                    _focusNode.requestFocus();
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    tooltip: _libraryOnly
                        ? 'Searching library only'
                        : 'Search library only',
                    style: _libraryOnly
                        ? IconButton.styleFrom(
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.primary,
                          )
                        : null,
                    icon: Icon(
                      _libraryOnly
                          ? Icons.library_music_rounded
                          : Icons.library_music_outlined,
                      size: 20,
                    ),
                    onPressed: () =>
                        setState(() => _libraryOnly = !_libraryOnly),
                  ),
                ],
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
          if (query.isNotEmpty)
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        2,
                        _filter != null ? 2 : 16,
                        4,
                      ),
                      itemCount: 5,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        const entries = [
                          (SearchCategory.songs, 'Songs'),
                          (SearchCategory.albums, 'Albums'),
                          (SearchCategory.artists, 'Artists'),
                          (SearchCategory.books, 'Books'),
                          (SearchCategory.podcasts, 'Podcasts'),
                        ];
                        final entry = entries[i];
                        final selected = _filter == entry.$1;
                        return FilterChip(
                          label: Text(entry.$2),
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: scheme.primary,
                          labelStyle: TextStyle(
                            color: selected ? Colors.black : scheme.onSurface,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) => setState(
                            () => _filter = selected ? null : entry.$1,
                          ),
                        );
                      },
                    ),
                  ),
                  if (_filter != null)
                    IconButton(
                      tooltip: 'Clear filter',
                      onPressed: () => setState(() => _filter = null),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : query.isEmpty
                    ? _buildRecentSearchesBody(context)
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
                        : _buildResultsList(
                            context: context,
                            query: query,
                            displayedResults: displayedResults,
                            unownedTracks: unownedTracks,
                            unownedAudioTracks: unownedAudioTracks,
                            unownedAlbums: unownedAlbums,
                            unownedArtists: unownedArtists,
                            unownedBooks: unownedBooks,
                            subs: subs,
                          ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _trackToPayload(AudioTrack t) => {
        'id': t.id,
        'title': t.title,
        'artist': t.artist,
        'album': t.album,
        'albumId': t.albumId,
        'artistId': t.artistId,
        'source': t.source.name,
        'externalUrl': t.externalUrl,
        'artworkUrl': t.artworkUrl,
        'durationMs': t.duration.inMilliseconds,
        'kind': t.kind.name,
      };

  AudioTrack _trackFromPayload(Map<String, dynamic> p) {
    final srcName = (p['source'] as String?) ?? 'jellyfin';
    final kindName = (p['kind'] as String?) ?? 'music';
    return AudioTrack(
      id: (p['id'] as String?) ?? '',
      title: (p['title'] as String?) ?? '',
      artist: (p['artist'] as String?) ?? '',
      album: p['album'] as String?,
      albumId: p['albumId'] as String?,
      artistId: p['artistId'] as String?,
      source: MediaSource.values.firstWhere(
        (e) => e.name == srcName,
        orElse: () => MediaSource.jellyfin,
      ),
      externalUrl: p['externalUrl'] as String?,
      artworkUrl: p['artworkUrl'] as String?,
      duration: Duration(milliseconds: (p['durationMs'] as int?) ?? 0),
      kind: MediaKind.values.firstWhere(
        (e) => e.name == kindName,
        orElse: () => MediaKind.music,
      ),
    );
  }

  Map<String, dynamic> _albumToPayload(AlbumItem a) => {
        'id': a.id,
        'title': a.title,
        'artist': a.artist,
        'artistId': a.artistId,
        'artworkUrl': a.artworkUrl,
        'source': a.source.name,
        'year': a.year,
        'kind': a.kind.name,
        'recordType': a.recordType,
      };

  AlbumItem _albumFromPayload(Map<String, dynamic> p) {
    final srcName = (p['source'] as String?) ?? 'jellyfin';
    final kindName = (p['kind'] as String?) ?? 'music';
    return AlbumItem(
      id: (p['id'] as String?) ?? '',
      title: (p['title'] as String?) ?? '',
      artist: (p['artist'] as String?) ?? '',
      artistId: p['artistId'] as String?,
      artworkUrl: p['artworkUrl'] as String?,
      source: MediaSource.values.firstWhere(
        (e) => e.name == srcName,
        orElse: () => MediaSource.jellyfin,
      ),
      year: p['year'] as int?,
      kind: MediaKind.values.firstWhere(
        (e) => e.name == kindName,
        orElse: () => MediaKind.music,
      ),
      recordType: p['recordType'] as String?,
    );
  }

  Map<String, dynamic> _artistToPayload(ArtistItem a) => {
        'id': a.id,
        'name': a.name,
        'source': a.source.name,
        'artworkUrl': a.artworkUrl,
        'albumCount': a.albumCount,
      };

  ArtistItem _artistFromPayload(Map<String, dynamic> p) {
    final srcName = (p['source'] as String?) ?? 'jellyfin';
    return ArtistItem(
      id: (p['id'] as String?) ?? '',
      name: (p['name'] as String?) ?? '',
      source: MediaSource.values.firstWhere(
        (e) => e.name == srcName,
        orElse: () => MediaSource.jellyfin,
      ),
      artworkUrl: p['artworkUrl'] as String?,
      albumCount: p['albumCount'] as int?,
    );
  }

  void _openRecentSelection(RecentSearchSelection item) {
    _focusNode.unfocus();
    unawaited(_recordSelection(item));
    switch (item.kind) {
      case RecentSelectionKind.song:
        final track = _trackFromPayload(item.payload);
        if (track.isOwned) {
          unawaited(playTrackWithRadio(ref, track));
        } else {
          unawaited(
            ref.read(audioHandlerProvider).playQueue([track]),
          );
        }
      case RecentSelectionKind.album:
      case RecentSelectionKind.book:
        final album = _albumFromPayload(item.payload);
        Navigator.push(
          context,
          buildZoomFadeRoute(AlbumDetailScreen(album: album)),
        );
      case RecentSelectionKind.artist:
        final artist = _artistFromPayload(item.payload);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ArtistDetailScreen(artist: artist),
          ),
        );
      case RecentSelectionKind.podcast:
        final show = PodcastShow.fromJson(item.payload);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PodcastDetailScreen(show: show),
          ),
        );
    }
  }

  Widget _buildRecentSearchesBody(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_recentSelections.isEmpty && _recentQueries.isEmpty) {
      return Center(
        child: Text(
          'Search your Jellyfin library or discover podcasts',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.only(
        bottom: 160 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
          child: Row(
            children: [
              Text(
                'Recent searches',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () async {
                  final storage = ref.read(appStorageProvider);
                  await storage.clearRecentSearchQueries();
                  await storage.clearRecentSearchSelections();
                  _refreshRecents();
                },
                child: const Text('Clear'),
              ),
            ],
          ),
        ),
        if (_recentSelections.isNotEmpty) ...[
          SizedBox(
            height: 142,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _recentSelections.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final item = _recentSelections[i];
                final isArtist = item.kind == RecentSelectionKind.artist;
                final mediaKind = switch (item.kind) {
                  RecentSelectionKind.book => MediaKind.audiobook,
                  RecentSelectionKind.podcast => MediaKind.podcast,
                  _ => MediaKind.music,
                };
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _openRecentSelection(item),
                  onLongPress: () async {
                    await ref
                        .read(appStorageProvider)
                        .removeRecentSearchSelection(item.kind, item.id);
                    _refreshRecents();
                  },
                  child: SizedBox(
                    width: 104,
                    child: Column(
                      crossAxisAlignment: isArtist
                          ? CrossAxisAlignment.center
                          : CrossAxisAlignment.start,
                      children: [
                        GrayscaleIf(
                          enabled: item.isUnowned,
                          child: ArtworkImage(
                            url: item.artworkUrl,
                            size: 104,
                            circular: isArtist,
                            kind: mediaKind,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign:
                              isArtist ? TextAlign.center : TextAlign.start,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (final q in _recentQueries)
          ListTile(
            leading: Icon(
              Icons.history_rounded,
              color: scheme.onSurfaceVariant,
            ),
            title: Text(
              q,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: 'Fill search',
              icon: Icon(
                Icons.north_west_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              onPressed: () {
                _ctrl.value = TextEditingValue(
                  text: q,
                  selection: TextSelection.collapsed(offset: q.length),
                );
                _onQueryChanged(q);
                _focusNode.requestFocus();
              },
            ),
            onTap: () {
              _focusNode.unfocus();
              _ctrl.value = TextEditingValue(
                text: q,
                selection: TextSelection.collapsed(offset: q.length),
              );
              unawaited(_recordQuery(q));
              unawaited(_runSearch(q));
            },
            onLongPress: () async {
              await ref.read(appStorageProvider).removeRecentSearchQuery(q);
              _refreshRecents();
            },
          ),
      ],
    );
  }

  Widget _wrapFilteredQueueSwipe({
    required Key key,
    required Widget child,
    required Future<void> Function() onPlayNext,
    required Future<void> Function() onAddToQueue,
  }) {
    if (_filter == null) return child;
    const rightTint = Color(0xFFF59E0B);
    const leftTint = Color(0xFF3B82F6);
    return EdgeSafeDismissible(
      key: key,
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 16),
        color: rightTint.withValues(alpha: 0.2),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.playlist_play_rounded, color: rightTint),
            SizedBox(width: 8),
            Text(
              'Play next',
              style: TextStyle(color: rightTint, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: leftTint.withValues(alpha: 0.2),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Add to queue',
              style: TextStyle(color: leftTint, fontWeight: FontWeight.w600),
            ),
            SizedBox(width: 8),
            Icon(Icons.queue_music_rounded, color: leftTint),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        unawaited(HapticFeedback.lightImpact());
        if (direction == DismissDirection.startToEnd) {
          await onPlayNext();
        } else {
          await onAddToQueue();
        }
        return false;
      },
      child: child,
    );
  }

  Widget _buildResultsList({
    required BuildContext context,
    required String query,
    required SearchResults displayedResults,
    required List<DiscoveryTrack> unownedTracks,
    required List<AudioTrack> unownedAudioTracks,
    required List<AlbumItem> unownedAlbums,
    required List<ArtistItem> unownedArtists,
    required List<AlbumItem> unownedBooks,
    required List<PodcastShow> subs,
  }) {
    final tilePadding = _filter == null
        ? EdgeInsets.zero
        : const EdgeInsets.symmetric(horizontal: 16);

    final songTiles = <Widget>[
      for (final song in displayedResults.songs)
        _wrapFilteredQueueSwipe(
          key: ValueKey('search_swipe_song_${song.id}'),
          onPlayNext: () async {
            await ref.read(audioHandlerProvider).enqueueNext(song);
            if (context.mounted) {
              showAppToast(context, ref, 'Playing "${song.title}" next');
            }
          },
          onAddToQueue: () async {
            await ref.read(audioHandlerProvider).enqueueLast(song);
            if (context.mounted) {
              showAppToast(context, ref, 'Added "${song.title}" to queue');
            }
          },
          child: ListTile(
            contentPadding: tilePadding,
            leading: ArtworkImage(url: song.artworkUrl, size: 48),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              song.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              icon: const Icon(Icons.more_vert_rounded, size: 20),
              onPressed: () => showMediaContextMenu(
                context,
                ref,
                MediaMenuTarget.track(song),
              ),
            ),
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.track(song),
            ),
            onTap: () {
              _focusNode.unfocus();
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: song.id,
                    kind: RecentSelectionKind.song,
                    title: song.title,
                    subtitle: song.artist,
                    artworkUrl: song.artworkUrl,
                    payload: _trackToPayload(song),
                  ),
                ),
              );
              unawaited(playTrackWithRadio(ref, song));
            },
          ),
        ),
      for (var i = 0; i < unownedTracks.length; i++)
        GrayscaleIf(
          enabled: true,
          child: ListTile(
            contentPadding: tilePadding,
            leading: ArtworkImage(url: unownedTracks[i].artworkUrl, size: 48),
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
                  externalId: unownedAudioTracks[i].id,
                  sourceUrl: unownedAudioTracks[i].externalUrl,
                ),
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded, size: 20),
                  onPressed: () => showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.track(unownedAudioTracks[i]),
                  ),
                ),
              ],
            ),
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.track(unownedAudioTracks[i]),
            ),
            onTap: () {
              _focusNode.unfocus();
              final t = unownedAudioTracks[i];
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: t.id,
                    kind: RecentSelectionKind.song,
                    title: t.title,
                    subtitle: t.artist,
                    artworkUrl: t.artworkUrl,
                    isUnowned: true,
                    payload: _trackToPayload(t),
                  ),
                ),
              );
              unawaited(
                ref
                    .read(audioHandlerProvider)
                    .playQueue(unownedAudioTracks, initialIndex: i),
              );
            },
          ),
        ),
    ];

    final albumTiles = <Widget>[
      for (final album in displayedResults.albums)
        _wrapFilteredQueueSwipe(
          key: ValueKey('search_swipe_album_${album.id}'),
          onPlayNext: () async {
            final tracks =
                await ref.read(libraryRepositoryProvider).getAlbumTracks(album.id);
            for (final t in tracks.reversed) {
              await ref.read(audioHandlerProvider).enqueueNext(t);
            }
            if (context.mounted) {
              showAppToast(context, ref, 'Playing "${album.title}" next');
            }
          },
          onAddToQueue: () async {
            final tracks =
                await ref.read(libraryRepositoryProvider).getAlbumTracks(album.id);
            await ref.read(audioHandlerProvider).enqueueAllLast(tracks);
            if (context.mounted) {
              showAppToast(context, ref, 'Added "${album.title}" to queue');
            }
          },
          child: ListTile(
            contentPadding: tilePadding,
            leading: Hero(
              tag: 'search_album_${album.id}',
              child: ArtworkImage(url: album.artworkUrl, size: 48),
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
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.album(album),
            ),
            onTap: () {
            _focusNode.unfocus();
            unawaited(
              _recordSelection(
                RecentSearchSelection(
                  id: album.id,
                  kind: RecentSelectionKind.album,
                  title: album.title,
                  subtitle: album.artist,
                  artworkUrl: album.artworkUrl,
                  payload: _albumToPayload(album),
                ),
              ),
            );
            Navigator.push(
              context,
              buildZoomFadeRoute(
                AlbumDetailScreen(
                  album: album,
                  heroTag: 'search_album_${album.id}',
                ),
              ),
            );
          },
        ),
        ),
      for (final album in unownedAlbums)
        GrayscaleIf(
          enabled: true,
          child: ListTile(
            contentPadding: tilePadding,
            leading: Hero(
              tag: 'search_album_${album.id}',
              child: ArtworkImage(url: album.artworkUrl, size: 48),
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
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.album(album),
            ),
            onTap: () {
              _focusNode.unfocus();
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: album.id,
                    kind: RecentSelectionKind.album,
                    title: album.title,
                    subtitle: album.artist,
                    artworkUrl: album.artworkUrl,
                    isUnowned: true,
                    payload: _albumToPayload(album),
                  ),
                ),
              );
              Navigator.push(
                context,
                buildZoomFadeRoute(
                  AlbumDetailScreen(
                    album: album,
                    heroTag: 'search_album_${album.id}',
                  ),
                ),
              );
            },
          ),
        ),
    ];

    final artistTiles = <Widget>[
      for (final artist in displayedResults.artists)
        ListTile(
          contentPadding: tilePadding,
          leading: ArtworkImage(
            url: artist.artworkUrl,
            size: 48,
            circular: true,
          ),
          title: Text(
            artist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onLongPress: () => showMediaContextMenu(
            context,
            ref,
            MediaMenuTarget.artist(artist),
          ),
          onTap: () {
            _focusNode.unfocus();
            unawaited(
              _recordSelection(
                RecentSearchSelection(
                  id: artist.id,
                  kind: RecentSelectionKind.artist,
                  title: artist.name,
                  artworkUrl: artist.artworkUrl,
                  payload: _artistToPayload(artist),
                ),
              ),
            );
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ArtistDetailScreen(artist: artist),
              ),
            );
          },
        ),
      for (final artist in unownedArtists)
        GrayscaleIf(
          enabled: true,
          child: ListTile(
            contentPadding: tilePadding,
            leading: ArtworkImage(
              url: artist.artworkUrl,
              size: 48,
              circular: true,
            ),
            title: Text(
              artist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _buildRequestIconButton(
              itemKey: artist.id,
              title: artist.name,
              artist: artist.name,
              kind: 'artist',
              externalId: artist.id,
            ),
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.artist(artist),
            ),
            onTap: () {
              _focusNode.unfocus();
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: artist.id,
                    kind: RecentSelectionKind.artist,
                    title: artist.name,
                    artworkUrl: artist.artworkUrl,
                    isUnowned: true,
                    payload: _artistToPayload(artist),
                  ),
                ),
              );
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ArtistDetailScreen(artist: artist),
                ),
              );
            },
          ),
        ),
    ];

    final bookTiles = <Widget>[
      for (final book in displayedResults.audiobooks)
        _wrapFilteredQueueSwipe(
          key: ValueKey('search_swipe_book_${book.id}'),
          onPlayNext: () async {
            final tracks =
                await ref.read(libraryRepositoryProvider).getAlbumTracks(book.id);
            for (final t in tracks.reversed) {
              await ref.read(audioHandlerProvider).enqueueNext(t);
            }
            if (context.mounted) {
              showAppToast(context, ref, 'Playing "${book.title}" next');
            }
          },
          onAddToQueue: () async {
            final tracks =
                await ref.read(libraryRepositoryProvider).getAlbumTracks(book.id);
            await ref.read(audioHandlerProvider).enqueueAllLast(tracks);
            if (context.mounted) {
              showAppToast(context, ref, 'Added "${book.title}" to queue');
            }
          },
          child: ListTile(
            contentPadding: tilePadding,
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
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.album(book),
            ),
            onTap: () {
              _focusNode.unfocus();
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: book.id,
                    kind: RecentSelectionKind.book,
                    title: book.title,
                    subtitle: book.artist,
                    artworkUrl: book.artworkUrl,
                    payload: _albumToPayload(book),
                  ),
                ),
              );
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AlbumDetailScreen(album: book),
                ),
              );
            },
          ),
        ),
      for (final book in unownedBooks)
        GrayscaleIf(
          enabled: true,
          child: ListTile(
            contentPadding: tilePadding,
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
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.album(book),
            ),
            onTap: () {
              _focusNode.unfocus();
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: book.id,
                    kind: RecentSelectionKind.book,
                    title: book.title,
                    subtitle: book.artist,
                    artworkUrl: book.artworkUrl,
                    isUnowned: true,
                    payload: _albumToPayload(book),
                  ),
                ),
              );
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AlbumDetailScreen(album: book),
                ),
              );
            },
          ),
        ),
    ];

    final podcastTiles = <Widget>[
      for (final show in displayedResults.podcasts)
        ListTile(
          contentPadding: tilePadding,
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
              subs.any((s) => s.feedUrl == show.feedUrl)
                  ? Icons.check_circle_rounded
                  : Icons.add_circle_outline_rounded,
            ),
            onPressed: () {
              final notifier = ref.read(podcastsProvider.notifier);
              if (subs.any((s) => s.feedUrl == show.feedUrl)) {
                notifier.unsubscribe(show.feedUrl);
              } else {
                notifier.subscribe(show);
              }
            },
          ),
          onLongPress: () => showMediaContextMenu(
            context,
            ref,
            MediaMenuTarget.podcastShow(show),
          ),
          onTap: () {
            _focusNode.unfocus();
            unawaited(
              _recordSelection(
                RecentSearchSelection(
                  id: show.feedUrl,
                  kind: RecentSelectionKind.podcast,
                  title: show.title,
                  subtitle: show.author,
                  artworkUrl: show.artworkUrl,
                  payload: show.toJson(),
                ),
              ),
            );
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PodcastDetailScreen(show: show),
              ),
            );
          },
        ),
    ];

    final tilesByCategory = <SearchCategory, List<Widget>>{
      SearchCategory.songs: songTiles,
      SearchCategory.albums: albumTiles,
      SearchCategory.artists: artistTiles,
      SearchCategory.books: bookTiles,
      SearchCategory.podcasts: podcastTiles,
    };

    final titleByCategory = <SearchCategory, String>{
      SearchCategory.songs: 'Songs',
      SearchCategory.albums: 'Albums',
      SearchCategory.artists: 'Artists',
      SearchCategory.books: 'Books',
      SearchCategory.podcasts: 'Podcasts',
    };

    if (_filter != null) {
      final selected = _filter!;
      final tiles = tilesByCategory[selected] ?? const <Widget>[];
      if (tiles.isEmpty) {
        return Center(
          child: Text(
            'No ${titleByCategory[selected]!.toLowerCase()} matched "$query".',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        );
      }
      return ListView(
        padding: EdgeInsets.only(
        bottom: 160 + MediaQuery.viewInsetsOf(context).bottom,
      ),
        children: [
          _Header(titleByCategory[selected]!),
          for (final tile in tiles)
            SizedBox(height: _kSearchRowHeight, child: Center(child: tile)),
        ],
      );
    }

    final candidatesByCategory = <SearchCategory, List<SearchMatchCandidate>>{
      SearchCategory.songs: [
        for (final s in displayedResults.songs)
          SearchMatchCandidate(
            primary: s.title,
            secondary: s.artist,
            owned: true,
          ),
        for (final d in unownedTracks)
          SearchMatchCandidate(
            primary: d.title,
            secondary: d.artist,
            owned: false,
          ),
      ],
      SearchCategory.albums: [
        for (final a in displayedResults.albums)
          SearchMatchCandidate(
            primary: a.title,
            secondary: a.artist,
            owned: true,
          ),
        for (final a in unownedAlbums)
          SearchMatchCandidate(
            primary: a.title,
            secondary: a.artist,
            owned: false,
          ),
      ],
      SearchCategory.artists: [
        for (final a in displayedResults.artists)
          SearchMatchCandidate(primary: a.name, owned: true),
        for (final a in unownedArtists)
          SearchMatchCandidate(primary: a.name, owned: false),
      ],
      SearchCategory.books: [
        for (final b in displayedResults.audiobooks)
          SearchMatchCandidate(
            primary: b.title,
            secondary: b.artist,
            owned: true,
          ),
        for (final b in unownedBooks)
          SearchMatchCandidate(
            primary: b.title,
            secondary: b.artist,
            owned: false,
          ),
      ],
      SearchCategory.podcasts: [
        for (final p in displayedResults.podcasts)
          SearchMatchCandidate(
            primary: p.title,
            secondary: p.author,
            owned: subs.any((s) => s.feedUrl == p.feedUrl),
          ),
      ],
    };

    final orderedCategories = rankSearchCategories(query, candidatesByCategory);

    return ListView(
      padding: EdgeInsets.only(
        bottom: 160 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      children: [
        for (final cat in orderedCategories) ...[
          _Header(
            titleByCategory[cat]!,
            onTap: () => setState(() => _filter = cat),
          ),
          _SearchCategoryPager(
            key: ValueKey('pager_${cat.name}_${tilesByCategory[cat]!.length}'),
            items: tilesByCategory[cat]!,
          ),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title, {this.onTap});
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          if (onTap != null) ...[
            const Spacer(),
            Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

class _SearchCategoryPager extends StatefulWidget {
  const _SearchCategoryPager({super.key, required this.items});
  final List<Widget> items;

  @override
  State<_SearchCategoryPager> createState() => _SearchCategoryPagerState();
}

class _SearchCategoryPagerState extends State<_SearchCategoryPager> {
  static const int _rowsPerPage = 3;
  late PageController _controller;

  int get _pageCount => (widget.items.length / _rowsPerPage).ceil();

  @override
  void initState() {
    super.initState();
    _controller = PageController(
      viewportFraction: _pageCount > 1 ? 0.88 : 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant _SearchCategoryPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldMulti = (oldWidget.items.length / _rowsPerPage).ceil() > 1;
    final newMulti = _pageCount > 1;
    if (oldMulti != newMulti) {
      _controller.dispose();
      _controller = PageController(viewportFraction: newMulti ? 0.88 : 1.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibleRows =
        widget.items.length < _rowsPerPage ? widget.items.length : _rowsPerPage;
    if (visibleRows == 0) return const SizedBox.shrink();
    return SizedBox(
      height: visibleRows * _kSearchRowHeight,
      child: PageView.builder(
        controller: _controller,
        padEnds: false,
        itemCount: _pageCount,
        itemBuilder: (context, pageIndex) {
          final start = pageIndex * _rowsPerPage;
          final end = (start + _rowsPerPage).clamp(0, widget.items.length);
          final slice = widget.items.sublist(start, end);
          return Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Column(
              children: [
                for (final tile in slice)
                  SizedBox(
                    height: _kSearchRowHeight,
                    child: Center(child: tile),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
