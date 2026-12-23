import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../theme/adaptive_layout.dart';
import '../../theme/app_theme.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/edge_safe_dismissible.dart';
import '../../widgets/external_links.dart';
import '../../widgets/playing_indicator.dart';
import 'artist_detail_screen.dart';
import 'audiobook_detail_view.dart';

class AlbumDetailScreen extends ConsumerStatefulWidget {
  const AlbumDetailScreen({super.key, required this.album, this.heroTag});

  final AlbumItem album;
  final String? heroTag;

  @override
  ConsumerState<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends ConsumerState<AlbumDetailScreen> {
  List<AudioTrack>? _tracks;
  bool _loading = true;

  bool get _isUnowned =>
      widget.album.isUnowned || widget.album.id.startsWith('unowned_');

  @override
  void initState() {
    super.initState();
    if (!(widget.album.kind == MediaKind.audiobook && !widget.album.isUnowned)) {
      unawaited(_loadTracks());
    }
  }

  Future<void> _loadTracks() async {
    if (widget.album.isUnownedAlbum) {
      final found = await ref
          .read(discoveryServiceProvider)
          .getUnownedAlbumTracks(widget.album);
      if (mounted) {
        setState(() {
          _tracks = found;
          _loading = false;
        });
      }
      return;
    }
    if (widget.album.isUnownedBook) {
      if (mounted) {
        setState(() {
          _tracks = const [];
          _loading = false;
        });
      }
      return;
    }
    final repo = ref.read(libraryRepositoryProvider);
    final cached = await repo.getCachedAlbumTracks(widget.album.id);
    if (cached.isNotEmpty && mounted) {
      setState(() {
        _tracks = cached;
        _loading = false;
      });
    }
    try {
      final fresh = await repo.getAlbumTracks(
        widget.album.id,
        kind: widget.album.kind,
      );
      if (mounted) {
        setState(() {
          _tracks = fresh;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.album.kind == MediaKind.audiobook && !widget.album.isUnowned) {
      return AudiobookDetailView(
        book: widget.album,
        heroTag: widget.heroTag,
      );
    }
    final artScheme =
        ref.watch(albumArtSchemeProvider(widget.album.artworkUrl)).value;
    final currentTrackId =
        ref.watch(playbackProvider.select((s) => s.currentTrack?.id));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
    final headerTint = artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35);
    final scheme = Theme.of(context).colorScheme;
    final tracks = _tracks ?? const <AudioTrack>[];
    final allDownloaded = tracks.isNotEmpty &&
        !_isUnowned &&
        ref.watch(
          downloadsProvider.select(
            (s) => tracks.every((t) => s.isDownloaded(t.id)),
          ),
        );
    final anyDownloading = tracks.isNotEmpty &&
        !_isUnowned &&
        ref.watch(
          downloadProgressProvider.select(
            (m) => tracks.any((t) => m.containsKey(t.id)),
          ),
        );
    final totalRuntime = tracks.fold<Duration>(
      Duration.zero,
      (sum, t) => sum + t.duration,
    );
    final runtimeLabel = totalRuntime > Duration.zero
        ? (totalRuntime.inHours > 0
            ? '${totalRuntime.inHours}h ${totalRuntime.inMinutes.remainder(60)}m'
            : '${totalRuntime.inMinutes}m')
        : null;

    final layout = AdaptiveLayout.of(context);
    final useTwoPane =
        layout.isLandscape && MediaQuery.sizeOf(context).width >= 700;

    Widget buildDownloadAction() => IconButton(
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
                  backgroundColor: scheme.primary.withValues(alpha: 0.18),
                )
              : null,
          tooltip: anyDownloading
              ? 'Cancel download'
              : (allDownloaded ? 'Downloaded' : 'Download all'),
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
                      final cap = ref.read(settingsProvider).smartDownloadCapMb;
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
        );

    Widget buildOpenAction() => IconButton(
          icon: const Icon(Icons.open_in_new_rounded),
          tooltip: 'Open in another app',
          onPressed: () => showOpenInAnotherAppSheet(
            context,
            '${widget.album.title} ${widget.album.artist}',
            kind: widget.album.kind,
          ),
        );

    VoidCallback? onArtistTap = widget.album.artistId != null
        ? () {
            final artistName = widget.album.artist.trim();
            final ownedArtists =
                ref.read(artistsProvider).value ?? const <ArtistItem>[];
            final ownedMatch = ownedArtists.cast<ArtistItem?>().firstWhere(
                  (a) => a!.name.toLowerCase() == artistName.toLowerCase(),
                  orElse: () => null,
                );
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ArtistDetailScreen(
                  artist: ownedMatch ??
                      ArtistItem(
                        id: widget.album.artistId!,
                        name: widget.album.artist,
                        source: widget.album.source,
                      ),
                ),
              ),
            );
          }
        : null;

    final metaLine = [
      widget.album.artist,
      if (widget.album.year != null) '${widget.album.year}',
      if (tracks.isNotEmpty) '${tracks.length} tracks',
      ?runtimeLabel,
    ].join(' • ');

    Widget buildActionButtons() => _isUnowned
        ? Row(
            children: [
              Expanded(
                child: Builder(
                  builder: (context) {
                    ref.watch(mediaRequestsProvider);
                    final isRequested = ref
                            .read(mediaRequestsProvider.notifier)
                            .findMatch(
                              externalId: widget.album.id,
                              title: widget.album.title,
                              artist: widget.album.artist,
                            ) !=
                        null;
                    void onTap() => toggleMediaRequest(
                          context,
                          ref,
                          title: widget.album.title,
                          artist: widget.album.artist,
                          album: widget.album.title,
                          kind: 'album',
                          externalId: widget.album.id,
                        );
                    if (isRequested) {
                      return FilledButton.tonalIcon(
                        onPressed: onTap,
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text('Requested'),
                      );
                    }
                    return FilledButton.icon(
                      onPressed: onTap,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      label: const Text('Request'),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => showOpenInAnotherAppSheet(
                    context,
                    '${widget.album.title} ${widget.album.artist}',
                    kind: widget.album.kind,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Open in app'),
                ),
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: tracks.isEmpty
                      ? null
                      : () =>
                          ref.read(audioHandlerProvider).playQueue(tracks),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    widget.album.kind == MediaKind.audiobook
                        ? 'Listen'
                        : 'Play',
                  ),
                ),
              ),
              if (widget.album.kind == MediaKind.music) ...[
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
                    label: const Text('Shuffle'),
                  ),
                ),
              ],
            ],
          );

