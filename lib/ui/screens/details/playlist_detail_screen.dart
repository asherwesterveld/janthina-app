import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/edge_safe_dismissible.dart';
import '../../widgets/external_links.dart';
import '../../widgets/inline_undo_row.dart';
import '../../widgets/media_track_tile.dart';

enum _PlaylistSort {
  playlistOrder,
  dateAddedDesc,
  releaseDateDesc,
  nameAsc,
  artistAsc,
  albumAsc,
}

typedef _PlaylistRow = ({
  AudioTrack track,
  String entryId,
  int originalIndex,
  DateTime? dateAdded,
  DateTime? releaseDate,
});

class PlaylistDetailScreen extends ConsumerStatefulWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.playlist,
    this.isFavorites = false,
  });

  const PlaylistDetailScreen.favorites({super.key})
      : playlist = const PlaylistItem(id: '__favorites__', name: 'Liked Music'),
        isFavorites = true;

  final PlaylistItem playlist;
  final bool isFavorites;

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  List<_PlaylistRow> _entries = const [];
  bool _loading = true;
  _PlaylistSort _sort = _PlaylistSort.playlistOrder;
  final Map<String, ({int index, _PlaylistRow entry, Timer timer})>
      _pendingRemovals = {};

  @override
  void initState() {
    super.initState();
    if (widget.isFavorites) {
      _loading = false;
      unawaited(ref.read(favoritesProvider.notifier).refresh());
    } else {
      unawaited(_loadEntries());
    }
  }

  @override
  void dispose() {
    for (final p in _pendingRemovals.values.toList()) {
      p.timer.cancel();
      if (!widget.isFavorites) {
        unawaited(
          ref.read(jellyfinClientProvider).removeItemsFromPlaylist(
                widget.playlist.id,
                [p.entry.entryId],
              ).then((_) {
            ref.invalidate(playlistsProvider);
          }).catchError((_) {}),
        );
      }
    }
    _pendingRemovals.clear();
    super.dispose();
  }

  Future<void> _loadEntries() async {
    try {
      final loaded = await ref
          .read(jellyfinClientProvider)
          .getPlaylistEntries(widget.playlist.id);
      if (mounted) {
        setState(() {
          _entries = [
            for (var i = 0; i < loaded.length; i++)
              (
                track: loaded[i].track,
                entryId: loaded[i].entryId,
                originalIndex: i,
                dateAdded: loaded[i].dateAdded,
                releaseDate: loaded[i].releaseDate,
              ),
          ];
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deletePlaylist() async {
    if (widget.isFavorites) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('Delete "${widget.playlist.name}" from Jellyfin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(jellyfinClientProvider).deleteItem(widget.playlist.id);
      ref.invalidate(playlistsProvider);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, ref, 'Could not delete: $e');
      }
    }
  }

  Future<void> _commitRemoval(String entryId) async {
    final pending = _pendingRemovals.remove(entryId);
    if (pending == null) return;
    pending.timer.cancel();
    if (widget.isFavorites) return;
    try {
      await ref.read(jellyfinClientProvider).removeItemsFromPlaylist(
        widget.playlist.id,
        [entryId],
      );
      ref.invalidate(playlistsProvider);
    } catch (e) {
      if (mounted) {
        setState(() {
          final idx = pending.index.clamp(0, _entries.length);
          _entries.insert(idx, pending.entry);
        });
        showAppToast(context, ref, 'Could not remove track: $e');
      }
    }
  }

  Future<void> _removeEntry(int index, _PlaylistRow entry) async {
    if (widget.isFavorites) {
      ref
          .read(favoritesProvider.notifier)
          .toggleOptimistic(entry.track.copyWith(isFavorite: false));
      unawaited(
        ref.read(jellyfinClientProvider).toggleFavorite(entry.track.id, false),
      );
      if (!mounted) return;
      showAppToast(
        context,
        ref,
        'Removed "${entry.track.title}" from Liked Music',
        duration: const Duration(seconds: 4),
        actionLabel: 'Undo',
        onAction: () {
          ref
              .read(favoritesProvider.notifier)
              .toggleOptimistic(entry.track.copyWith(isFavorite: true));
          unawaited(
            ref
                .read(jellyfinClientProvider)
                .toggleFavorite(entry.track.id, true),
          );
        },
      );
      return;
    }

    final idx = _entries.indexWhere((e) => e.entryId == entry.entryId);
    final restoreIdx = idx >= 0 ? idx : index;
    setState(() => _entries.removeWhere((e) => e.entryId == entry.entryId));

    _pendingRemovals[entry.entryId]?.timer.cancel();
    final timer = Timer(
      const Duration(seconds: 4),
      () => unawaited(_commitRemoval(entry.entryId)),
    );
    _pendingRemovals[entry.entryId] = (
      index: restoreIdx,
      entry: entry,
      timer: timer,
    );

    if (!mounted) return;
    showAppToast(
      context,
      ref,
      'Removed "${entry.track.title}" from playlist',
      duration: const Duration(seconds: 4),
      actionLabel: 'Undo',
      onAction: () {
        final pending = _pendingRemovals.remove(entry.entryId);
        if (pending == null) return;
        pending.timer.cancel();
        if (mounted) {
          setState(() {
            final insertAt = pending.index.clamp(0, _entries.length);
            _entries.insert(insertAt, pending.entry);
          });
        }
      },
    );
  }

  List<_PlaylistRow> _applySort(List<_PlaylistRow> raw) {
    if (_sort == _PlaylistSort.playlistOrder) return raw;
    final copy = List<_PlaylistRow>.from(raw);
    switch (_sort) {
      case _PlaylistSort.playlistOrder:
        break;
      case _PlaylistSort.dateAddedDesc:
        copy.sort((a, b) => b.originalIndex.compareTo(a.originalIndex));
      case _PlaylistSort.releaseDateDesc:
        copy.sort((a, b) {
          final da = a.releaseDate?.millisecondsSinceEpoch ?? 0;
          final db = b.releaseDate?.millisecondsSinceEpoch ?? 0;
          return db.compareTo(da);
        });
      case _PlaylistSort.nameAsc:
        copy.sort(
          (a, b) => a.track.title.toLowerCase().compareTo(
                b.track.title.toLowerCase(),
              ),
        );
      case _PlaylistSort.artistAsc:
        copy.sort(
          (a, b) => a.track.artist.toLowerCase().compareTo(
                b.track.artist.toLowerCase(),
              ),
        );
      case _PlaylistSort.albumAsc:
        copy.sort(
          (a, b) => (a.track.album ?? '').toLowerCase().compareTo(
                (b.track.album ?? '').toLowerCase(),
              ),
        );
    }
    return copy;
  }

  String get _sortLabel => switch (_sort) {
        _PlaylistSort.playlistOrder => 'Default order',
        _PlaylistSort.dateAddedDesc => 'Date added',
        _PlaylistSort.releaseDateDesc => 'Date released',
        _PlaylistSort.nameAsc => 'Name',
        _PlaylistSort.artistAsc => 'Artist',
        _PlaylistSort.albumAsc => 'Album',
      };

  List<String> _collageUrls(List<AudioTrack> tracks) {
    final seenAlbums = <String>{};
    final urls = <String>[];
    for (final t in tracks) {
      final url = t.artworkUrl;
      if (url == null || url.isEmpty) continue;
      final key = (t.albumId?.isNotEmpty == true ? t.albumId! : url);
      if (seenAlbums.add(key)) {
        urls.add(url);
        if (urls.length == 4) break;
      }
    }
    return urls;
  }

  String _formatRuntime(List<AudioTrack> tracks) {
    final total = tracks.fold<Duration>(
      Duration.zero,
      (sum, t) => sum + t.duration,
    );
    if (total <= Duration.zero) return '';
    final h = total.inHours;
    final m = total.inMinutes.remainder(60);
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final currentTrackId =
        ref.watch(playbackProvider.select((s) => s.currentTrack?.id));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
    final scheme = Theme.of(context).colorScheme;

    final rawEntries = widget.isFavorites
        ? [
            for (var i = 0; i < ref.watch(favoritesProvider).length; i++)
              (
                track: ref.watch(favoritesProvider)[i],
                entryId: ref.watch(favoritesProvider)[i].id,
                originalIndex: i,
                dateAdded: ref.watch(favoritesProvider)[i].publishedAt,
                releaseDate: ref.watch(favoritesProvider)[i].publishedAt,
              ),
          ]
        : _entries;
    final displayedEntries = _applySort(rawEntries);
    final tracks = displayedEntries.map((e) => e.track).toList();
    final isLoading = !widget.isFavorites && _loading;
    final collage = _collageUrls(tracks);
    final tintSource = (widget.playlist.artworkUrl?.isNotEmpty == true)
        ? widget.playlist.artworkUrl
        : (collage.isNotEmpty ? collage.first : null);
    final artScheme = ref.watch(albumArtSchemeProvider(tintSource)).value;
    final headerTint = artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        scheme.primaryContainer.withValues(alpha: 0.35);

    final allDownloaded = tracks.isNotEmpty &&
        ref.watch(
          downloadsProvider.select(
            (s) => tracks.every((t) => s.isDownloaded(t.id)),
          ),
        );
    final anyDownloading = tracks.isNotEmpty &&
        ref.watch(
          downloadProgressProvider.select(
            (m) => tracks.any((t) => m.containsKey(t.id)),
          ),
        );

    final runtime = _formatRuntime(tracks);
    final count = tracks.isNotEmpty
        ? tracks.length
        : (widget.playlist.trackCount ?? 0);
    final subtitle = [
      if (count > 0) '$count ${count == 1 ? 'track' : 'tracks'}',
      if (runtime.isNotEmpty) runtime,
    ].join(' • ');

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 310,
            pinned: true,
            actions: [
              PopupMenuButton<_PlaylistSort>(
                tooltip: 'Sort playlist',
                icon: Icon(
                  Icons.sort_rounded,
                  color: _sort != _PlaylistSort.playlistOrder
                      ? scheme.primary
                      : null,
                ),
                initialValue: _sort,
                onSelected: (v) => setState(() => _sort = v),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _PlaylistSort.playlistOrder,
                    child: Text('Playlist order'),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.dateAddedDesc,
                    child: Text('Date added'),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.releaseDateDesc,
                    child: Text('Date released'),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.nameAsc,
                    child: Text('Name'),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.artistAsc,
                    child: Text('Artist'),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.albumAsc,
                    child: Text('Album'),
                  ),
                ],
              ),
              if (tracks.isNotEmpty)
                IconButton(
                  icon: anyDownloading
                      ? const Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            Icon(Icons.close_rounded, size: 12),
                          ],
                        )
                      : Icon(
                          allDownloaded
                              ? Icons.download_done_rounded
                              : Icons.download_for_offline_outlined,
                          color: allDownloaded ? scheme.primary : null,
                        ),
                  style: allDownloaded
                      ? IconButton.styleFrom(
                          backgroundColor:
                              scheme.primary.withValues(alpha: 0.18),
                        )
                      : null,
                  tooltip: anyDownloading
                      ? 'Cancel download'
                      : (allDownloaded ? 'Downloaded' : 'Download playlist'),
                  onPressed: allDownloaded
                      ? null
                      : anyDownloading
                          ? () {
                              unawaited(
                                ref
                                    .read(downloadManagerProvider)
                                    .cancelDownloads(tracks.map((t) => t.id)),
                              );
                              showAppToast(context, ref, 'Download cancelled');
                            }
                          : () {
                              final cap =
                                  ref.read(settingsProvider).smartDownloadCapMb;
                              unawaited(
                                ref
                                    .read(downloadManagerProvider)
                                    .downloadTracks(tracks, maxCapMb: cap),
                              );
                              showAppToast(
                                context,
                                ref,
                                'Downloading ${tracks.length} tracks...',
                              );
                            },
                ),
              if (!widget.isFavorites)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete playlist',
                  onPressed: _deletePlaylist,
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [headerTint, scheme.surface],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 44, 20, 12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.isFavorites && collage.length < 4)
                          Container(
                            width: 152,
                            height: 152,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [scheme.primary, scheme.secondary],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.favorite_rounded,
                              color: Colors.white,
                              size: 56,
                            ),
                          )
                        else if (widget.playlist.artworkUrl != null &&
                            widget.playlist.artworkUrl!.isNotEmpty)
                          GestureDetector(
                            onTap: () => showFullScreenArtwork(
                              context,
                              url: widget.playlist.artworkUrl,
                              title: widget.playlist.name,
                            ),
                            child: ArtworkImage(
                              url: highResArtworkUrl(
                                widget.playlist.artworkUrl,
                              ),
                              size: 152,
                              radius: 12,
                            ),
                          )
                        else if (collage.length >= 4)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 152,
                              height: 152,
                              child: GridView.count(
                                crossAxisCount: 2,
                                physics:
                                    const NeverScrollableScrollPhysics(),
                                padding: EdgeInsets.zero,
                                children: [
                                  for (final u in collage.take(4))
                                    ArtworkImage(
                                      url: u,
                                      size: 76,
                                      radius: 0,
                                    ),
                                ],
                              ),
                            ),
                          )
                        else
                          ArtworkImage(
                            url: collage.isNotEmpty ? collage.first : null,
                            size: 152,
                            radius: 12,
                          ),
                        const SizedBox(height: 12),
                        Text(
                          widget.playlist.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: tracks.isEmpty
                              ? null
                              : () => ref
                                  .read(audioHandlerProvider)
                                  .playQueue(tracks),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Play'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: tracks.isEmpty
                              ? null
                              : () {
                                  final shuffled = List<AudioTrack>.from(tracks)
                                    ..shuffle();
                                  ref
                                      .read(audioHandlerProvider)
                                      .playQueue(shuffled);
                                },
                          icon: const Icon(Icons.shuffle_rounded),
                          label: const Text('Shuffle'),
                        ),
                      ),
                    ],
                  ),
                  if (_sort != _PlaylistSort.playlistOrder) ...[
                    const SizedBox(height: 8),
                    InputChip(
                      avatar: Icon(
                        Icons.sort_rounded,
                        size: 16,
                        color: scheme.primary,
                      ),
                      label: Text(
                        'Sort: $_sortLabel',
                        style: const TextStyle(fontSize: 12),
                      ),
                      visualDensity: VisualDensity.compact,
                      onDeleted: () => setState(
                        () => _sort = _PlaylistSort.playlistOrder,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (isLoading && tracks.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (tracks.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Text(
                  widget.isFavorites
                      ? 'Tap the heart on any song to add it to Liked Music.'
                      : 'This playlist is empty.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 150),
              sliver: SliverList.builder(
                itemCount: displayedEntries.length,
                itemBuilder: (context, i) {
                  final entry = displayedEntries[i];
                  final track = entry.track;
                  final trackTile = MediaTrackTile(
                    track: track,
                    isCurrent: currentTrackId == track.id,
                    isPlaying: isPlaying,
                    enableSwipeActions: false,
                    onRemoveFromPlaylist:
                        widget.isFavorites ? null : () => _removeEntry(i, entry),
                    onTap: () => ref
                        .read(audioHandlerProvider)
                        .playQueue(tracks, initialIndex: i),
                  );
                  final playNextBg = Container(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.only(left: 16),
                    color: scheme.primary.withValues(alpha: 0.22),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.queue_play_next_rounded, color: scheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Play next',
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                  if (widget.isFavorites) {
                    return EdgeSafeDismissible(
                      key: ValueKey('pl_${entry.entryId}_$i'),
                      background: playNextBg,
                      secondaryBackground: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        color: scheme.secondary.withValues(alpha: 0.25),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Add to queue',
                              style: TextStyle(
                                color: scheme.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.add_to_queue_rounded, color: scheme.secondary),
                          ],
                        ),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          await ref.read(audioHandlerProvider).enqueueNext(track);
                          if (context.mounted) {
                            showAppToast(context, ref, 'Playing "${track.title}" next');
                          }
                        } else {
                          await ref.read(audioHandlerProvider).enqueueLast(track);
                          if (context.mounted) {
                            showAppToast(context, ref, 'Added "${track.title}" to queue');
                          }
                        }
                        return false;
                      },
                      child: trackTile,
                    );
                  }
                  return SwipeWithInlineUndo(
                    key: ValueKey('pl_${entry.entryId}_$i'),
                    undoLabel: 'Removed from playlist',
                    rightBackground: playNextBg,
                    onSwipeRight: () async {
                      await ref.read(audioHandlerProvider).enqueueNext(track);
                      if (context.mounted) {
                        showAppToast(context, ref, 'Playing "${track.title}" next');
                      }
                    },
                    onCommit: () => _removeEntry(i, entry),
                    child: trackTile,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
