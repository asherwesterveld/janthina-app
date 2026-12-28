import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/discovery/discovery_service.dart';
import '../../core/downloads/download_manager.dart';
import '../../core/logging/app_logger.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/account_sheet.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/edge_safe_dismissible.dart';
import '../widgets/external_links.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/media_context_menu.dart';
import 'detail_screens.dart';

part 'search/search_matching.dart';
part 'search/search_results_view.dart';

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
  SearchCategory? _effectiveFilter;
  SearchResults _results = const SearchResults();
  DiscoveryBundle _discovery = const DiscoveryBundle();
  List<String> _recentQueries = const [];
  List<RecentSearchSelection> _recentSelections = const [];

  void _setFilter(SearchCategory? cat) {
    setState(() => _filter = cat);
  }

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
      unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.show'));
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
    final requested =
        ref
            .read(mediaRequestsProvider.notifier)
            .findMatch(
              externalId: externalId ?? itemKey,
              title: title,
              artist: artist,
            ) !=
        null;
    final l10n = l10nOf(context);
    return IconButton(
      tooltip: requested
          ? l10n.searchRequestedToggleTooltip
          : l10n.commonRequest,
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
      unawaited(_runSearch(value.trim()));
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
    final visibility = ref.read(effectiveMediaVisibilityProvider);
    var podDone = !visibility.showPodcasts;

    if (jf.isAuthenticated) {
      unawaited(
        jf
            .search(query)
            .then((jfRes) {
              if (!mounted || gen != _searchGen) return;
              jfDone = true;
              setState(() {
                _results = SearchResults(
                  songs: jfRes.songs.isNotEmpty ? jfRes.songs : _results.songs,
                  albums: jfRes.albums.isNotEmpty
                      ? jfRes.albums
                      : _results.albums,
                  artists: jfRes.artists.isNotEmpty
                      ? jfRes.artists
                      : _results.artists,
                  audiobooks: jfRes.audiobooks.isNotEmpty
                      ? jfRes.audiobooks
                      : _results.audiobooks,
                  podcasts: _results.podcasts,
                );
                _loading = !(jfDone && podDone) && _results.isEmpty;
              });
            })
            .catchError((Object e) {
              AppLogger.instance.log('Jellyfin search failed: $e', level: 'W');
              if (!mounted || gen != _searchGen) return;
              jfDone = true;
              setState(
                () => _loading = !(jfDone && podDone) && _results.isEmpty,
              );
            }),
      );
    }

    if (visibility.showPodcasts) {
      unawaited(
        podcastSvc
            .searchPodcasts(query)
            .then((podRes) {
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
            })
            .catchError((Object e) {
              AppLogger.instance.log('Podcast search failed: $e', level: 'W');
              if (!mounted || gen != _searchGen) return;
              podDone = true;
              setState(
                () => _loading = !(jfDone && podDone) && _results.isEmpty,
              );
            }),
      );
    }

    if (visibility.showMusic) {
      unawaited(
        ref
            .read(discoveryServiceProvider)
            .searchAll(query)
            .then((bundle) {
              if (!mounted || gen != _searchGen) return;
              setState(() => _discovery = bundle);
            })
            .catchError((Object e) {
              AppLogger.instance.log('Discovery search failed: $e', level: 'D');
            }),
      );
    } else {
      setState(() => _discovery = const DiscoveryBundle());
    }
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
          unawaited(ref.read(audioHandlerProvider).playQueue([track]));
        }
      case RecentSelectionKind.album:
      case RecentSelectionKind.book:
        final album = _albumFromPayload(item.payload);
        unawaited(
          Navigator.push(
            context,
            buildZoomFadeRoute(AlbumDetailScreen(album: album)),
          ),
        );
      case RecentSelectionKind.artist:
        final artist = _artistFromPayload(item.payload);
        unawaited(
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ArtistDetailScreen(artist: artist),
            ),
          ),
        );
      case RecentSelectionKind.podcast:
        final show = PodcastShow.fromJson(item.payload);
        unawaited(
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PodcastDetailScreen(show: show),
            ),
          ),
        );
    }
  }

  void _dismissKeyboard() {
    if (_focusNode.hasFocus) _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final query = _ctrl.text.trim();
    final subs = ref.watch(podcastsProvider);
    final settings = ref.watch(settingsProvider);
    final visibility = ref.watch(effectiveMediaVisibilityProvider);
    final offlineMode = settings.offlineMode;
    final dlState = ref.watch(downloadsProvider);
    final l10n = l10nOf(context);

    final searchCategories = <(SearchCategory, String)>[
      if (visibility.showMusic) ...[
        (SearchCategory.songs, l10n.commonSongs),
        (SearchCategory.albums, l10n.commonAlbums),
        (SearchCategory.artists, l10n.commonArtists),
      ],
      if (visibility.showAudiobooks)
        (SearchCategory.books, l10n.commonBooks),
      if (visibility.showPodcasts)
        (SearchCategory.podcasts, l10n.commonPodcasts),
    ];
    _effectiveFilter = searchCategories.length == 1
        ? searchCategories.single.$1
        : _filter;
    if (_filter != null && !searchCategories.any((e) => e.$1 == _filter)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _filter != null &&
            !searchCategories.any((e) => e.$1 == _filter)) {
          setState(() => _filter = null);
        }
      });
    }

    final hideExternal = offlineMode || _libraryOnly;
    final subFeedUrls = subs.map((s) => s.feedUrl).toSet();
    final baseResults = offlineMode
        ? _buildOfflineSearchResults(
            query,
            _results,
            dlState.items.values,
            subs,
          )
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
    final displayedResults = SearchResults(
      songs: visibility.showMusic ? baseResults.songs : const [],
      albums: visibility.showMusic ? baseResults.albums : const [],
      artists: visibility.showMusic ? baseResults.artists : const [],
      audiobooks: visibility.showAudiobooks ? baseResults.audiobooks : const [],
      podcasts: visibility.showPodcasts ? baseResults.podcasts : const [],
    );

    final unownedTracks = hideExternal
        ? const <DiscoveryTrack>[]
        : _discovery.tracks
              .where(
                (d) => !displayedResults.songs.any(
                  (s) =>
                      s.title.toLowerCase() == d.title.toLowerCase() &&
                      s.artist.toLowerCase().contains(d.artist.toLowerCase()),
                ),
              )
              .toList();
    final unownedAudioTracks = unownedTracks
        .map((d) => d.toPreviewAudioTrack())
        .toList();
    final unownedAlbums = hideExternal
        ? const <AlbumItem>[]
        : _discovery.albums
              .where(
                (a) => !displayedResults.albums.any(
                  (owned) =>
                      owned.title.toLowerCase() == a.title.toLowerCase() &&
                      owned.artist.toLowerCase().contains(
                        a.artist.toLowerCase(),
                      ),
                ),
              )
              .toList();
    final unownedArtists = hideExternal
        ? const <ArtistItem>[]
        : _discovery.artists
              .where(
                (a) => !displayedResults.artists.any(
                  (owned) => owned.name.toLowerCase() == a.name.toLowerCase(),
                ),
              )
              .toList();
    final unownedBooks = hideExternal
        ? const <AlbumItem>[]
        : _discovery.audiobooks
              .where(
                (b) => !displayedResults.audiobooks.any(
                  (owned) => owned.title.toLowerCase() == b.title.toLowerCase(),
                ),
              )
              .toList();
    final hasAnyDiscovery =
        unownedTracks.isNotEmpty ||
        unownedAlbums.isNotEmpty ||
        unownedArtists.isNotEmpty ||
        unownedBooks.isNotEmpty;

    final liquidGlass = watchLiquidGlassUi(ref);
    final scheme = Theme.of(context).colorScheme;
    final searchField = TextField(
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
        filled: !liquidGlass,
        fillColor: liquidGlass ? AppTheme.transparent : null,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 8,
        ),
        hintText: _libraryOnly
            ? l10n.searchHintLibraryOnly
            : l10n.searchHintAll,
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 36,
          minHeight: 38,
        ),
        suffixIcon: query.isNotEmpty
            ? IconButton(
                tooltip: l10n.searchClearTooltip,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _ctrl.clear();
                  _onQueryChanged('');
                  _focusNode.requestFocus();
                },
              )
            : null,
      ),
    );
    return Column(
      children: [
        Stack(
          children: [
            if (liquidGlass)
              const Positioned.fill(child: LiquidGlassTopEdgeFade()),
            SafeArea(
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                      child: Row(
                        children: [
                          Listener(
                            behavior: HitTestBehavior.translucent,
                            onPointerDown: (_) => _dismissKeyboard(),
                            child: AccountAvatarButton(
                              onOpenLogin: widget.onOpenLogin ?? () {},
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 38),
                              child: liquidGlass
                                  ? LiquidGlassSurface(
                                      radius: 999,
                                      child: searchField,
                                    )
                                  : searchField,
                            ),
                          ),
                          const SizedBox(width: 4),
                          LiquidGlassIconButton(
                            enabled: liquidGlass,
                            visualSize: 38,
                            iconSize: 19,
                            active: _libraryOnly,
                            icon: _libraryOnly
                                ? Icons.library_music_rounded
                                : Icons.library_music_outlined,
                            tooltip: _libraryOnly
                                ? l10n.searchLibraryOnlyActiveTooltip
                                : l10n.searchLibraryOnlyTooltip,
                            iconColor: _libraryOnly ? scheme.primary : null,
                            onPressed: () {
                              _dismissKeyboard();
                              setState(() => _libraryOnly = !_libraryOnly);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (query.startsWith('http://') ||
                      query.startsWith('https://'))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: LiquidGlassCard(
                        enabled: liquidGlass,
                        child: ListTile(
                          leading: const Icon(Icons.rss_feed_rounded),
                          title: Text(l10n.searchSubscribeRssTitle),
                          subtitle: Text(
                            query,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: LiquidGlassButton(
                            enabled: liquidGlass,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            onPressed: () async {
                              try {
                                final feed = await ref
                                    .read(podcastsProvider.notifier)
                                    .subscribeByUrl(query);
                                final show = feed.show;
                                if (context.mounted && show != null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    buildLiquidGlassSnackBar(
                                      context,
                                      liquidGlass: liquidGlass,
                                      message: l10nOf(context)
                                          .searchSubscribedTo(show.title),
                                    ),
                                  );
                                  unawaited(
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            PodcastDetailScreen(show: show),
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                AppLogger.instance.log(
                                  'RSS subscribe failed: $e',
                                  level: 'W',
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    buildLiquidGlassSnackBar(
                                      context,
                                      liquidGlass: liquidGlass,
                                      message: l10nOf(context)
                                          .searchCouldNotParseRss('$e'),
                                    ),
                                  );
                                }
                              }
                            },
                            label: Text(l10n.commonAdd),
                          ),
                        ),
                      ),
                    ),
                  if (query.isNotEmpty && searchCategories.length > 1)
                    Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerDown: (_) => _dismissKeyboard(),
                      child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: EdgeInsets.fromLTRB(
                                16,
                                2,
                                _filter != null ? 2 : 16,
                                4,
                              ),
                              child: Row(
                                children: [
                                  if (searchCategories.length > 1)
                                    for (final (i, entry)
                                        in searchCategories.indexed) ...[
                                      if (i > 0) const SizedBox(width: 8),
                                      liquidGlass
                                          ? LiquidGlassPill(
                                              label: entry.$2,
                                              selected: _filter == entry.$1,
                                              onTap: () => setState(
                                                () => _filter =
                                                    _filter == entry.$1
                                                    ? null
                                                    : entry.$1,
                                              ),
                                            )
                                          : FilterChip(
                                              label: Text(entry.$2),
                                              selected: _filter == entry.$1,
                                              showCheckmark: false,
                                              selectedColor: scheme.primary,
                                              labelStyle: TextStyle(
                                                color: _filter == entry.$1
                                                    ? scheme.onPrimary
                                                    : scheme.onSurface,
                                                fontWeight: _filter == entry.$1
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                              ),
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize.padded,
                                              onSelected: (_) => setState(
                                                () => _filter =
                                                    _filter == entry.$1
                                                    ? null
                                                    : entry.$1,
                                              ),
                                            ),
                                    ],
                                ],
                              ),
                            ),
                          ),
                          if (_filter != null)
                            LiquidGlassIconButton(
                              enabled: liquidGlass,
                              tooltip: l10n.searchClearFilterTooltip,
                              onPressed: () => setState(() => _filter = null),
                              icon: Icons.close_rounded,
                            ),
                        ],
                      ),
                    ),
                    ),
                ],
              ),
            ),
          ],
        ),
        Expanded(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _dismissKeyboard(),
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
                              ? l10n.searchNoOfflineMatches(query)
                              : l10n.searchNoMatches(query),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                        if (offlineMode) ...[
                          const SizedBox(height: 16),
                          LiquidGlassButton(
                            enabled: liquidGlass,
                            style: LiquidGlassButtonStyle.tonal,
                            icon: const Icon(Icons.cloud_off_rounded),
                            label: Text(l10n.homeTurnOffOfflineMode),
                            onPressed: () {
                              unawaited(
                                ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      settings.copyWith(offlineMode: false),
                                    ),
                              );
                              unawaited(_runSearch(query));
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
        ),
      ],
    );
  }
}