    Widget buildTrackRow(BuildContext context, int index) {
      final track = tracks[index];
      final isCurrent = currentTrackId == track.id;
      final tile = ListTile(
        leading: SizedBox(
          width: 32,
          child: Center(
            child: isCurrent
                ? PlayingBarsIndicator(isPlaying: isPlaying, size: 16)
                : Text(
                    '${track.trackNumber ?? index + 1}',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
          ),
        ),
        title: Text(
          track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isCurrent ? scheme.primary : null,
            fontWeight: isCurrent ? FontWeight.w700 : null,
          ),
        ),
        subtitle: Text(
          formatDuration(track.duration),
          style: const TextStyle(fontSize: 12),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert_rounded, size: 20),
          onPressed: () => showTrackOptionsSheet(context, ref, track),
        ),
        onTap: () => ref
            .read(audioHandlerProvider)
            .playQueue(tracks, initialIndex: index),
      );
      if (_isUnowned) {
        return GrayscaleIf(enabled: true, child: tile);
      }
      return EdgeSafeDismissible(
        key: ValueKey('alb_${track.id}_$index'),
        background: Container(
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
        ),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 16),
          color: scheme.secondary.withValues(alpha: 0.22),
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
        child: tile,
      );
    }

    if (useTwoPane) {
      final isTab = layout.isTabletLandscape;
      final paneWidth = isTab ? 360.0 : 290.0;
      final artSize = isTab ? 220.0 : 150.0;
      return Scaffold(
        body: Row(
          children: [
            Container(
              width: paneWidth,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [headerTint, scheme.surface],
                ),
              ),
              child: SafeArea(
                right: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded),
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          const Spacer(),
                          if (tracks.isNotEmpty && !_isUnowned)
                            buildDownloadAction(),
                          if (!_isUnowned) buildOpenAction(),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          isTab ? 24 : 16,
                          isTab ? 16 : 6,
                          isTab ? 24 : 16,
                          96,
                        ),
                        child: Column(
                          children: [
                            Hero(
                              tag: widget.heroTag ??
                                  'album_art_${widget.album.id}',
                              child: GestureDetector(
                                onTap: () => showFullScreenArtwork(
                                  context,
                                  url: widget.album.artworkUrl,
                                  title: widget.album.title,
                                  kind: widget.album.kind,
                                ),
                                child: GrayscaleIf(
                                  enabled: _isUnowned,
                                  child: ArtworkImage(
                                    url: highResArtworkUrl(
                                      widget.album.artworkUrl,
                                    ),
                                    size: artSize,
                                    radius: 14,
                                    kind: widget.album.kind,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: isTab ? 18 : 12),
                            Text(
                              widget.album.title,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isTab ? 22 : 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: onArtistTap,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                child: Text(
                                  metaLine,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: isTab ? 20 : 14),
                            buildActionButtons(),
                            if (widget.album.isUnownedBook &&
                                widget.album.overview != null &&
                                widget.album.overview!.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'About this book',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      widget.album.overview!,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.45,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SafeArea(
                left: false,
                child: (_loading && tracks.isEmpty)
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(8, 12, 12, 110),
                        itemCount: tracks.length,
                        itemBuilder: buildTrackRow,
                      ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            actions: [
              if (tracks.isNotEmpty && !_isUnowned) buildDownloadAction(),
              if (!_isUnowned) buildOpenAction(),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      headerTint,
                      Theme.of(context).colorScheme.surface,
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 44, 20, 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Hero(
                          tag: widget.heroTag ?? 'album_art_${widget.album.id}',
                          child: GestureDetector(
                            onTap: () => showFullScreenArtwork(
                              context,
                              url: widget.album.artworkUrl,
                              title: widget.album.title,
                              kind: widget.album.kind,
                            ),
                            child: GrayscaleIf(
                              enabled: _isUnowned,
                              child: ArtworkImage(
                                url: highResArtworkUrl(widget.album.artworkUrl),
                                size: 164,
                                radius: 12,
                                kind: widget.album.kind,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.album.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: widget.album.artistId != null
                              ? () {
                                  final artistName = widget.album.artist.trim();
                                  final ownedArtists =
                                      ref.read(artistsProvider).value ??
                                          const <ArtistItem>[];
                                  final ownedMatch = ownedArtists
                                      .cast<ArtistItem?>()
                                      .firstWhere(
                                        (a) =>
                                            a!.name.toLowerCase() ==
                                            artistName.toLowerCase(),
                                        orElse: () => null,
                                      );
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => ArtistDetailScreen(
                                        artist: ownedMatch ??
                                            ArtistItem(
                                              id: widget.album.artistId!,
                                              name: widget.album.artist,
                                              source: widget.album.source,
                                            ),
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            child: Text(
                              [
                                widget.album.artist,
                                if (widget.album.year != null)
                                  '${widget.album.year}',
                                if (tracks.isNotEmpty)
                                  '${tracks.length} tracks',
                                ?runtimeLabel,
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: _isUnowned
                  ? Row(
                      children: [
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              ref.watch(mediaRequestsProvider);
                              final isRequested = ref
                                      .read(mediaRequestsProvider.notifier)
                                      .findMatch(
                                        externalId: widget.album.id,
                                        title: widget.album.title,
                                        artist: widget.album.artist,
                                      ) !=
                                  null;
                              void onTap() => toggleMediaRequest(
                                    context,
                                    ref,
                                    title: widget.album.title,
                                    artist: widget.album.artist,
                                    album: widget.album.title,
                                    kind: 'album',
                                    externalId: widget.album.id,
                                  );
                              if (isRequested) {
                                return FilledButton.tonalIcon(
                                  onPressed: onTap,
                                  icon: const Icon(Icons.check_circle_rounded),
                                  label: const Text('Requested'),
                                );
                              }
                              return FilledButton.icon(
                                onPressed: onTap,
                                icon: const Icon(
                                  Icons.add_circle_outline_rounded,
                                ),
                                label: const Text('Request'),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () => showOpenInAnotherAppSheet(
                              context,
                              '${widget.album.title} ${widget.album.artist}',
                              kind: widget.album.kind,
                            ),
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Open in app'),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: tracks.isEmpty
                                ? null
                                : () => ref
                                    .read(audioHandlerProvider)
                                    .playQueue(tracks),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(
                              widget.album.kind == MediaKind.audiobook
                                  ? 'Listen'
                                  : 'Play',
                            ),
                          ),
                        ),
                        if (widget.album.kind == MediaKind.music) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () {
                                      final shuffled =
                                          List<AudioTrack>.from(tracks)
                                            ..shuffle();
                                      unawaited(
                                        ref
                                            .read(audioHandlerProvider)
                                            .playQueue(shuffled),
                                      );
                                    },
                              icon: const Icon(Icons.shuffle_rounded),
                              label: const Text('Shuffle'),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          if (widget.album.isUnownedBook &&
              widget.album.overview != null &&
              widget.album.overview!.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'About this book',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.album.overview!,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_loading && tracks.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else
            SliverList.builder(
              itemCount: tracks.length,
              itemBuilder: (context, index) {
                final track = tracks[index];
                final isCurrent = currentTrackId == track.id;
                final tile = ListTile(
                  leading: SizedBox(
                    width: 32,
                    child: Center(
                      child: isCurrent
                          ? PlayingBarsIndicator(
                              isPlaying: isPlaying,
                              size: 16,
                            )
                          : Text(
                              '${track.trackNumber ?? index + 1}',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                    ),
                  ),
                  title: Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent
                          ? Theme.of(context).colorScheme.primary
                          : null,
                      fontWeight: isCurrent ? FontWeight.w700 : null,
                    ),
                  ),
                  subtitle: Text(
                    formatDuration(track.duration),
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onPressed: () => showTrackOptionsSheet(context, ref, track),
                  ),
                  onTap: () => ref
                      .read(audioHandlerProvider)
                      .playQueue(tracks, initialIndex: index),
                );
                if (_isUnowned) {
                  return GrayscaleIf(enabled: true, child: tile);
                }
                return EdgeSafeDismissible(
                  key: ValueKey('alb_${track.id}_$index'),
                  background: Container(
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
                          'Play next',
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  secondaryBackground: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 16),
                    color: scheme.secondary.withValues(alpha: 0.22),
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
                        Icon(
                          Icons.add_to_queue_rounded,
                          color: scheme.secondary,
                        ),
                      ],
                    ),
                  ),
                  confirmDismiss: (direction) async {
                    if (direction == DismissDirection.startToEnd) {
                      await ref.read(audioHandlerProvider).enqueueNext(track);
                      if (context.mounted) {
                        showAppToast(
                          context,
                          ref,
                          'Playing "${track.title}" next',
                        );
                      }
                    } else {
                      await ref.read(audioHandlerProvider).enqueueLast(track);
                      if (context.mounted) {
                        showAppToast(
                          context,
                          ref,
                          'Added "${track.title}" to queue',
                        );
                      }
                    }
                    return false;
                  },
                  child: tile,
                );
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 150)),
        ],
      ),
    );
  }
}
