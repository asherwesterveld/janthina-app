import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/adaptive_layout.dart';
import '../../theme/app_theme.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/detail_shared_widgets.dart';
import '../../widgets/external_links.dart';
import '../../widgets/liquid_glass.dart';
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
    if (!(widget.album.kind == MediaKind.audiobook &&
        !widget.album.isUnowned)) {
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
    } catch (e) {
      AppLogger.instance.log('Load album tracks failed: $e', level: 'W');
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.album.kind == MediaKind.audiobook && !widget.album.isUnowned) {
      return AudiobookDetailView(book: widget.album, heroTag: widget.heroTag);
    }
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final artScheme = ref
        .watch(
          albumArtSchemeProvider((
            url: widget.album.artworkUrl,
            brightness: Theme.of(context).brightness,
          )),
        )
        .value;
    final currentTrackId = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id),
    );
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
    final headerTint =
        artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35);
    final scheme = Theme.of(context).colorScheme;
    final tracks = _tracks ?? const <AudioTrack>[];
    final totalRuntime = tracks.fold<Duration>(
      Duration.zero,
      (sum, t) => sum + t.duration,
    );
    final runtimeLabel = totalRuntime > Duration.zero
        ? formatHumanDuration(totalRuntime)
        : null;

    final layout = AdaptiveLayout.of(context);
    final useTwoPane =
        layout.isLandscape && MediaQuery.sizeOf(context).width >= 700;

    Widget buildDownloadAction({bool bare = false}) => CollectionDownloadButton(
      tracks: tracks,
      downloadTooltip: l10n.downloadAllTooltip,
      downloadingToastMessage: l10n.downloadingTracksCount(tracks.length),
      useLiquidGlass: liquidGlass,
      bare: bare,
    );

    Widget buildOpenAction({bool bare = false}) => LiquidGlassIconButton(
      enabled: liquidGlass,
      bare: bare,
      icon: Icons.open_in_new_rounded,
      tooltip: l10n.commonOpenInAnotherApp,
      onPressed: () => showOpenInAnotherAppSheet(
        context,
        '${widget.album.title} ${widget.album.artist}',
        kind: widget.album.kind,
      ),
    );

    Widget buildTopActions() {
      if (_isUnowned) return const SizedBox.shrink();
      final showDownload = tracks.isNotEmpty;
      if (liquidGlass && showDownload) {
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: LiquidGlassActionGroup(
            enabled: true,
            children: [
              buildDownloadAction(bare: true),
              buildOpenAction(bare: true),
            ],
          ),
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDownload) buildDownloadAction(),
          buildOpenAction(),
        ],
      );
    }

    VoidCallback? onArtistTap = widget.album.artistId != null
        ? () {
            final artistName = widget.album.artist.trim();
            final ownedArtists =
                ref.read(artistsProvider).value ?? const <ArtistItem>[];
            final ownedMatch = ownedArtists
                .where((a) => a.name.toLowerCase() == artistName.toLowerCase())
                .firstOrNull;
            unawaited(
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ArtistDetailScreen(
                    artist:
                        ownedMatch ??
                        ArtistItem(
                          id: widget.album.artistId!,
                          name: widget.album.artist,
                          source: widget.album.source,
                        ),
                  ),
                ),
              ),
            );
          }
        : null;

    final metaLine = [
      widget.album.artist,
      if (widget.album.year != null) '${widget.album.year}',
      if (tracks.isNotEmpty) l10n.playlistTrackCount(tracks.length),
      ?runtimeLabel,
    ].join(' • ');

    Widget buildActionButtons() => _isUnowned
        ? Row(
            children: [
              Expanded(
                child: MediaRequestButton(
                  title: widget.album.title,
                  artist: widget.album.artist,
                  album: widget.album.title,
                  kind: 'album',
                  externalId: widget.album.id,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: LiquidGlassButton(
                  enabled: liquidGlass,
                  style: LiquidGlassButtonStyle.tonal,
                  expand: true,
                  onPressed: () => showOpenInAnotherAppSheet(
                    context,
                    '${widget.album.title} ${widget.album.artist}',
                    kind: widget.album.kind,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(l10n.commonOpenInApp),
                ),
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: LiquidGlassButton(
                  enabled: liquidGlass,
                  expand: true,
                  onPressed: tracks.isEmpty
                      ? null
                      : () => unawaited(
                          ref.read(audioHandlerProvider).playQueue(tracks),
                        ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    widget.album.kind == MediaKind.audiobook
                        ? l10n.commonListen
                        : l10n.commonPlay,
                  ),
                ),
              ),
              if (widget.album.kind == MediaKind.music) ...[
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: LiquidGlassButton(
                    enabled: liquidGlass,
                    style: LiquidGlassButtonStyle.tonal,
                    expand: true,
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
          tooltip: l10n.commonMoreOptions,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.more_vert_rounded, size: 20),
          onPressed: () => showTrackOptionsSheet(context, ref, track),
        ),
        onTap: () => unawaited(
          ref.read(audioHandlerProvider).playQueue(tracks, initialIndex: index),
        ),
      );
      if (_isUnowned) {
        return GrayscaleIf(enabled: true, child: tile);
      }
      return QueueSwipeDismissible(
        key: ValueKey('alb_${track.id}_$index'),
        hapticFeedback: false,
        onPlayNext: () async {
          await ref.read(audioHandlerProvider).enqueueNext(track);
          if (context.mounted) {
            showAppToast(context, ref, l10n.playingTrackNext(track.title));
          }
        },
        onAddToQueue: () async {
          await ref.read(audioHandlerProvider).enqueueLast(track);
          if (context.mounted) {
            showAppToast(context, ref, l10n.addedTrackToQueue(track.title));
          }
        },
        child: tile,
      );
    }

    if (useTwoPane) {
      final isTab = layout.isTabletLandscape;
      final paneWidth = isTab ? 360.0 : 290.0;
      final artSize = isTab ? 220.0 : 150.0;
      final scaffoldContent = Row(
        children: [
          Container(
            width: paneWidth,
            decoration: liquidGlass
                ? null
                : BoxDecoration(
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
                        LiquidGlassBackButton(enabled: liquidGlass),
                        const Spacer(),
                        buildTopActions(),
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
                              tag:
                                  widget.heroTag ??
                                  'album_art_${widget.album.id}',
                              child: Semantics(
                                button: true,
                                label: l10n.albumViewArtworkSemantics,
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
                            Semantics(
                              button: onArtistTap != null,
                              label: metaLine,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: onArtistTap,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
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
                            ),
                            SizedBox(height: isTab ? 20 : 14),
                            buildActionButtons(),
                            if (widget.album.isUnownedBook &&
                                widget.album.overview != null &&
                                widget.album.overview!.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              LiquidGlassCard(
                                enabled: liquidGlass,
                                enableBlur: false,
                                radius: 14,
                                fallbackColor: scheme.surfaceContainerLow,
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.albumAboutBook,
                                      style: const TextStyle(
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
        );
      return Scaffold(
        body: liquidGlass
            ? DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0.0, 0.55, 1.0],
                    colors: [
                      headerTint,
                      headerTint.withValues(alpha: 0.22),
                      scheme.surface,
                    ],
                  ),
                ),
                child: scaffoldContent,
              )
            : scaffoldContent,
      );
    }

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0);

    final scrollView = CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340 + 64 * (textScale - 1.0),
            pinned: true,
            backgroundColor: liquidGlass ? AppTheme.transparent : null,
            surfaceTintColor: liquidGlass ? AppTheme.transparent : null,
            leading: LiquidGlassBackButton(enabled: liquidGlass),
            actions: [buildTopActions()],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: liquidGlass
                    ? null
                    : BoxDecoration(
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
                          child: Semantics(
                            button: true,
                            label: l10n.albumViewArtworkSemantics,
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
                                  size: 164,
                                  radius: 12,
                                  kind: widget.album.kind,
                                ),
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
                        Semantics(
                          button: onArtistTap != null,
                          label: metaLine,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: onArtistTap,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Text(
                                metaLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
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
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: buildActionButtons(),
            ),
          ),
          if (widget.album.isUnownedBook &&
              widget.album.overview != null &&
              widget.album.overview!.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: LiquidGlassCard(
                  enabled: liquidGlass,
                  enableBlur: false,
                  radius: 14,
                  fallbackColor: scheme.surfaceContainerLow,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.albumAboutBook,
                        style: const TextStyle(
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
              itemBuilder: buildTrackRow,
            ),
          SliverToBoxAdapter(
            child: SizedBox(
              height:
                  AppSpacing.playerBottomClearance +
                  MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      );
    return Scaffold(
      body: liquidGlass
          ? DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.45, 0.80, 1.0],
                  colors: [
                    headerTint,
                    headerTint.withValues(alpha: 0.35),
                    scheme.surface.withValues(alpha: 0.94),
                    scheme.surface,
                  ],
                ),
              ),
              child: scrollView,
            )
          : scrollView,
    );
  }
}
