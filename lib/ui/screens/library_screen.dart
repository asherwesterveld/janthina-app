import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/storage/app_database.dart' show Bookmark;
import '../../core/storage/library_db.dart' show EpisodeStateRecord, LibraryDb;
import '../theme/adaptive_layout.dart';
import '../widgets/account_sheet.dart';
import '../widgets/artwork_image.dart';
import '../widgets/edge_safe_dismissible.dart';
import '../widgets/external_links.dart';
import '../widgets/inline_undo_row.dart';
import '../widgets/media_context_menu.dart';
import '../widgets/media_track_tile.dart';
import '../widgets/podcast_episode_tile.dart';
import '../widgets/simple_input_dialog.dart';
import 'detail_screens.dart';

enum _LibraryScope { all, downloads, favorites, bookmarks, requests, dislikes }

enum _LibraryCategory {
  playlists,
  songs,
  albums,
  artists,
  books,
  authors,
  podcasts,
  episodes,
}

enum _LibrarySort {
  recentActivity,
  recentlyAdded,
  recentlyPlayed,
  aToZ,
  zToA,
  oldestFirst,
  newestFirst,
  releaseYearNewest,
  releaseYearOldest,
  artistAToZ,
  albumAToZ,
  durationLongest,
  durationShortest,
  mostItems,
}

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({
    super.key,
    required this.onOpenLogin,
    this.resetTickListenable,
  });

  final VoidCallback onOpenLogin;
  final ValueListenable<int>? resetTickListenable;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final ScrollController _scrollController = ScrollController();
  _LibraryScope _scope = _LibraryScope.all;
  _LibraryCategory? _category;
  final Map<String, _LibrarySort> _sortsByKey = {};
  final Map<String, bool> _gridByKey = {};

  String get _viewKey => '${_scope.name}:${_category?.name ?? 'all'}';

  _LibrarySort get _defaultSortForCurrentView =>
      _category == _LibraryCategory.episodes
          ? _LibrarySort.oldestFirst
          : _LibrarySort.recentActivity;

  _LibrarySort get _sort {
    final stored = _sortsByKey[_viewKey];
    if (stored != null && _sortsForCurrentView().contains(stored)) {
      return stored;
    }
    return _defaultSortForCurrentView;
  }

  bool get _isGridView => _gridByKey[_viewKey] ?? true;

  void _setSortForCurrentView(_LibrarySort next) {
    setState(() => _sortsByKey[_viewKey] = next);
    unawaited(ref.read(appStorageProvider).saveLibrarySort(_viewKey, next.name));
  }

  String? _currentItemCountLabel() {
    String fmt(int n, String singular, [String? plural]) {
      final numStr = NumberFormat.decimalPattern().format(n);
      final word = n == 1 ? singular : (plural ?? '${singular}s');
      return '$numStr $word';
    }

    final dlItems = ref.watch(downloadsProvider).items.values.toList();
    final dlIds = dlItems.map((d) => d.trackId).toSet();
    final downloadsOnly = _scope == _LibraryScope.downloads;

    if (_scope == _LibraryScope.favorites) {
      final favs = ref.watch(favoritesProvider);
      return fmt(favs.length, 'favorite');
    }
    if (_scope == _LibraryScope.bookmarks) {
      final marks = ref.watch(allBookmarksProvider).value;
      return marks == null ? null : fmt(marks.length, 'bookmark');
    }
    if (_scope == _LibraryScope.requests) {
      final reqs = ref.watch(mediaRequestsProvider);
      return fmt(reqs.length, 'request');
    }
    if (_scope == _LibraryScope.dislikes) {
      final ex = ref.watch(excludedRecommendationsProvider);
      return fmt(ex.length, 'dislike');
    }

    switch (_category) {
      case _LibraryCategory.songs:
        final count = downloadsOnly
            ? dlItems.where((d) => d.kind == MediaKind.music).length
            : (ref.watch(songsProvider).value ?? const <AudioTrack>[]).length;
        return fmt(count, 'song');
      case _LibraryCategory.albums:
        final rawAlbums =
            ref.watch(albumsProvider).value ?? const <AlbumItem>[];
        final count = downloadsOnly
            ? rawAlbums
                .where(
                  (a) =>
                      dlItems.any((d) => d.albumId == a.id || d.trackId == a.id),
                )
                .length
            : rawAlbums.length;
        return fmt(count, 'album');
      case _LibraryCategory.artists:
        final rawArtists =
            ref.watch(artistsProvider).value ?? const <ArtistItem>[];
        final count = downloadsOnly
            ? rawArtists
                .where(
                  (a) => dlItems.any(
                    (d) =>
                        d.artistId == a.id ||
                        d.artist.toLowerCase() == a.name.toLowerCase(),
                  ),
                )
                .length
            : rawArtists.length;
        return fmt(count, 'artist');
      case _LibraryCategory.playlists:
        final items =
            ref.watch(playlistsProvider).value ?? const <PlaylistItem>[];
        final filteredCount = downloadsOnly
            ? items.where((p) => dlIds.contains(p.id)).length
            : items.length;
        final favTracks = ref.watch(favoritesProvider);
        final includeFavs =
            !downloadsOnly || favTracks.any((t) => dlIds.contains(t.id));
        return fmt(filteredCount + (includeFavs ? 1 : 0), 'playlist');
      case _LibraryCategory.books:
        final items =
            (ref.watch(audiobooksProvider).value ?? const <AlbumItem>[])
                .where((b) => !downloadsOnly || dlIds.contains(b.id));
        return fmt(items.length, 'book');
      case _LibraryCategory.authors:
        final books =
            (ref.watch(audiobooksProvider).value ?? const <AlbumItem>[])
                .where((b) => !downloadsOnly || dlIds.contains(b.id))
                .toList();
        return fmt(_buildAuthorList(books).length, 'author');
      case _LibraryCategory.podcasts:
        final shows = ref.watch(podcastsProvider);
        if (!downloadsOnly) return fmt(shows.length, 'show');
        final allPodcastEps =
            ref.watch(allPodcastEpisodesProvider).value ?? const <AudioTrack>[];
        final count = shows
            .where(
              (p) => allPodcastEps.any(
                (e) =>
                    (e.album ?? '').toLowerCase() == p.title.toLowerCase() &&
                    dlIds.contains(e.id),
              ),
            )
            .length;
        return fmt(count, 'show');
      case _LibraryCategory.episodes:
        final eps =
            (ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[])
                .where((e) => !downloadsOnly || dlIds.contains(e.id));
        return fmt(eps.length, 'episode');
      case null:
        return null;
    }
  }

  void _toggleGridForCurrentView() {
    final next = !_isGridView;
    setState(() => _gridByKey[_viewKey] = next);
    unawaited(ref.read(appStorageProvider).saveLibraryGridMode(_viewKey, next));
  }

  Future<void> _refreshLibrary() async {
    final offline = ref.read(settingsProvider).offlineMode;
    if (!offline) {
      try {
        await ref.read(libraryRepositoryProvider).warmSync(force: true);
      } catch (_) {}
    }
    ref.invalidate(playlistsProvider);
    ref.invalidate(songsProvider);
    ref.invalidate(albumsProvider);
    ref.invalidate(artistsProvider);
    ref.invalidate(audiobooksProvider);
    ref.invalidate(podcastInboxRefreshProvider);
    ref.invalidate(podcastInboxProvider);
    ref.invalidate(allPodcastEpisodesProvider);
    ref.invalidate(mediaRequestsProvider);
  }

  @override
  void initState() {
    super.initState();
    final storage = ref.read(appStorageProvider);
    final savedSorts = storage.loadLibrarySorts();
    for (final e in savedSorts.entries) {
      final match = _LibrarySort.values.where((v) => v.name == e.value);
      if (match.isNotEmpty) _sortsByKey[e.key] = match.first;
    }
    _gridByKey.addAll(storage.loadLibraryGridModes());
    if (ref.read(settingsProvider).offlineMode) {
      _scope = _LibraryScope.downloads;
    }
    widget.resetTickListenable?.addListener(_onLibraryTabRetap);
  }

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetTickListenable != widget.resetTickListenable) {
      oldWidget.resetTickListenable?.removeListener(_onLibraryTabRetap);
      widget.resetTickListenable?.addListener(_onLibraryTabRetap);
    }
  }

  void _onLibraryTabRetap() {
    if (!mounted) return;
    setState(() {
      _scope = ref.read(settingsProvider).offlineMode
          ? _LibraryScope.downloads
          : _LibraryScope.all;
      _category = null;
    });
    if (_scrollController.hasClients) {
      unawaited(
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.resetTickListenable?.removeListener(_onLibraryTabRetap);
    _scrollController.dispose();
    super.dispose();
  }

  void _selectScope(_LibraryScope next) {
    final offlineMode = ref.read(settingsProvider).offlineMode;
    if (offlineMode &&
        (next == _LibraryScope.all || next == _LibraryScope.requests)) {
      _promptGoOnline(next);
      return;
    }
    setState(() {
      _scope = next;
      _category = null;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _promptGoOnline(_LibraryScope targetScope) async {
    final desc = targetScope == _LibraryScope.requests
        ? 'view and manage media requests?'
        : 'browse your full library?';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Offline Mode Active'),
        content: Text("You're in Offline Mode — Disable Offline Mode to $desc"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Go Online'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final settings = ref.read(settingsProvider);
      await ref
          .read(settingsProvider.notifier)
          .update(settings.copyWith(offlineMode: false));
      setState(() {
        _scope = targetScope;
        _category = null;
      });
    }
  }

  List<_LibraryCategory> _categoriesForScope(
    _LibraryScope scope, {
    required bool showMusic,
    required bool showAudiobooks,
    required bool showPodcasts,
  }) {
    final base = switch (scope) {
      _LibraryScope.all || _LibraryScope.downloads => const [
          _LibraryCategory.playlists,
          _LibraryCategory.songs,
          _LibraryCategory.albums,
          _LibraryCategory.artists,
          _LibraryCategory.books,
          _LibraryCategory.authors,
          _LibraryCategory.podcasts,
          _LibraryCategory.episodes,
        ],
      _LibraryScope.favorites => const [
          _LibraryCategory.songs,
          _LibraryCategory.albums,
          _LibraryCategory.artists,
        ],
      _LibraryScope.bookmarks => const [
          _LibraryCategory.books,
          _LibraryCategory.podcasts,
        ],
      _LibraryScope.requests => const [
          _LibraryCategory.songs,
          _LibraryCategory.albums,
          _LibraryCategory.books,
        ],
      _LibraryScope.dislikes => const <_LibraryCategory>[],
    };
    return base.where((c) => switch (c) {
          _LibraryCategory.playlists ||
          _LibraryCategory.songs ||
          _LibraryCategory.albums ||
          _LibraryCategory.artists =>
            showMusic,
          _LibraryCategory.books || _LibraryCategory.authors => showAudiobooks,
          _LibraryCategory.podcasts || _LibraryCategory.episodes => showPodcasts,
        }).toList();
  }

  String _categoryLabel(_LibraryCategory c) => switch (c) {
        _LibraryCategory.playlists => 'Playlists',
        _LibraryCategory.songs => 'Songs',
        _LibraryCategory.albums => 'Albums',
        _LibraryCategory.artists => 'Artists',
        _LibraryCategory.books => 'Books',
        _LibraryCategory.authors => 'Authors',
        _LibraryCategory.podcasts => 'Podcasts',
        _LibraryCategory.episodes => 'Episodes',
      };

  List<_LibrarySort> _sortsForCurrentView() => switch (_category) {
        _LibraryCategory.songs => const [
            _LibrarySort.recentActivity,
            _LibrarySort.recentlyAdded,
            _LibrarySort.recentlyPlayed,
            _LibrarySort.aToZ,
            _LibrarySort.zToA,
            _LibrarySort.artistAToZ,
            _LibrarySort.albumAToZ,
            _LibrarySort.durationLongest,
          ],
        _LibraryCategory.albums => const [
            _LibrarySort.recentActivity,
            _LibrarySort.recentlyAdded,
            _LibrarySort.aToZ,
            _LibrarySort.zToA,
            _LibrarySort.artistAToZ,
            _LibrarySort.releaseYearNewest,
            _LibrarySort.releaseYearOldest,
          ],
        _LibraryCategory.books => const [
            _LibrarySort.recentActivity,
            _LibrarySort.recentlyAdded,
            _LibrarySort.recentlyPlayed,
            _LibrarySort.aToZ,
            _LibrarySort.zToA,
            _LibrarySort.artistAToZ,
            _LibrarySort.releaseYearNewest,
            _LibrarySort.releaseYearOldest,
            _LibrarySort.durationLongest,
          ],
        _LibraryCategory.episodes => const [
            _LibrarySort.oldestFirst,
            _LibrarySort.newestFirst,
            _LibrarySort.aToZ,
            _LibrarySort.zToA,
            _LibrarySort.artistAToZ,
            _LibrarySort.durationShortest,
            _LibrarySort.durationLongest,
          ],
        _LibraryCategory.playlists ||
        _LibraryCategory.artists ||
        _LibraryCategory.authors =>
          const [
            _LibrarySort.recentActivity,
            _LibrarySort.aToZ,
            _LibrarySort.zToA,
            _LibrarySort.mostItems,
          ],
        _LibraryCategory.podcasts || null => const [
            _LibrarySort.recentActivity,
            _LibrarySort.recentlyAdded,
            _LibrarySort.recentlyPlayed,
            _LibrarySort.aToZ,
            _LibrarySort.zToA,
          ],
      };

  String _sortLabel(_LibrarySort s) => switch (s) {
        _LibrarySort.recentActivity => 'Recent activity',
        _LibrarySort.recentlyAdded => 'Recently added',
        _LibrarySort.recentlyPlayed => 'Recently played',
        _LibrarySort.aToZ => 'A–Z',
        _LibrarySort.zToA => 'Z–A',
        _LibrarySort.oldestFirst => 'Oldest first',
        _LibrarySort.newestFirst => 'Newest first',
        _LibrarySort.releaseYearNewest => 'Release year (newest)',
        _LibrarySort.releaseYearOldest => 'Release year (oldest)',
        _LibrarySort.artistAToZ => _category == _LibraryCategory.books
            ? 'Author A–Z'
            : 'Artist A–Z',
        _LibrarySort.albumAToZ => 'Album A–Z',
        _LibrarySort.durationLongest => 'Duration (longest)',
        _LibrarySort.durationShortest => 'Duration (shortest)',
        _LibrarySort.mostItems => _category == _LibraryCategory.artists
            ? 'Most albums'
            : (_category == _LibraryCategory.authors
                ? 'Most books'
                : 'Most songs'),
      };

  List<T> _applySort<T>(
    List<T> list,
    String Function(T) keyOf, {
    String Function(T)? secondaryOf,
    DateTime? Function(T)? dateOf,
    int Function(T)? yearOf,
    int Function(T)? durationMsOf,
    int Function(T)? countOf,
    bool Function(T)? activeOf,
  }) {
    final copy = List<T>.from(list);
    int cmpText(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    switch (_sort) {
      case _LibrarySort.aToZ:
        copy.sort((a, b) => cmpText(keyOf(a), keyOf(b)));
      case _LibrarySort.zToA:
        copy.sort((a, b) => cmpText(keyOf(b), keyOf(a)));
      case _LibrarySort.artistAToZ:
      case _LibrarySort.albumAToZ:
        if (secondaryOf != null) {
          copy.sort((a, b) {
            final c = cmpText(secondaryOf(a), secondaryOf(b));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        } else {
          copy.sort((a, b) => cmpText(keyOf(a), keyOf(b)));
        }
      case _LibrarySort.oldestFirst:
        if (dateOf != null) {
          copy.sort((a, b) {
            final da = dateOf(a);
            final db = dateOf(b);
            if (da != null && db != null) {
              final c = da.compareTo(db);
              if (c != 0) return c;
            } else if (da != null) {
              return -1;
            } else if (db != null) {
              return 1;
            }
            return cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.newestFirst:
      case _LibrarySort.recentlyAdded:
        if (dateOf != null) {
          copy.sort((a, b) {
            final da = dateOf(a);
            final db = dateOf(b);
            if (da != null && db != null) {
              final c = db.compareTo(da);
              if (c != 0) return c;
            } else if (da != null) {
              return -1;
            } else if (db != null) {
              return 1;
            }
            return cmpText(keyOf(a), keyOf(b));
          });
        } else {
          return copy.reversed.toList();
        }
      case _LibrarySort.recentActivity:
      case _LibrarySort.recentlyPlayed:
        if (activeOf != null) {
          copy.sort((a, b) {
            final aa = activeOf(a) ? 0 : 1;
            final ab = activeOf(b) ? 0 : 1;
            if (aa != ab) return aa.compareTo(ab);
            return cmpText(keyOf(a), keyOf(b));
          });
        } else if (dateOf != null) {
          copy.sort((a, b) {
            final da = dateOf(a);
            final db = dateOf(b);
            if (da != null && db != null) {
              final c = db.compareTo(da);
              if (c != 0) return c;
            } else if (da != null) {
              return -1;
            } else if (db != null) {
              return 1;
            }
            return cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.releaseYearNewest:
        if (yearOf != null) {
          copy.sort((a, b) {
            final c = yearOf(b).compareTo(yearOf(a));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.releaseYearOldest:
        if (yearOf != null) {
          copy.sort((a, b) {
            final ya = yearOf(a) == 0 ? 9999 : yearOf(a);
            final yb = yearOf(b) == 0 ? 9999 : yearOf(b);
            final c = ya.compareTo(yb);
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.durationLongest:
        if (durationMsOf != null) {
          copy.sort((a, b) {
            final c = durationMsOf(b).compareTo(durationMsOf(a));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.durationShortest:
        if (durationMsOf != null) {
          copy.sort((a, b) {
            final c = durationMsOf(a).compareTo(durationMsOf(b));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.mostItems:
        if (countOf != null) {
          copy.sort((a, b) {
            final c = countOf(b).compareTo(countOf(a));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
    }
    return copy;
  }

  void _showSortSheet() {
    final available = _sortsForCurrentView();
    final active = _sort;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      constraints: modalSheetConstraints(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => MediaQuery.removePadding(
        context: ctx,
        removeLeft: true,
        removeRight: true,
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Sort by',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              for (final s in available)
                ListTile(
                  leading: Icon(
                    active == s ? Icons.check_rounded : Icons.sort_rounded,
                    color: active == s
                        ? Theme.of(ctx).colorScheme.primary
                        : null,
                  ),
                  title: Text(_sortLabel(s)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _setSortForCurrentView(s);
                  },
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  void _showNewMenu() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      constraints: modalSheetConstraints(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => MediaQuery.removePadding(
        context: ctx,
        removeLeft: true,
        removeRight: true,
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('New Playlist'),
                subtitle: const Text('Create a playlist on your Jellyfin server'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCreatePlaylistDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.rss_feed_rounded),
                title: const Text('Add Podcast RSS'),
                subtitle: const Text('Subscribe by RSS feed URL'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddRssDialog();
                },
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Future<void> _showCreatePlaylistDialog() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const SimpleInputDialog(
        title: 'New Playlist',
        hintText: 'Playlist name',
        actionLabel: 'Create',
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    try {
      final synced = await ref
          .read(offlineMutationServiceProvider)
          .createPlaylist(name: name, itemIds: const []);
      ref.invalidate(playlistsProvider);
      if (mounted) {
        showAppToast(
          context,
          ref,
          synced
              ? 'Created playlist "$name"'
              : 'Saved offline — will create "$name" when connected',
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, ref, 'Could not create playlist: $e');
      }
    }
  }

  Future<void> _showAddRssDialog() async {
    final url = await showDialog<String>(
      context: context,
      builder: (_) => const SimpleInputDialog(
        title: 'Add Podcast RSS Feed',
        hintText: 'https://feeds.example.com/podcast.xml',
        actionLabel: 'Subscribe',
        isUrl: true,
      ),
    );
    if (url != null && url.isNotEmpty && mounted) {
      try {
        await ref.read(podcastsProvider.notifier).subscribeByUrl(url);
        if (mounted) {
          showAppToast(context, ref, 'Subscribed to podcast!');
        }
      } catch (e) {
        if (mounted) {
          showAppToast(context, ref, 'Failed to parse RSS: $e');
        }
      }
    }
  }

  Future<void> _showNewRequestDialog() async {
    final titleCtrl = TextEditingController();
    final artistCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var kind = 'album';

    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setLocal) => AlertDialog(
          title: const Text('New Request'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'music', label: Text('Song')),
                    ButtonSegment(value: 'album', label: Text('Album')),
                    ButtonSegment(value: 'audiobook', label: Text('Book')),
                  ],
                  selected: {kind},
                  onSelectionChanged: (s) => setLocal(() => kind = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: artistCtrl,
                  decoration: InputDecoration(
                    labelText: kind == 'audiobook' ? 'Author' : 'Artist',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dCtx, true),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty && mounted) {
      await ref.read(mediaRequestsProvider.notifier).toggleRequest(
            title: titleCtrl.text.trim(),
            artist: artistCtrl.text.trim(),
            kind: kind,
            notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
          );
      if (mounted) {
        showAppToast(context, ref, 'Request submitted');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsProvider.select((s) => s.offlineMode), (prev, next) {
      if (next && prev != true && mounted) {
        setState(() {
          _scope = _LibraryScope.downloads;
          _category = null;
        });
      }
    });

    final scheme = Theme.of(context).colorScheme;
    final hasTrack =
        ref.watch(playbackProvider.select((s) => s.currentTrack != null));
    final offlineMode =
        ref.watch(settingsProvider.select((s) => s.offlineMode));
    final showMusic = ref.watch(settingsProvider.select((s) => s.showMusic));
    final showAudiobooks =
        ref.watch(settingsProvider.select((s) => s.showAudiobooks));
    final showPodcasts =
        ref.watch(settingsProvider.select((s) => s.showPodcasts));

    final categories = _categoriesForScope(
      _scope,
      showMusic: showMusic,
      showAudiobooks: showAudiobooks,
      showPodcasts: showPodcasts,
    );
    if (_category != null && !categories.contains(_category)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _category != null && !categories.contains(_category)) {
          setState(() => _category = null);
        }
      });
    }
    final forceList = _scope == _LibraryScope.dislikes ||
        _category == _LibraryCategory.songs ||
        _category == _LibraryCategory.episodes;
    final effectiveGrid = !forceList &&
        (_scope == _LibraryScope.bookmarks ? false : _isGridView);

    return Scaffold(
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: hasTrack ? 124 : 64),
        child: FloatingActionButton(
          heroTag: 'library_add_fab',
          onPressed: _showNewMenu,
          tooltip: 'New Playlist or Podcast RSS',
          child: const Icon(Icons.add_rounded),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Row 1 — Scope Bar (Pinned, canonical 52px height)
            SizedBox(
              height: 52,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                children: [
                  AccountAvatarButton(onOpenLogin: widget.onOpenLogin),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final entry in const [
                            (_LibraryScope.all, 'All'),
                            (_LibraryScope.downloads, 'Downloads'),
                            (_LibraryScope.favorites, 'Favorites'),
                            (_LibraryScope.bookmarks, 'Bookmarks'),
                            (_LibraryScope.requests, 'Requests'),
                            (_LibraryScope.dislikes, 'Dislikes'),
                          ])
                            _buildScopePill(
                              context,
                              scope: entry.$1,
                              label: entry.$2,
                              offlineMode: offlineMode,
                              scheme: scheme,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ),

            // Row 2 — Dynamic Category Filter Chips + Sticky × Clear (right)
            if (categories.isNotEmpty)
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
                          _category != null ? 2 : 16,
                          4,
                        ),
                        itemCount: categories.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final cat = categories[i];
                          final selected = _category == cat;
                          return FilterChip(
                            label: Text(_categoryLabel(cat)),
                            selected: selected,
                            showCheckmark: false,
                            selectedColor: scheme.primary,
                            labelStyle: TextStyle(
                              color: selected ? scheme.onPrimary : scheme.onSurface,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onSelected: (_) => setState(() {
                              _category = selected ? null : cat;
                            }),
                          );
                        },
                      ),
                    ),
                    if (_category != null)
                      IconButton(
                        tooltip: 'Clear category',
                        onPressed: () => setState(() => _category = null),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                  ],
                ),
              ),

            // Row 3 — Sort & View Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Builder(
                builder: (context) {
                  final countLabel = _currentItemCountLabel();
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: _showSortSheet,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _sortLabel(_sort),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (_scope == _LibraryScope.dislikes)
                            Text(
                              countLabel ?? 'Songs only',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: scheme.primary,
                              ),
                            )
                          else ...[
                            if (_scope == _LibraryScope.requests)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                  ),
                                  onPressed: _showNewRequestDialog,
                                  icon: const Icon(Icons.add_rounded, size: 16),
                                  label: const Text(
                                    'Request',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            if (!forceList && _scope != _LibraryScope.bookmarks)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: _isGridView ? 'List view' : 'Grid view',
                                icon: Icon(
                                  _isGridView
                                      ? Icons.view_list_rounded
                                      : Icons.grid_view_rounded,
                                  size: 20,
                                ),
                                onPressed: _toggleGridForCurrentView,
                              ),
                          ],
                        ],
                      ),
                      if (countLabel != null && _scope != _LibraryScope.dislikes)
                        IgnorePointer(
                          child: Text(
                            countLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),

            // Body with pull-to-refresh
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshLibrary,
                child: _buildScopeBody(
                  context,
                  isGrid: effectiveGrid,
                  bottomPadding: hasTrack ? 140 : 80,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScopePill(
    BuildContext context, {
    required _LibraryScope scope,
    required String label,
    required bool offlineMode,
    required ColorScheme scheme,
  }) {
    final selected = _scope == scope;
    final locked = offlineMode && scope == _LibraryScope.requests;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => _selectScope(scope),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary
                : scheme.surfaceContainerHigh.withValues(
                    alpha: locked ? 0.45 : 0.9,
                  ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (locked) ...[
                Icon(
                  Icons.lock_outline_rounded,
                  size: 13,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? scheme.onPrimary
                      : (locked
                          ? scheme.onSurfaceVariant.withValues(alpha: 0.65)
                          : scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScopeBody(
    BuildContext context, {
    required bool isGrid,
    required double bottomPadding,
  }) {
    switch (_scope) {
      case _LibraryScope.bookmarks:
        return _buildBookmarksScope(bottomPadding);
      case _LibraryScope.requests:
        return _buildRequestsScope(isGrid: isGrid, bottomPadding: bottomPadding);
      case _LibraryScope.dislikes:
        return _buildDislikesScope(bottomPadding);
      case _LibraryScope.favorites:
        return _buildFavoritesScope(
          isGrid: isGrid,
          bottomPadding: bottomPadding,
        );
      case _LibraryScope.all:
      case _LibraryScope.downloads:
        return _buildMainScope(
          downloadsOnly: _scope == _LibraryScope.downloads,
          isGrid: isGrid,
          bottomPadding: bottomPadding,
        );
    }
  }

  // --- Scope: All & Downloads ---

  Widget _buildMainScope({
    required bool downloadsOnly,
    required bool isGrid,
    required double bottomPadding,
  }) {
    final dlState = ref.watch(downloadsProvider);
    final dlItems = dlState.items.values.toList();
    final dlIds = dlState.items.keys.toSet();
    final dlTimeById = {
      for (final d in dlItems) d.trackId: d.downloadedAt,
    };
    final resumeMap = ref.watch(resumePositionsProvider).value ??
        const <String, dynamic>{};
    DateTime? resumeDateOf(String id) {
      final rec = resumeMap[id];
      if (rec == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(rec.updatedAt as int);
    }

    final rawAllAlbums = ref.watch(albumsProvider).value ?? const <AlbumItem>[];
    final albumCountByArtistId = <String, int>{};
    final albumCountByArtistName = <String, int>{};
    for (final a in rawAllAlbums) {
      if (a.artistId != null && a.artistId!.isNotEmpty) {
        albumCountByArtistId[a.artistId!] =
            (albumCountByArtistId[a.artistId!] ?? 0) + 1;
      }
      final lower = a.artist.trim().toLowerCase();
      if (lower.isNotEmpty) {
        albumCountByArtistName[lower] =
            (albumCountByArtistName[lower] ?? 0) + 1;
      }
    }

    final latestAlbumOrder = <String, int>{};
    final homeLatest =
        ref.watch(homeFeedProvider).value?.latestAlbums ?? const <AlbumItem>[];
    for (var i = 0; i < homeLatest.length; i++) {
      latestAlbumOrder[homeLatest[i].id] = homeLatest.length - i;
    }

    final playlists = _applySort(
      (ref.watch(playlistsProvider).value ?? const <PlaylistItem>[])
          .where((p) => !downloadsOnly || dlIds.contains(p.id))
          .toList(),
      (p) => p.name,
      countOf: (p) => p.trackCount ?? 0,
      dateOf: (p) => resumeDateOf(p.id),
    );
    final songs = _applySort(
      downloadsOnly
          ? dlItems
              .where((t) => t.kind == MediaKind.music)
              .map((d) => d.toAudioTrack())
              .toList()
          : (ref.watch(songsProvider).value ?? const <AudioTrack>[]),
      (t) => t.title,
      secondaryOf: (t) =>
          _sort == _LibrarySort.albumAToZ ? (t.album ?? '') : t.artist,
      durationMsOf: (t) => t.duration.inMilliseconds,
      dateOf: (t) => _sort == _LibrarySort.recentlyAdded
          ? (dlTimeById[t.id] ?? t.publishedAt)
          : (resumeDateOf(t.id) ?? t.publishedAt),
      activeOf: (t) => resumeMap.containsKey(t.id) || t.resumePosition > Duration.zero,
    );
    final albums = _applySort(
      rawAllAlbums
          .where(
            (a) =>
                !downloadsOnly ||
                dlItems.any((d) => d.albumId == a.id || d.trackId == a.id),
          )
          .toList(),
      (a) => a.title,
      secondaryOf: (a) => a.artist,
      yearOf: (a) => a.year ?? 0,
      durationMsOf: (a) => a.duration.inMilliseconds,
      dateOf: (a) {
        if (_sort == _LibrarySort.recentlyAdded) {
          final rank = latestAlbumOrder[a.id];
          if (rank != null) {
            return DateTime.fromMillisecondsSinceEpoch(rank * 1000000000000);
          }
          if (a.year != null && a.year! > 0) return DateTime(a.year!);
          return null;
        }
        return resumeDateOf(a.id);
      },
      activeOf: (a) => resumeMap.containsKey(a.id) || a.resumePosition > Duration.zero,
    );
    final artists = _applySort(
      (ref.watch(artistsProvider).value ?? const <ArtistItem>[])
          .where(
            (a) =>
                !downloadsOnly ||
                dlItems.any(
                  (d) =>
                      d.artistId == a.id ||
                      d.artist.toLowerCase() == a.name.toLowerCase(),
                ),
          )
          .toList(),
      (a) => a.name,
      countOf: (a) =>
          albumCountByArtistId[a.id] ??
          albumCountByArtistName[a.name.trim().toLowerCase()] ??
          a.albumCount ??
          0,
      dateOf: (a) => resumeDateOf(a.id),
    );
    final books = _applySort(
      (ref.watch(audiobooksProvider).value ?? const <AlbumItem>[])
          .where((b) => !downloadsOnly || dlIds.contains(b.id))
          .toList(),
      (b) => b.title,
      secondaryOf: (b) => b.artist,
      yearOf: (b) => b.year ?? 0,
      durationMsOf: (b) => b.duration.inMilliseconds,
      dateOf: (b) => _sort == _LibrarySort.recentlyAdded
          ? (dlTimeById[b.id] ?? (b.year != null && b.year! > 0 ? DateTime(b.year!) : null))
          : resumeDateOf(b.id),
      activeOf: (b) => resumeMap.containsKey(b.id) || b.resumePosition > Duration.zero,
    );
    final authors = _applySort(
      _buildAuthorList(books),
      (a) => a.name,
      countOf: (a) => a.bookCount,
    );
    final allPodcastEps =
        ref.watch(allPodcastEpisodesProvider).value ?? const <AudioTrack>[];
    final podcasts = _applySort(
      ref.watch(podcastsProvider).where((p) {
        if (!downloadsOnly) return true;
        return allPodcastEps.any(
          (e) =>
              (e.album ?? '').toLowerCase() == p.title.toLowerCase() &&
              dlIds.contains(e.id),
        );
      }).toList(),
      (p) => p.title,
    );
    final inboxEpisodes =
        ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[];
    final episodes = _applySort(
      inboxEpisodes
          .where((e) => !downloadsOnly || dlIds.contains(e.id))
          .toList(),
      (e) => e.title,
      secondaryOf: (e) => e.artist,
      dateOf: (e) =>
          (_sort == _LibrarySort.recentActivity || _sort == _LibrarySort.recentlyPlayed)
              ? (resumeDateOf(e.id) ?? e.publishedAt)
              : e.publishedAt,
      durationMsOf: (e) => e.duration.inMilliseconds,
      activeOf: (e) => resumeMap.containsKey(e.id) || e.resumePosition > Duration.zero,
    );

    final entries = <_LibEntry>[];
    if (_category == null || _category == _LibraryCategory.playlists) {
      final favTracks = ref.watch(favoritesProvider);
      if (!downloadsOnly || favTracks.any((t) => dlIds.contains(t.id))) {
        entries.add(
          _LibEntry(
            id: 'pl_virtual_favorites',
            title: 'Favorites',
            subtitle: favTracks.isNotEmpty
                ? '${favTracks.length} songs · Auto'
                : 'Auto playlist',
            artworkUrl: favTracks.isNotEmpty ? favTracks.first.artworkUrl : null,
            kind: MediaKind.music,
            menuTarget: MediaMenuTarget.playlist(
              PlaylistItem(
                id: 'virtual_favorites',
                name: 'Favorites',
                artworkUrl: favTracks.isNotEmpty ? favTracks.first.artworkUrl : null,
                trackCount: favTracks.length,
              ),
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PlaylistDetailScreen.favorites(),
              ),
            ),
          ),
        );
      }
      entries.addAll(
        playlists.map(
          (p) => _LibEntry(
            id: 'pl_${p.id}',
            title: p.name,
            subtitle: p.trackCount != null ? '${p.trackCount} songs' : 'Playlist',
            artworkUrl: p.artworkUrl,
            kind: MediaKind.music,
            isDownloaded: dlIds.contains(p.id),
            menuTarget: MediaMenuTarget.playlist(p),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PlaylistDetailScreen(playlist: p),
              ),
            ),
            onPlayNext: () async {
              final tracks =
                  await ref.read(jellyfinClientProvider).getPlaylistTracks(p.id);
              for (final t in tracks.reversed) {
                await ref.read(audioHandlerProvider).enqueueNext(t);
              }
            },
            onAddToQueue: () async {
              final tracks =
                  await ref.read(jellyfinClientProvider).getPlaylistTracks(p.id);
              await ref.read(audioHandlerProvider).enqueueAllLast(tracks);
            },
          ),
        ),
      );
    }
    if (_category == _LibraryCategory.songs) {
      return _buildSongsListView(songs, dlIds, bottomPadding);
    }
    if (_category == null || _category == _LibraryCategory.albums) {
      entries.addAll(
        albums.map(
          (a) => _LibEntry(
            id: 'al_${a.id}',
            title: a.title,
            subtitle: a.artist,
            artworkUrl: a.artworkUrl,
            kind: MediaKind.music,
            isDownloaded: dlItems.any((d) => d.albumId == a.id),
            menuTarget: MediaMenuTarget.album(a),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => AlbumDetailScreen(album: a),
              ),
            ),
            onPlayNext: () async {
              final tracks =
                  await ref.read(libraryRepositoryProvider).getAlbumTracks(a.id);
              for (final t in tracks.reversed) {
                await ref.read(audioHandlerProvider).enqueueNext(t);
              }
            },
            onAddToQueue: () async {
              final tracks =
                  await ref.read(libraryRepositoryProvider).getAlbumTracks(a.id);
              await ref.read(audioHandlerProvider).enqueueAllLast(tracks);
            },
          ),
        ),
      );
    }
    if (_category == null || _category == _LibraryCategory.artists) {
      entries.addAll(
        artists.map(
          (ar) => _LibEntry(
            id: 'ar_${ar.id}',
            title: ar.name,
            subtitle:
                ar.albumCount != null ? '${ar.albumCount} albums' : 'Artist',
            artworkUrl: ar.artworkUrl,
            kind: MediaKind.music,
            isCircle: true,
            menuTarget: MediaMenuTarget.artist(ar),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ArtistDetailScreen(artist: ar),
              ),
            ),
          ),
        ),
      );
    }
    if (_category == null || _category == _LibraryCategory.books) {
      entries.addAll(
        books.map(
          (b) {
            final dur = b.duration;
            final pos = b.resumePosition;
            final progress = dur.inMilliseconds > 0
                ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
                : 0.0;
            return _LibEntry(
              id: 'bk_${b.id}',
              title: b.title,
              subtitle: b.artist,
              artworkUrl: b.artworkUrl,
              kind: MediaKind.audiobook,
              isBook: true,
              progress: progress,
              isDownloaded: dlIds.contains(b.id),
              menuTarget: MediaMenuTarget.album(b),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => AlbumDetailScreen(album: b),
                ),
              ),
              onTogglePlayed: () async {
                final played = progress >= 0.95;
                await ref.read(libraryDbProvider).saveResumePosition(
                      b.id,
                      played ? Duration.zero : dur,
                    );
                ref.invalidate(audiobooksProvider);
              },
            );
          },
        ),
      );
    }
    if (_category == null || _category == _LibraryCategory.authors) {
      entries.addAll(
        authors.map(
          (au) => _LibEntry(
            id: 'au_${au.name}',
            title: au.name,
            subtitle: '${au.bookCount} ${au.bookCount == 1 ? 'book' : 'books'}',
            artworkUrl: au.artworkUrl,
            kind: MediaKind.audiobook,
            isCircle: true,
            menuTarget: MediaMenuTarget.author(
              name: au.name,
              id: au.id,
              artworkUrl: au.artworkUrl,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    AuthorDetailScreen(authorName: au.name, authorId: au.id),
              ),
            ),
          ),
        ),
      );
    }
    if (_category == null || _category == _LibraryCategory.podcasts) {
      entries.addAll(
        podcasts.map(
          (p) => _LibEntry(
            id: 'pod_${p.feedUrl}',
            title: p.title,
            subtitle: p.author.isNotEmpty ? p.author : 'Podcast',
            artworkUrl: p.artworkUrl,
            kind: MediaKind.podcast,
            isDownloaded: allPodcastEps.any(
              (e) =>
                  (e.album ?? '').toLowerCase() == p.title.toLowerCase() &&
                  dlIds.contains(e.id),
            ),
            menuTarget: MediaMenuTarget.podcastShow(p),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PodcastDetailScreen(show: p),
              ),
            ),
          ),
        ),
      );
    }
    if (_category == _LibraryCategory.episodes) {
      return _buildEpisodesListView(episodes, dlIds, bottomPadding);
    }

    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            downloadsOnly
                ? 'No downloaded items yet.'
                : 'Nothing in your library yet.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    if (isGrid) {
      return _buildGrid(
        entries,
        bottomPadding: bottomPadding,
        bookAspect: _category == _LibraryCategory.books,
      );
    }
    return _buildEntryListView(entries, bottomPadding: bottomPadding);
  }

  Widget _buildSongsListView(
    List<AudioTrack> songs,
    Set<String> dlIds,
    double bottomPadding,
  ) {
    if (songs.isEmpty) {
      return const Center(child: Text('No songs found.'));
    }
    final currentId =
        ref.watch(playbackProvider.select((s) => s.currentTrack?.id));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: songs.length,
      itemBuilder: (context, i) {
        final track = songs[i];
        return MediaTrackTile(
          track: track,
          subtitle: dlIds.contains(track.id)
              ? '${track.artist} · Downloaded'
              : track.artist,
          isCurrent: track.id == currentId,
          isPlaying: isPlaying && track.id == currentId,
          onTap: () => ref.read(audioHandlerProvider).playQueue(
                songs,
                initialIndex: i,
              ),
        );
      },
    );
  }

  Widget _buildEpisodesListView(
    List<AudioTrack> episodes,
    Set<String> dlIds,
    double bottomPadding,
  ) {
    if (episodes.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Center(child: Text('No episodes in inbox.')),
        ],
      );
    }
    final epStates =
        ref.watch(episodeStatesProvider).value ?? const <String, EpisodeStateRecord>{};
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: episodes.length,
      itemBuilder: (context, i) {
        final ep = episodes[i];
        return PodcastEpisodeTile(
          keyPrefix: 'lib_ep',
          episode: ep,
          isPlayed: epStates[ep.id]?.played ?? false,
          isDownloaded: dlIds.contains(ep.id),
        );
      },
    );
  }

  // --- Scope: Favorites ---

  Widget _buildFavoritesScope({
    required bool isGrid,
    required double bottomPadding,
  }) {
    final favTracks = ref.watch(favoritesProvider);
    final favIds = favTracks.map((t) => t.id).toSet();
    final favAlbumIds = favTracks
        .map((t) => t.albumId)
        .whereType<String>()
        .toSet();
    final followedNames = ref.watch(followedArtistsProvider);
    final songs = _applySort(favTracks, (s) => s.title);
    final albums = _applySort(
      (ref.watch(albumsProvider).value ?? const <AlbumItem>[])
          .where((a) => favIds.contains(a.id) || favAlbumIds.contains(a.id))
          .toList(),
      (a) => a.title,
    );

    final ownedArtists = ref.watch(artistsProvider).value ?? const <ArtistItem>[];
    final ownedByLower = {
      for (final a in ownedArtists) a.name.trim().toLowerCase(): a,
    };
    final artistMap = <String, ArtistItem>{};
    for (final a in ownedArtists) {
      if (favIds.contains(a.id) ||
          followedNames.any(
            (f) => f.trim().toLowerCase() == a.name.trim().toLowerCase(),
          )) {
        artistMap[a.name.trim().toLowerCase()] = a;
      }
    }
    for (final name in followedNames) {
      final lower = name.trim().toLowerCase();
      artistMap.putIfAbsent(
        lower,
        () => ownedByLower[lower] ?? ArtistItem(id: 'ext_$name', name: name),
      );
    }
    final favArtists = _applySort(artistMap.values.toList(), (a) => a.name);

    if (_category == _LibraryCategory.songs) {
      final dlIds = ref.watch(downloadsProvider).items.keys.toSet();
      return _buildSongsListView(songs, dlIds, bottomPadding);
    }

    final entries = <_LibEntry>[];
    if (_category == null) {
      entries.addAll(
        songs.map(
          (s) => _LibEntry(
            id: 'fs_${s.id}',
            title: s.title,
            subtitle: s.artist,
            artworkUrl: s.artworkUrl,
            kind: MediaKind.music,
            menuTarget: MediaMenuTarget.track(s),
            onTap: () => ref.read(audioHandlerProvider).playSingle(s),
            onPlayNext: () => ref.read(audioHandlerProvider).enqueueNext(s),
            onAddToQueue: () => ref.read(audioHandlerProvider).enqueueLast(s),
          ),
        ),
      );
    }
    if (_category == null || _category == _LibraryCategory.albums) {
      entries.addAll(
        albums.map(
          (a) => _LibEntry(
            id: 'fa_${a.id}',
            title: a.title,
            subtitle: a.artist,
            artworkUrl: a.artworkUrl,
            kind: MediaKind.music,
            menuTarget: MediaMenuTarget.album(a),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => AlbumDetailScreen(album: a),
              ),
            ),
            onPlayNext: () async {
              final tracks =
                  await ref.read(libraryRepositoryProvider).getAlbumTracks(a.id);
              for (final t in tracks.reversed) {
                await ref.read(audioHandlerProvider).enqueueNext(t);
              }
            },
            onAddToQueue: () async {
              final tracks =
                  await ref.read(libraryRepositoryProvider).getAlbumTracks(a.id);
              await ref.read(audioHandlerProvider).enqueueAllLast(tracks);
            },
          ),
        ),
      );
    }
    if (_category == null || _category == _LibraryCategory.artists) {
      entries.addAll(
        favArtists.map((ar) {
          final noLibraryMusic =
              ar.id.startsWith('ext_') || ar.id.startsWith('mb_');
          return _LibEntry(
            id: 'far_${ar.name}',
            title: ar.name,
            subtitle: noLibraryMusic
                ? 'No music in library'
                : (ar.albumCount != null ? '${ar.albumCount} albums' : 'Artist'),
            artworkUrl: ar.artworkUrl,
            kind: MediaKind.music,
            isCircle: true,
            menuTarget: MediaMenuTarget.artist(ar),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ArtistDetailScreen(artist: ar),
              ),
            ),
          );
        }),
      );
    }

    if (entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No favorites yet.'),
        ),
      );
    }

    return isGrid
        ? _buildGrid(entries, bottomPadding: bottomPadding, bookAspect: false)
        : _buildEntryListView(entries, bottomPadding: bottomPadding);
  }

  // --- Scope: Bookmarks (Books & Podcasts Only) ---

  Widget _buildBookmarksScope(double bottomPadding) {
    final bookmarksAsync = ref.watch(allBookmarksProvider);
    final books = ref.watch(audiobooksProvider).value ?? const <AlbumItem>[];
    final podcastEps =
        ref.watch(allPodcastEpisodesProvider).value ?? const <AudioTrack>[];
    final downloads = ref.watch(downloadsProvider).items.values;

    final trackById = <String, AudioTrack>{};
    for (final d in downloads) {
      trackById[d.trackId] = d.toAudioTrack();
    }
    for (final ep in podcastEps) {
      trackById.putIfAbsent(ep.id, () => ep);
    }
    for (final b in books) {
      trackById.putIfAbsent(
        b.id,
        () => AudioTrack(
          id: b.id,
          title: b.title,
          artist: b.artist,
          album: b.title,
          albumId: b.id,
          artistId: b.artistId,
          artworkUrl: b.artworkUrl,
          duration: b.duration,
          kind: MediaKind.audiobook,
          resumePosition: b.resumePosition,
        ),
      );
    }

    return bookmarksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Could not load bookmarks: $e')),
      data: (marks) {
        final filtered = <({Bookmark mark, AudioTrack? track})>[];
        for (final m in marks) {
          final tr = trackById[m.trackId];
          if (_category == _LibraryCategory.books &&
              tr?.kind != MediaKind.audiobook) {
            continue;
          }
          if (_category == _LibraryCategory.podcasts &&
              tr?.kind != MediaKind.podcast) {
            continue;
          }
          filtered.add((mark: m, track: tr));
        }

        if (filtered.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No bookmarks yet.\nBookmark Books or Podcast episodes from the player or menu.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final scheme = Theme.of(context).colorScheme;
        return ListView.builder(
          controller: _scrollController,
          padding: EdgeInsets.only(bottom: bottomPadding),
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final item = filtered[i];
            final m = item.mark;
            final tr = item.track;
            final isWhole = m.positionMs == LibraryDb.wholeItemPositionMs;
            final pos = Duration(milliseconds: m.positionMs.clamp(0, 1 << 30));
            final badgeText = isWhole ? 'Saved' : _formatTs(pos);

            return SwipeWithInlineUndo(
              key: ValueKey('bm_${m.id}'),
              undoLabel: 'Bookmark removed',
              onCommit: () async {
                await ref.read(libraryDbProvider).deleteBookmark(m.id);
                ref.invalidate(allBookmarksProvider);
              },
              child: ListTile(
                leading: tr != null
                    ? ArtworkImage(
                        url: tr.artworkUrl,
                        size: 48,
                        kind: tr.kind,
                      )
                    : const CircleAvatar(
                        child: Icon(Icons.bookmark_rounded),
                      ),
                title: Text(
                  tr?.title ?? m.trackId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  m.note.isNotEmpty ? m.note : (tr?.artist ?? 'Bookmark'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.onPrimaryContainer,
                      fontFeatures: isWhole
                          ? null
                          : const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                onTap: tr == null
                    ? null
                    : () async {
                        final handler = ref.read(audioHandlerProvider);
                        await handler.playSingle(tr);
                        if (!isWhole) {
                          await handler.seek(pos);
                        }
                      },
                onLongPress: tr == null
                    ? null
                    : () => showMediaContextMenu(
                          context,
                          ref,
                          MediaMenuTarget.track(tr),
                        ),
              ),
            );
          },
        );
      },
    );
  }

  // --- Scope: Requests ---

  Widget _buildRequestsScope({
    required bool isGrid,
    required double bottomPadding,
  }) {
    final allRequests = ref.watch(mediaRequestsProvider);
    final filtered = _applySort(
      allRequests.where((r) {
        final k = r.kind.toLowerCase();
        return switch (_category) {
          _LibraryCategory.songs => k == 'music' || k == 'song',
          _LibraryCategory.albums => k == 'album',
          _LibraryCategory.books => k == 'audiobook' || k == 'book',
          _ => true,
        };
      }).toList(),
      (r) => r.title,
    );

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No requests yet.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    if (isGrid) {
      return LayoutBuilder(
        builder: (context, constraints) {
          const hPad = 16.0;
          const spacing = 10.0;
          final metrics = AdaptiveLayout.libraryGridMetrics(
            constraints.maxWidth - hPad * 2,
            spacing: spacing,
          );
          return GridView.builder(
            controller: _scrollController,
            padding: EdgeInsets.fromLTRB(hPad, 4, hPad, bottomPadding),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: metrics.crossAxisCount,
              crossAxisSpacing: spacing,
              mainAxisSpacing: 12,
              mainAxisExtent: metrics.mainAxisExtent,
            ),
            itemCount: filtered.length,
            itemBuilder: (context, i) {
          final r = filtered[i];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Icon(
                      r.kind == 'audiobook'
                          ? Icons.menu_book_rounded
                          : Icons.album_rounded,
                      size: 32,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                r.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              _buildStatusPill(r.status),
            ],
          );
        },
          );
        },
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: filtered.length,
      itemBuilder: (context, i) {
        final r = filtered[i];
        return SwipeWithInlineUndo(
          key: ValueKey('req_${r.id}'),
          undoLabel: 'Request cancelled',
          swipeLeftLabel: 'Cancel',
          onCommit: () =>
              ref.read(mediaRequestsProvider.notifier).deleteRequest(r.id),
          child: ListTile(
            leading: CircleAvatar(
              child: Icon(
                r.kind == 'audiobook'
                    ? Icons.menu_book_rounded
                    : Icons.music_note_rounded,
              ),
            ),
            title: Text(
              r.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              r.artist.isNotEmpty ? r.artist : r.kind,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _buildStatusPill(r.status),
          ),
        );
      },
    );
  }

  Widget _buildStatusPill(String status) {
    final lower = status.toLowerCase();
    final (Color bg, Color fg, String label) = switch (lower) {
      'fulfilled' || 'available' => (
          const Color(0xFF10B981).withValues(alpha: 0.18),
          const Color(0xFF10B981),
          'Available',
        ),
      'approved' => (
          const Color(0xFF00A4DC).withValues(alpha: 0.18),
          const Color(0xFF00A4DC),
          'Approved',
        ),
      _ => (
          const Color(0xFFF59E0B).withValues(alpha: 0.18),
          const Color(0xFFF59E0B),
          'Pending',
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  // --- Scope: Dislikes (Songs Only) ---

  Widget _buildDislikesScope(double bottomPadding) {
    final dislikedIds = ref.watch(dislikedTracksProvider).toList();
    if (dislikedIds.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No disliked songs yet.\nTap thumbs down on any song to exclude it from mixes.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final songs = ref.watch(songsProvider).value ?? const <AudioTrack>[];
    final byId = {for (final s in songs) s.id: s};
    final downloads = ref.watch(downloadsProvider).items.values;
    for (final d in downloads) {
      byId.putIfAbsent(d.trackId, () => d.toAudioTrack());
    }

    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: dislikedIds.length,
      itemBuilder: (context, i) {
        final id = dislikedIds[i];
        final track = byId[id];
        return SwipeWithInlineUndo(
          key: ValueKey('dis_$id'),
          undoLabel: 'Dislike removed',
          onCommit: () =>
              ref.read(dislikedTracksProvider.notifier).toggle(id),
          child: ListTile(
            leading: ArtworkImage(url: track?.artworkUrl, size: 48),
            title: Text(
              track?.title ?? 'Track ($id)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              track?.artist ?? 'Disliked song',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: () =>
                  ref.read(dislikedTracksProvider.notifier).toggle(id),
              icon: const Icon(Icons.thumb_down_rounded, size: 15),
              label: const Text('Undo', style: TextStyle(fontSize: 12)),
            ),
          ),
        );
      },
    );
  }

  // --- Shared Grid & List Builders ---

  Widget _buildGrid(
    List<_LibEntry> entries, {
    required double bottomPadding,
    required bool bookAspect,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        const hPad = 16.0;
        const spacing = 10.0;
        final metrics = AdaptiveLayout.libraryGridMetrics(
          constraints.maxWidth - hPad * 2,
          spacing: spacing,
          bookAspect: bookAspect,
        );
        final artSize = metrics.tileWidth.clamp(120.0, 220.0);
        return GridView.builder(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(hPad, 4, hPad, bottomPadding),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: metrics.crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: 12,
            mainAxisExtent: metrics.mainAxisExtent,
          ),
          itemCount: entries.length,
          itemBuilder: (context, i) {
            final e = entries[i];
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: e.onTap,
              onLongPress: () =>
                  showMediaContextMenu(context, ref, e.menuTarget),
              child: Column(
                crossAxisAlignment: e.isCircle
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: (e.isBook && bookAspect) ? (2 / 3) : 1.0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        e.isCircle ? 999 : ((e.isBook && bookAspect) ? 6 : 8),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ArtworkImage(
                            url: e.artworkUrl,
                            size: artSize,
                            radius: e.isCircle ? artSize / 2 : 8,
                            kind: e.kind,
                          ),
                      if (e.isBook && e.progress > 0)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: LinearProgressIndicator(
                            value: e.progress,
                            minHeight: 3,
                            backgroundColor: Colors.black45,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              scheme.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                e.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: e.isCircle ? TextAlign.center : TextAlign.start,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: e.isCircle
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  if (e.isDownloaded) ...[
                    Icon(
                      Icons.check_circle_rounded,
                      size: 12,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 3),
                  ],
                  Flexible(
                    child: Text(
                      e.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: e.isCircle ? TextAlign.center : TextAlign.start,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
        );
      },
    );
  }

  Widget _buildEntryListView(
    List<_LibEntry> entries, {
    required double bottomPadding,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        Widget leading;
        if (e.isCircle) {
          leading = ClipOval(
            child: ArtworkImage(
              url: e.artworkUrl,
              size: 48,
              radius: 24,
              kind: e.kind,
            ),
          );
        } else if (e.isBook) {
          leading = ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              width: 36,
              height: 52,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ArtworkImage(
                    url: e.artworkUrl,
                    size: 52,
                    radius: 5,
                    kind: MediaKind.audiobook,
                  ),
                  if (e.progress > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(
                        value: e.progress,
                        minHeight: 2.5,
                        backgroundColor: Colors.black45,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(scheme.primary),
                      ),
                    ),
                ],
              ),
            ),
          );
        } else {
          leading = ArtworkImage(
            url: e.artworkUrl,
            size: 48,
            radius: 7,
            kind: e.kind,
          );
        }

        final tile = ListTile(
          leading: leading,
          title: Text(
            e.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Row(
            children: [
              if (e.isDownloaded) ...[
                Icon(
                  Icons.check_circle_rounded,
                  size: 13,
                  color: scheme.primary,
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  e.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          trailing: IconButton(
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onPressed: () =>
                showMediaContextMenu(context, ref, e.menuTarget),
          ),
          onTap: e.onTap,
          onLongPress: () =>
              showMediaContextMenu(context, ref, e.menuTarget),
        );

        final canSwipeMusic = e.onPlayNext != null && e.onAddToQueue != null;
        final canSwipeBook = e.isBook && e.onTogglePlayed != null;
        if (!canSwipeMusic && !canSwipeBook) return tile;

        return EdgeSafeDismissible(
          key: ValueKey('lib_row_${e.id}'),
          direction: canSwipeMusic
              ? DismissDirection.horizontal
              : DismissDirection.startToEnd,
          background: canSwipeMusic
              ? _swipeBg(
                  Icons.playlist_play_rounded,
                  'Play next',
                  scheme.primary,
                  Alignment.centerLeft,
                )
              : _swipeBg(
                  Icons.check_circle_outline_rounded,
                  e.progress >= 0.95 ? 'Unplayed' : 'Played',
                  const Color(0xFF10B981),
                  Alignment.centerLeft,
                ),
          secondaryBackground: canSwipeMusic
              ? _swipeBg(
                  Icons.queue_music_rounded,
                  'Add to queue',
                  scheme.secondary,
                  Alignment.centerRight,
                )
              : const SizedBox.shrink(),
          confirmDismiss: (dir) async {
            unawaited(HapticFeedback.lightImpact());
            if (dir == DismissDirection.startToEnd) {
              if (canSwipeMusic) {
                e.onPlayNext!();
                showAppToast(context, ref, 'Added to Play next');
              } else if (canSwipeBook) {
                e.onTogglePlayed!();
              }
            } else if (dir == DismissDirection.endToStart && canSwipeMusic) {
              e.onAddToQueue!();
              showAppToast(context, ref, 'Added to queue');
            }
            return false;
          },
          child: tile,
        );
      },
    );
  }

  Widget _swipeBg(
    IconData icon,
    String label,
    Color color,
    Alignment alignment,
  ) {
    final isLeft = alignment == Alignment.centerLeft;
    return Container(
      alignment: alignment,
      padding: EdgeInsets.only(left: isLeft ? 16 : 0, right: isLeft ? 0 : 16),
      color: color.withValues(alpha: 0.22),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLeft) ...[
            Icon(icon, color: color),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
          if (!isLeft) ...[
            const SizedBox(width: 8),
            Icon(icon, color: color),
          ],
        ],
      ),
    );
  }

  List<_AuthorGroup> _buildAuthorList(List<AlbumItem> books) {
    final map = <String, _AuthorGroup>{};
    for (final b in books) {
      final name = b.artist.trim().isEmpty ? 'Unknown Author' : b.artist.trim();
      final key = name.toLowerCase();
      final prev = map[key];
      if (prev == null) {
        map[key] = _AuthorGroup(
          name: name,
          id: b.artistId,
          artworkUrl: b.artworkUrl,
          bookCount: 1,
        );
      } else {
        map[key] = _AuthorGroup(
          name: prev.name,
          id: prev.id ?? b.artistId,
          artworkUrl: prev.artworkUrl ?? b.artworkUrl,
          bookCount: prev.bookCount + 1,
        );
      }
    }
    return _applySort(map.values.toList(), (a) => a.name);
  }

  String _formatTs(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

class _LibEntry {
  const _LibEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.artworkUrl,
    required this.kind,
    required this.menuTarget,
    required this.onTap,
    this.isCircle = false,
    this.isBook = false,
    this.progress = 0.0,
    this.isDownloaded = false,
    this.onPlayNext,
    this.onAddToQueue,
    this.onTogglePlayed,
  });

  final String id;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final MediaKind kind;
  final MediaMenuTarget menuTarget;
  final VoidCallback onTap;
  final bool isCircle;
  final bool isBook;
  final double progress;
  final bool isDownloaded;
  final VoidCallback? onPlayNext;
  final VoidCallback? onAddToQueue;
  final VoidCallback? onTogglePlayed;
}

class _AuthorGroup {
  const _AuthorGroup({
    required this.name,
    this.id,
    this.artworkUrl,
    required this.bookCount,
  });

  final String name;
  final String? id;
  final String? artworkUrl;
  final int bookCount;
}
