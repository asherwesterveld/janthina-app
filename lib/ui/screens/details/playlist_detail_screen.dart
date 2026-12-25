import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/jellyfin_client.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/offline_mutation_service.dart';
import '../../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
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

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen>
    with TickerProviderStateMixin {
  List<_PlaylistRow> _entries = const [];
  bool _loading = true;
  _PlaylistSort _sort = _PlaylistSort.playlistOrder;
  late final JellyfinClient _client;
  OfflineMutationService? _mutations;
  late final JellyfinSession? _session;
  late final String _playlistId;
  late final ProviderContainer _providers;
  late final NavigatorState _navigator;
  bool _editable = false;
  bool _owner = false;
  final _pending = <String, ({Timer timer, AnimationController progress})>{};
  final _writing = <String>{};
  final _ambiguous = <String>{};

  bool get _sameSession =>
      !widget.isFavorites &&
      widget.playlist.id == _playlistId &&
      identical(_client.session, _session);
  bool get _canEdit => _editable && _sameSession;

  @override
  void initState() {
    super.initState();
    if (widget.isFavorites) {
      _loading = false;
      unawaited(ref.read(favoritesProvider.notifier).refresh());
    } else {
      _client = ref.read(jellyfinClientProvider);
      try {
        _mutations = ref.read(offlineMutationServiceProvider);
      } catch (e) {
        AppLogger.instance.log(
          'OfflineMutationService unavailable in playlist view: $e',
          level: 'D',
        );
        _mutations = null;
      }
      _session = _client.session;
      _playlistId = widget.playlist.id;
      _providers = ProviderScope.containerOf(context, listen: false);
      _navigator = Navigator.of(context);
      unawaited(_loadRights());
      unawaited(_loadEntries());
    }
  }

  @override
  void dispose() {
    for (final id in _pending.keys.toList()) {
      unawaited(_commitRemoval(id, leaving: true));
    }
    super.dispose();
  }

  Future<void> _loadRights() async {
    final session = _session;
    if (session == null || session.userId.isEmpty) return;
    final users = '${session.serverUrl}/Playlists/$_playlistId/Users';
    try {
      final result = await _client.dio.get<Map<String, dynamic>>(
        '$users/${session.userId}',
        options: _client.authedOptions(),
      );
      if (!mounted || !_sameSession) return;
      final data = result.data;
      final owner = data?['OwnerUserId'] == session.userId;
      if (!owner &&
          (data?['UserId'] != session.userId || data?['CanEdit'] != true)) {
        return;
      }
      setState(() {
        _editable = true;
        _owner = owner;
      });
      // The per-user endpoint grants editors and owners the same rights.
      // Only the owner can enumerate shares.
      if (!owner) {
        final shares = await _client.dio.get<dynamic>(
          users,
          options: _client.authedOptions(),
        );
        if (mounted && _sameSession && shares.data is List) {
          setState(() => _owner = true);
        }
      }
    } catch (e) {
      // Unknown permissions never grant a destructive action.
      AppLogger.instance.log('Load playlist rights failed: $e', level: 'D');
    }
  }

  Future<void> _loadEntries() async {
    try {
      final loaded = await _client.getPlaylistEntries(_playlistId);
      if (mounted && _sameSession) {
        final seen = <String>{};
        for (final row in loaded) {
          // The client falls back to the track ID for missing PlaylistItemId.
          final id = row.entryId;
          if (!seen.add(id) ||
              id.trim().isEmpty ||
              id == row.track.id ||
              id.contains(',')) {
            _ambiguous.add(id);
          }
        }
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
    } catch (e) {
      AppLogger.instance.log('Load playlist entries failed: $e', level: 'W');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deletePlaylist() async {
    if (!_owner || !_canEdit) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) {
        final dL10n = l10nOf(dCtx);
        return AlertDialog(
          title: Text(dL10n.playlistDeleteDialogTitle),
          content: Text(dL10n.playlistDeleteDialogBody(widget.playlist.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(dL10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dCtx, true),
              child: Text(dL10n.commonDelete),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted || !_canEdit) return;
    try {
      await _client.deleteItem(_playlistId);
      if (!mounted || !_sameSession) return;
      _editable = false;
      ref.invalidate(playlistsProvider);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          ref,
          l10nOf(context).playlistCouldNotDelete('$e'),
        );
      }
    }
  }

  void _removeEntry(String id) {
    if (!mounted ||
        !_canEdit ||
        _ambiguous.contains(id) ||
        _pending.containsKey(id) ||
        _writing.contains(id) ||
        !_entries.any((e) => e.entryId == id)) {
      return;
    }
    const window = Duration(seconds: 5);
    setState(() {
      _pending[id] = (
        timer: Timer(window, () => unawaited(_commitRemoval(id))),
        progress: AnimationController(vsync: this, duration: window)..forward(),
      );
    });
  }

  bool _endWindow(String id) {
    final pending = _pending.remove(id);
    if (pending == null) return false;
    pending.timer.cancel();
    pending.progress.dispose();
    return true;
  }

  Future<void> _commitRemoval(String id, {bool leaving = false}) async {
    if (!_endWindow(id)) return;
    if (!_canEdit) {
      if (!leaving) setState(() {});
      return;
    }
    if (!leaving) setState(() => _writing.add(id));
    // Keep the source list intact until success, so out-of-order failures
    // always restore the right row, even if the display order changed.
    var synced = true;
    try {
      if (_mutations != null) {
        synced = await _mutations!.removeItemsFromPlaylist(_playlistId, [id]);
      } else {
        await _client.removeItemsFromPlaylist(_playlistId, [id]);
      }
    } catch (e) {
      AppLogger.instance.log('Remove playlist entry failed: $e', level: 'W');
      final message = _navigator.mounted
          ? l10nOf(_navigator.context).playlistCouldNotRemoveTrack
          : 'Could not remove track from playlist.';
      if (mounted && _sameSession) {
        setState(() => _writing.remove(id));
        showAppToast(context, ref, l10nOf(context).playlistCouldNotRemoveTrack);
      } else if (_navigator.mounted && identical(_client.session, _session)) {
        ScaffoldMessenger.maybeOf(_navigator.context)
            ?.showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }
    if (!synced && mounted && _sameSession) {
      showAppToast(
        context,
        ref,
        l10nOf(context).menuSavedOfflineSyncWhenConnected,
      );
    }
    if (!identical(_client.session, _session)) return;
    if (mounted && _sameSession) {
      setState(() {
        _writing.remove(id);
        _entries.removeWhere((e) => e.entryId == id);
      });
    }
    // A route pop disposes the WidgetRef before the server replies.
    if (_navigator.mounted) _providers.invalidate(playlistsProvider);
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

  String _sortLabel(AppLocalizations l10n) => switch (_sort) {
    _PlaylistSort.playlistOrder => l10n.playlistSortDefaultOrder,
    _PlaylistSort.dateAddedDesc => l10n.playlistSortDateAdded,
    _PlaylistSort.releaseDateDesc => l10n.playlistSortDateReleased,
    _PlaylistSort.nameAsc => l10n.playlistSortName,
    _PlaylistSort.artistAsc => l10n.detailsArtistLabel,
    _PlaylistSort.albumAsc => l10n.detailsAlbumLabel,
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
    final l10n = l10nOf(context);
    final currentTrackId = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id),
    );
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
        : _entries.where((e) => !_writing.contains(e.entryId)).toList();
    final displayedEntries = _applySort(rawEntries);
    final tracks = displayedEntries.map((e) => e.track).toList();
    final isLoading = !widget.isFavorites && _loading;
    final collage = _collageUrls(tracks);
    final tintSource = (widget.playlist.artworkUrl?.isNotEmpty == true)
        ? widget.playlist.artworkUrl
        : (collage.isNotEmpty ? collage.first : null);
    final artScheme = ref.watch(albumArtSchemeProvider(tintSource)).value;
    final headerTint =
        artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        scheme.primaryContainer.withValues(alpha: 0.35);

    final allDownloaded =
        tracks.isNotEmpty &&
        ref.watch(
          downloadsProvider.select(
            (s) => tracks.every((t) => s.isDownloaded(t.id)),
          ),
        );
    final anyDownloading =
        tracks.isNotEmpty &&
        ref.watch(
          downloadProgressProvider.select(
            (m) => tracks.any((t) => m.containsKey(t.id)),
          ),
        );

    final runtime = _formatRuntime(tracks);
    final count = isLoading ? (widget.playlist.trackCount ?? 0) : tracks.length;
    final subtitle = [
      if (count > 0) l10n.playlistTrackCountSubtitle(count),
      if (runtime.isNotEmpty) runtime,
    ].join(' • ');

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 310 + 64 * (textScale - 1.0),
            pinned: true,
            actions: [
              PopupMenuButton<_PlaylistSort>(
                tooltip: l10n.playlistSortTooltip,
                icon: Icon(
                  Icons.sort_rounded,
                  color: _sort != _PlaylistSort.playlistOrder
                      ? scheme.primary
                      : null,
                ),
                initialValue: _sort,
                onSelected: (v) => setState(() => _sort = v),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _PlaylistSort.playlistOrder,
                    child: Text(l10n.playlistSortPlaylistOrder),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.dateAddedDesc,
                    child: Text(l10n.playlistSortDateAdded),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.releaseDateDesc,
                    child: Text(l10n.playlistSortDateReleased),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.nameAsc,
                    child: Text(l10n.playlistSortName),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.artistAsc,
                    child: Text(l10n.detailsArtistLabel),
                  ),
                  PopupMenuItem(
                    value: _PlaylistSort.albumAsc,
                    child: Text(l10n.detailsAlbumLabel),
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
                          backgroundColor: scheme.primary.withValues(
                            alpha: 0.18,
                          ),
                        )
                      : null,
                  tooltip: anyDownloading
                      ? l10n.downloadCancelTooltip
                      : (allDownloaded
                            ? l10n.downloadedLabel
                            : l10n.downloadPlaylistTooltip),
                  onPressed: allDownloaded
                      ? null
                      : anyDownloading
                      ? () {
                          unawaited(
                            ref
                                .read(downloadManagerProvider)
                                .cancelDownloads(tracks.map((t) => t.id)),
                          );
                          showAppToast(
                            context,
                            ref,
                            l10n.downloadCancelledToast,
                          );
                        }
                      : () {
                          final cap = ref
                              .read(settingsProvider)
                              .smartDownloadCapMb;
                          unawaited(
                            ref
                                .read(downloadManagerProvider)
                                .downloadTracks(tracks, maxCapMb: cap),
                          );
                          showAppToast(
                            context,
                            ref,
                            l10n.downloadingTracksCount(tracks.length),
                          );
                        },
                ),
              if (_owner && _canEdit)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: l10n.playlistDeleteTooltip,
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
                              color: AppTheme.mediaOverlayFg,
                              size: 56,
                            ),
                          )
                        else if (widget.playlist.artworkUrl != null &&
                            widget.playlist.artworkUrl!.isNotEmpty)
                          Semantics(
                            button: true,
                            label: l10n.playlistViewArtworkSemantics,
                            child: GestureDetector(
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
                                physics: const NeverScrollableScrollPhysics(),
                                padding: EdgeInsets.zero,
                                children: [
                                  for (final u in collage.take(4))
                                    ArtworkImage(url: u, size: 76, radius: 0),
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                              : () => unawaited(
                                  ref
                                      .read(audioHandlerProvider)
                                      .playQueue(tracks),
                                ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(l10n.commonPlay),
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
                                  unawaited(
                                    ref
                                        .read(audioHandlerProvider)
                                        .playQueue(shuffled),
                                  );
                                },
                          icon: const Icon(Icons.shuffle_rounded),
                          label: Text(l10n.commonShuffle),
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
                        l10n.playlistSortChip(_sortLabel(l10n)),
                        style: const TextStyle(fontSize: 12),
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onDeleted: () =>
                          setState(() => _sort = _PlaylistSort.playlistOrder),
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
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    widget.isFavorites
                        ? l10n.playlistFavoritesEmpty
                        : l10n.playlistEmpty,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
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
                  final id = entry.entryId;
                  final removable = _canEdit && !_ambiguous.contains(id);
                  final trackTile = MediaTrackTile(
                    track: track,
                    isCurrent: currentTrackId == track.id,
                    isPlaying: isPlaying,
                    enableSwipeActions: false,
                    onRemoveFromPlaylist: removable
                        ? () => _removeEntry(id)
                        : null,
                    onTap: () => unawaited(
                      ref
                          .read(audioHandlerProvider)
                          .playQueue(tracks, initialIndex: i),
                    ),
                  );
                  final playNextBg = Container(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.only(left: 16),
                    color: scheme.primary.withValues(alpha: 0.22),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.queue_play_next_rounded,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.playNextLabel,
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                  if (!removable) {
                    return EdgeSafeDismissible(
                      direction: widget.isFavorites
                          ? DismissDirection.horizontal
                          : DismissDirection.startToEnd,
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
                              l10n.addToQueueLabel,
                              style: TextStyle(
                                color: scheme.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.add_to_queue_rounded,
                              color: scheme.secondary,
                            ),
                          ],
                        ),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          await ref
                              .read(audioHandlerProvider)
                              .enqueueNext(track);
                          if (context.mounted) {
                            showAppToast(
                              context,
                              ref,
                              l10n.playingTrackNext(track.title),
                            );
                          }
                        } else {
                          await ref
                              .read(audioHandlerProvider)
                              .enqueueLast(track);
                          if (context.mounted) {
                            showAppToast(
                              context,
                              ref,
                              l10n.addedTrackToQueue(track.title),
                            );
                          }
                        }
                        return false;
                      },
                      child: trackTile,
                    );
                  }
                  return SwipeWithInlineUndo(
                    key: ValueKey('pl_$id'),
                    undoLabel: l10n.playlistRemovedUndo(track.title),
                    rightBackground: playNextBg,
                    onSwipeRight: () async {
                      await ref.read(audioHandlerProvider).enqueueNext(track);
                      if (context.mounted) {
                        showAppToast(
                          context,
                          ref,
                          l10n.playingTrackNext(track.title),
                        );
                      }
                    },
                    onRequestRemoval: () => _removeEntry(id),
                    countdown: _pending[id]?.progress,
                    onUndo: !_pending.containsKey(id)
                        ? null
                        : () {
                            if (mounted) setState(() => _endWindow(id));
                          },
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
