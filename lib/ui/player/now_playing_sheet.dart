import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../core/audio/app_audio_handler.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/cast_sheet.dart';
import '../widgets/external_links.dart';
import '../widgets/playing_indicator.dart';

enum _PlayerPanel { artwork, queue, lyrics, bookmarks }

class NowPlayingSheet extends ConsumerStatefulWidget {
  const NowPlayingSheet({
    super.key,
    required this.controller,
    required this.minHeight,
    required this.bottomNavHeight,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    required this.onOpenFavorites,
  });

  final AnimationController controller;
  final double minHeight;
  final double bottomNavHeight;
  final void Function(AlbumItem album) onOpenAlbum;
  final void Function(ArtistItem artist) onOpenArtist;
  final VoidCallback onOpenFavorites;

  @override
  ConsumerState<NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends ConsumerState<NowPlayingSheet> {
  _PlayerPanel _panel = _PlayerPanel.artwork;
  int _swipeDirection = 1;

  PageController? _coverPageCtrl;
  int _syncedPageIndex = -1;
  String _syncedQueueKey = '';
  bool _isProgrammaticJump = false;

  final ScrollController _lyricsScrollCtrl = ScrollController();
  int _lastScrolledLyricIdx = -1;
  String? _lastLyricsTrackId;

  @override
  void dispose() {
    _coverPageCtrl?.dispose();
    _lyricsScrollCtrl.dispose();
    super.dispose();
  }

  void _syncCoverPageController(PlaybackSnapshot playback) {
    final currentIndex = playback.currentIndex;
    if (currentIndex < 0 || playback.queue.isEmpty) return;
    final qKey = '${Object.hashAll(playback.queue.map((t) => t.id))}_${playback.queue.length}';

    final needsFreshCtrl = _coverPageCtrl == null ||
        _syncedQueueKey != qKey ||
        (!_coverPageCtrl!.hasClients &&
            _coverPageCtrl!.initialPage != currentIndex);

    if (needsFreshCtrl) {
      _coverPageCtrl?.dispose();
      _coverPageCtrl = PageController(initialPage: currentIndex);
      _syncedQueueKey = qKey;
      _syncedPageIndex = currentIndex;
      return;
    }

    if (_syncedPageIndex != currentIndex) {
      _syncedPageIndex = currentIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !(_coverPageCtrl?.hasClients ?? false)) return;
        final currentPage = _coverPageCtrl!.page?.round() ?? -1;
        if (currentPage != currentIndex) {
          _isProgrammaticJump = true;
          _coverPageCtrl!
              .animateToPage(
                currentIndex,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
              )
              .whenComplete(() => _isProgrammaticJump = false);
        }
      });
    }
  }

  void _expand() {
    widget.controller.animateTo(
      1.0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _collapse() {
    setState(() => _panel = _PlayerPanel.artwork);
    widget.controller.animateTo(
      0.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _onDragUpdate(DragUpdateDetails details, double maxTravel) {
    if (maxTravel <= 0) return;
    final delta = -details.primaryDelta! / maxTravel;
    widget.controller.value = (widget.controller.value + delta).clamp(0.0, 1.0);
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -450) {
      _expand();
    } else if (velocity > 450) {
      _collapse();
    } else if (widget.controller.value > 0.35) {
      _expand();
    } else {
      _collapse();
    }
  }

  void _onDragCancel() {
    if (widget.controller.value > 0.5) {
      _expand();
    } else {
      _collapse();
    }
  }

  void _handleMiniHorizontalSwipe(
    DragEndDetails details,
    AppAudioHandler handler,
  ) {
    final v = details.primaryVelocity ?? 0;
    if (v < -280) {
      setState(() => _swipeDirection = 1);
      handler.skipToNext();
    } else if (v > 280) {
      setState(() => _swipeDirection = -1);
      handler.skipToPrevious();
    }
  }

  void _navigateToAlbum(AudioTrack track) {
    if (track.albumId == null || track.albumId!.isEmpty) return;
    _collapse();
    widget.onOpenAlbum(
      AlbumItem(
        id: track.albumId!,
        title: track.album ?? track.title,
        artist: track.artist,
        artistId: track.artistId,
        artworkUrl: track.artworkUrl,
        kind: track.kind,
      ),
    );
  }

  void _navigateToArtist(AudioTrack track) {
    if (track.artistId == null || track.artistId!.isEmpty) return;
    _collapse();
    widget.onOpenArtist(
      ArtistItem(
        id: track.artistId!,
        name: track.artist.split(',').first.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watch only structural playback fields; position ticks live inside _MiniPlayerProgressBar & _FullPlayerSeekBar.
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    if (track == null) return const SizedBox.shrink();
    ref.watch(
      playbackProvider.select(
        (s) => (
          s.queue,
          s.currentIndex,
          s.isPlaying,
          s.isBuffering,
          s.speed,
          s.shuffleEnabled,
          s.repeatMode,
          s.sleepTimerEndsAt,
          s.sleepAtEndOfTrack,
        ),
      ),
    );
    final playback = ref.read(playbackProvider);

    _syncCoverPageController(playback);

    final handler = ref.read(audioHandlerProvider);
    final artScheme = ref.watch(albumArtSchemeProvider(track.artworkUrl)).value;
    final themeScheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final accent = artScheme?.primary ?? themeScheme.primary;
    final fg = themeScheme.onSurface;
    final fgMuted = themeScheme.onSurfaceVariant;

    final solidBase = themeScheme.surface;
    final miniSolid = themeScheme.surfaceContainerLow;
    final tintAlpha = isLight ? 0.25 : 0.62;
    final fullTop = Color.alphaBlend(
      (artScheme?.primaryContainer ?? themeScheme.primaryContainer)
          .withValues(alpha: tintAlpha),
      solidBase,
    );
    final fullMid = Color.alphaBlend(
      (artScheme?.surfaceContainerLow ?? themeScheme.surfaceContainerLow)
          .withValues(alpha: isLight ? 0.45 : 0.85),
      solidBase,
    );

    final size = MediaQuery.sizeOf(context);
    final screenHeight = size.height;
    final screenWidth = size.width;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxTravel =
        screenHeight - widget.minHeight - widget.bottomNavHeight - bottomInset;

    // Extra-large YTM-proportioned album art (10px left/right margin), balanced right above title
    final topBarBottom = topInset + 56.0;
    final controlsTop = screenHeight - bottomInset - 252.0;
    final availableArtHeight = (controlsTop - topBarBottom).clamp(260.0, 560.0);
    final fullArtSize = (screenWidth - 20)
        .clamp(280.0, availableArtHeight - 8)
        .clamp(280.0, 480.0);
    final fullArtLeft = (screenWidth - fullArtSize) / 2;
    final fullArtTop =
        topBarBottom + ((availableArtHeight - fullArtSize) * 0.68).clamp(16.0, 140.0);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final t = widget.controller.value;
        final currentHeight = lerpDouble(widget.minHeight, screenHeight, t)!;
        final bottomOffset =
            lerpDouble(widget.bottomNavHeight + bottomInset, 0, t)!;

        final topColor = Color.lerp(miniSolid, fullTop, t)!;
        final midColor = Color.lerp(miniSolid, fullMid, t)!;
        final botColor = Color.lerp(miniSolid, solidBase, t)!;

        final artSize = lerpDouble(50, fullArtSize, t)!;
        final artLeft = lerpDouble(12, fullArtLeft, t)!;
        final artTop = lerpDouble(8, fullArtTop, t)!;
        final artRadius = lerpDouble(4, 14, t)!;
        final showMorphArt = _panel == _PlayerPanel.artwork || t < 0.2;

        // Faster dim for non-cover full-player UI when minimizing
        final fullUiOpacity = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
        final miniUiOpacity = (1.0 - (t / 0.25)).clamp(0.0, 1.0);

        // Allow sheet vertical drag everywhere EXCEPT inside Queue / Lyrics panels
        final allowSheetVerticalDrag =
            _panel == _PlayerPanel.artwork || t < 0.5;

        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomOffset),
            child: SizedBox(
              height: currentHeight,
              width: double.infinity,
              child: GestureDetector(
                onVerticalDragUpdate: allowSheetVerticalDrag
                    ? (d) => _onDragUpdate(d, maxTravel)
                    : null,
                onVerticalDragEnd: allowSheetVerticalDrag ? _onDragEnd : null,
                onVerticalDragCancel:
                    allowSheetVerticalDrag ? _onDragCancel : null,
                child: Material(
                  color: solidBase,
                  child: Container(
                    decoration: BoxDecoration(
                      border: t < 0.05
                          ? Border(
                              top: BorderSide(
                                color: fg.withValues(alpha: 0.09),
                              ),
                            )
                          : null,
                      gradient: t < 0.02
                          ? null
                          : LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [topColor, midColor, botColor],
                            ),
                      color: t < 0.02 ? miniSolid : null,
                    ),
                    child: Stack(
                      children: [
                        // Full-screen player UI (dims quickly when minimizing)
                        if (fullUiOpacity > 0.01)
                          Opacity(
                            opacity: fullUiOpacity,
                            child: _buildFullPlayer(
                              context,
                              playback,
                              track,
                              accent,
                              fg,
                              fgMuted,
                              fullArtSize,
                              maxTravel,
                            ),
                          ),

                        // Mini-player UI (appears cleanly near the bottom)
                        if (miniUiOpacity > 0.01)
                          Opacity(
                            opacity: miniUiOpacity,
                            child: _buildMiniPlayer(
                              context,
                              playback,
                              track,
                              accent,
                              fg,
                              fgMuted,
                            ),
                          ),

                        // Native PageView 1:1 horizontal swipe when fully expanded;
                        // Single smooth morphing ArtworkImage during expand/collapse!
                        if (showMorphArt && t >= 0.98 && playback.queue.length > 1)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: fullArtTop,
                            height: fullArtSize,
                            child: Builder(
                              builder: (context) {
                                // Ensure fresh initialPage whenever PageView mounts after collapse/drag
                                if (_coverPageCtrl == null ||
                                    (!_coverPageCtrl!.hasClients &&
                                        _coverPageCtrl!.initialPage !=
                                            playback.currentIndex)) {
                                  _coverPageCtrl?.dispose();
                                  _coverPageCtrl = PageController(
                                    initialPage: playback.currentIndex,
                                  );
                                  _syncedPageIndex = playback.currentIndex;
                                }
                                return PageView.builder(
                                  key: ValueKey('pv_$_syncedQueueKey'),
                                  controller: _coverPageCtrl,
                                  itemCount: playback.queue.length,
                                  onPageChanged: (idx) {
                                    if (_isProgrammaticJump) return;
                                    if (idx != playback.currentIndex) {
                                      _syncedPageIndex = idx;
                                      handler.jumpToQueueIndex(idx);
                                    }
                                  },
                                  itemBuilder: (context, idx) {
                                    final qTrack = playback.queue[idx];
                                    final isUnowned = qTrack.isUnowned;
                                    return Center(
                                      child: SizedBox(
                                        width: fullArtSize,
                                        height: fullArtSize,
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            DecoratedBox(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withValues(
                                                      alpha: 0.35,
                                                    ),
                                                    blurRadius: 28,
                                                    offset:
                                                        const Offset(0, 14),
                                                  ),
                                                ],
                                              ),
                                              child: GrayscaleIf(
                                                enabled: isUnowned,
                                                child: ArtworkImage(
                                                  key: ValueKey(
                                                    'pv_art_${qTrack.id}',
                                                  ),
                                                  url: highResArtworkUrl(
                                                    qTrack.artworkUrl,
                                                  ),
                                                  size: fullArtSize,
                                                  radius: 14,
                                                  kind: qTrack.kind,
                                                ),
                                              ),
                                            ),
                                            if (isUnowned)
                                              _UnownedArtOverlay(
                                                track: qTrack,
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          )
                        else if (showMorphArt)
                          Positioned(
                            left: artLeft,
                            top: artTop,
                            width: artSize,
                            height: artSize,
                            child: GestureDetector(
                              onTap: t < 0.5 ? _expand : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius:
                                          BorderRadius.circular(artRadius),
                                      boxShadow: t > 0.25
                                          ? [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withValues(alpha: 0.35 * t),
                                                blurRadius: 28 * t,
                                                offset: Offset(0, 14 * t),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: GrayscaleIf(
                                      enabled: track.isUnowned,
                                      child: ArtworkImage(
                                        key: ValueKey('morph_${track.id}'),
                                        url: t > 0.3
                                            ? highResArtworkUrl(
                                                track.artworkUrl,
                                              )
                                            : track.artworkUrl,
                                        size: artSize,
                                        radius: artRadius,
                                        kind: track.kind,
                                      ),
                                    ),
                                  ),
                                  if (t > 0.7 && track.isUnowned)
                                    _UnownedArtOverlay(track: track),
                                ],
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
        );
      },
    );
  }

  Widget _buildMiniPlayer(
    BuildContext context,
    PlaybackSnapshot playback,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted,
  ) {
    final handler = ref.read(audioHandlerProvider);

    return GestureDetector(
      onHorizontalDragEnd: (d) => _handleMiniHorizontalSwipe(d, handler),
      child: InkWell(
        onTap: _expand,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: Row(
                  children: [
                    const SizedBox(width: 50 + 12),
                    Expanded(
                      child: ClipRect(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          transitionBuilder: (child, anim) {
                            final slide = Tween<Offset>(
                              begin: Offset(0.35 * _swipeDirection, 0),
                              end: Offset.zero,
                            ).animate(
                              CurvedAnimation(
                                parent: anim,
                                curve: Curves.easeOutCubic,
                              ),
                            );
                            return FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: slide,
                                child: child,
                              ),
                            );
                          },
                          child: Align(
                            key: ValueKey('mini_meta_${track.id}'),
                            alignment: Alignment.centerLeft,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: fg,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: fgMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (playback.isBuffering)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else
                      IconButton(
                        icon: Icon(
                          playback.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 28,
                          color: fg,
                        ),
                        onPressed:
                            playback.isPlaying ? handler.pause : handler.play,
                      ),
                    IconButton(
                      icon: Icon(
                        track.kind.isLongForm
                            ? Icons.forward_30_rounded
                            : Icons.skip_next_rounded,
                        size: 24,
                        color: fg,
                      ),
                      onPressed: track.kind.isLongForm
                          ? handler.fastForward
                          : () {
                              setState(() => _swipeDirection = 1);
                              handler.skipToNext();
                            },
                    ),
                  ],
                ),
              ),
            ),
            _MiniPlayerProgressBar(fg: fg, accent: accent),
          ],
        ),
      ),
    );
  }

  Widget _buildFullPlayer(
    BuildContext context,
    PlaybackSnapshot playback,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted,
    double fullArtSize,
    double maxTravel,
  ) {
    final handler = ref.read(audioHandlerProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            // Top bar always supports vertical drag to collapse even when Queue/Lyrics are open
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (d) => _onDragUpdate(d, maxTravel),
              onVerticalDragEnd: _onDragEnd,
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 30,
                      color: fg,
                    ),
                    onPressed: _collapse,
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: track.albumId != null
                          ? () => _navigateToAlbum(track)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            Text(
                              track.kind.label.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w700,
                                color: fgMuted,
                              ),
                            ),
                            if (track.album != null)
                              Text(
                                track.album!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: fg,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      ref.watch(castStateProvider).isConnected
                          ? Icons.cast_connected_rounded
                          : Icons.cast_rounded,
                      color: ref.watch(castStateProvider).isConnected
                          ? accent
                          : fg,
                    ),
                    onPressed: () => showCastPickerSheet(context, ref),
                  ),
                  IconButton(
                    icon: Icon(Icons.more_vert_rounded, color: fg),
                    onPressed: () => showTrackOptionsSheet(
                      context,
                      ref,
                      track,
                      onOpenAlbum: () => _navigateToAlbum(track),
                      onOpenArtist: () => _navigateToArtist(track),
                    ),
                  ),
                ],
              ),
            ),

            // Main area: Artwork spacer or Queue / Lyrics
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: switch (_panel) {
                  _PlayerPanel.artwork => const SizedBox.expand(
                      key: ValueKey('art_spacer'),
                    ),
                  _PlayerPanel.queue => _buildQueuePanel(
                      context,
                      playback,
                      handler,
                      accent,
                      fg,
                      fgMuted,
                    ),
                  _PlayerPanel.lyrics => _buildLyricsPanel(
                      context,
                      track,
                      playback,
                      handler,
                      accent,
                      fg,
                      fgMuted,
                    ),
                  _PlayerPanel.bookmarks => _buildBookmarksPanel(
                      context,
                      track,
                      playback,
                      handler,
                      accent,
                      fg,
                      fgMuted,
                    ),
                },
              ),
            ),

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: track.artistId != null
                            ? () => _navigateToArtist(track)
                            : null,
                        child: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            color: fgMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (track.kind != MediaKind.podcast)
                  IconButton(
                    icon: Icon(
                      track.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: track.isFavorite ? accent : fgMuted,
                    ),
                    onPressed: () async {
                      final wasFav = track.isFavorite;
                      await handler.toggleCurrentTrackFavorite();
                      ref.read(favoritesProvider.notifier).toggleOptimistic(
                            track.copyWith(isFavorite: !wasFav),
                          );
                      if (!wasFav && context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: const Text('Added to Favorites'),
                              duration: const Duration(seconds: 3),
                              action: SnackBarAction(
                                label: 'View',
                                onPressed: () {
                                  _collapse();
                                  widget.onOpenFavorites();
                                },
                              ),
                            ),
                          );
                      }
                    },
                  ),
              ],
            ),

            const SizedBox(height: 10),

            _FullPlayerSeekBar(fg: fg, fgMuted: fgMuted),

            const SizedBox(height: 12),

            if (track.kind.isLongForm)
              _buildLongFormControls(context, playback, handler, accent, fg)
            else
              _buildMusicControls(playback, handler, accent, fg, fgMuted),

            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton.icon(
                  onPressed: () => setState(() {
                    _panel = _panel == _PlayerPanel.queue
                        ? _PlayerPanel.artwork
                        : _PlayerPanel.queue;
                  }),
                  icon: const Icon(Icons.queue_music_rounded, size: 19),
                  label: const Text('UP NEXT'),
                  style: TextButton.styleFrom(
                    foregroundColor:
                        _panel == _PlayerPanel.queue ? accent : fgMuted,
                  ),
                ),
                if (track.kind == MediaKind.music)
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _panel = _panel == _PlayerPanel.lyrics
                          ? _PlayerPanel.artwork
                          : _PlayerPanel.lyrics;
                      _lastScrolledLyricIdx = -1;
                    }),
                    icon: const Icon(Icons.lyrics_outlined, size: 19),
                    label: const Text('LYRICS'),
                    style: TextButton.styleFrom(
                      foregroundColor:
                          _panel == _PlayerPanel.lyrics ? accent : fgMuted,
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _panel = _panel == _PlayerPanel.bookmarks
                          ? _PlayerPanel.artwork
                          : _PlayerPanel.bookmarks;
                    }),
                    icon: const Icon(Icons.bookmark_border_rounded, size: 19),
                    label: const Text('MARKS'),
                    style: TextButton.styleFrom(
                      foregroundColor:
                          _panel == _PlayerPanel.bookmarks ? accent : fgMuted,
                    ),
                  ),
                TextButton.icon(
                  onPressed: () =>
                      _showSleepTimerSheet(context, handler, playback),
                  icon: Icon(
                    Icons.bedtime_outlined,
                    size: 19,
                    color: playback.hasSleepTimer ? accent : fgMuted,
                  ),
                  label: Text(playback.hasSleepTimer ? 'TIMER ON' : 'SLEEP'),
                  style: TextButton.styleFrom(
                    foregroundColor:
                        playback.hasSleepTimer ? accent : fgMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _buildMusicControls(
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg,
    Color fgMuted,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          icon: Icon(
            Icons.shuffle_rounded,
            color: playback.shuffleEnabled ? accent : fgMuted,
          ),
          onPressed: handler.toggleShuffle,
        ),
        IconButton(
          icon: Icon(Icons.skip_previous_rounded, size: 36, color: fg),
          onPressed: () {
            setState(() => _swipeDirection = -1);
            handler.skipToPrevious();
          },
        ),
        _PlayPauseButton(
          isPlaying: playback.isPlaying,
          isBuffering: playback.isBuffering,
          onTap: playback.isPlaying ? handler.pause : handler.play,
        ),
        IconButton(
          icon: Icon(Icons.skip_next_rounded, size: 36, color: fg),
          onPressed: () {
            setState(() => _swipeDirection = 1);
            handler.skipToNext();
          },
        ),
        IconButton(
          icon: Icon(
            playback.repeatMode == LoopMode.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            color: playback.repeatMode != LoopMode.off ? accent : fgMuted,
          ),
          onPressed: handler.cycleRepeatMode,
        ),
      ],
    );
  }

  Widget _buildLongFormControls(
    BuildContext context,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextButton(
          onPressed: () => _showSpeedSheet(context, handler, playback.speed),
          style: TextButton.styleFrom(
            foregroundColor: accent,
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          child: Text(
            '${playback.speed.toStringAsFixed(playback.speed % 1 == 0 ? 1 : 2)}x',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
        IconButton(
          icon: Icon(Icons.replay_10_rounded, size: 34, color: fg),
          tooltip: 'Back 15s',
          onPressed: handler.rewind,
        ),
        _PlayPauseButton(
          isPlaying: playback.isPlaying,
          isBuffering: playback.isBuffering,
          onTap: playback.isPlaying ? handler.pause : handler.play,
        ),
        IconButton(
          icon: Icon(Icons.forward_30_rounded, size: 34, color: fg),
          tooltip: 'Forward 30s',
          onPressed: handler.fastForward,
        ),
        IconButton(
          icon: Icon(Icons.skip_next_rounded, size: 28, color: fg),
          onPressed: handler.skipToNext,
        ),
      ],
    );
  }

  Widget _buildQueuePanel(
    BuildContext context,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg,
    Color fgMuted,
  ) {
    if (playback.queue.isEmpty) {
      return const Center(child: Text('Queue is empty'));
    }
    return Column(
      key: const ValueKey('queue_panel'),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Up Next (${playback.queue.length})',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: fg,
              ),
            ),
            if (ref.read(jellyfinClientProvider).isAuthenticated)
              TextButton.icon(
                onPressed: () => _saveQueueAsPlaylist(context, playback),
                icon: const Icon(Icons.playlist_add_rounded, size: 18),
                label: const Text('Save as playlist'),
              ),
          ],
        ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: playback.queue.length,
            onReorderItem: handler.reorderQueue,
            itemBuilder: (context, index) {
              final item = playback.queue[index];
              final isCurrent = index == playback.currentIndex;
              return Dismissible(
                key: ValueKey('q_${item.id}_$index'),
                direction: playback.queue.length > 1
                    ? DismissDirection.endToStart
                    : DismissDirection.none,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  color: Colors.redAccent.withValues(alpha: 0.35),
                  child: const Icon(Icons.delete_outline_rounded),
                ),
                onDismissed: (_) => handler.removeFromQueue(index),
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: ArtworkImage(
                    url: item.artworkUrl,
                    size: 42,
                    kind: item.kind,
                  ),
                  title: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent ? accent : fg,
                    ),
                  ),
                  subtitle: Text(
                    item.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fgMuted),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isCurrent)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: PlayingBarsIndicator(
                            isPlaying: playback.isPlaying,
                            color: accent,
                            size: 16,
                          ),
                        ),
                      ReorderableDragStartListener(
                        index: index,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.drag_handle_rounded,
                            size: 22,
                            color: fgMuted.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                  onTap: () => handler.jumpToQueueIndex(index),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLyricsPanel(
    BuildContext context,
    AudioTrack track,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg,
    Color fgMuted,
  ) {
    final lyricsAsync = ref.watch(lyricsProvider(track));
    return lyricsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('Lyrics unavailable')),
      data: (result) {
        if (result == null || result.lines.isEmpty) {
          return Center(
            child: Text(
              'No lyrics found for this track',
              style: TextStyle(color: fgMuted),
            ),
          );
        }

        if (_lastLyricsTrackId != track.id) {
          _lastLyricsTrackId = track.id;
          _lastScrolledLyricIdx = -1;
        }

        return Consumer(
          key: ValueKey('lyrics_${track.id}'),
          builder: (context, ref, _) {
            final pos = result.isSynced
                ? ref.watch(playbackProvider.select((s) => s.position))
                : Duration.zero;
            int activeIdx = -1;
            if (result.isSynced) {
              for (var i = 0; i < result.lines.length; i++) {
                final start = result.lines[i].start;
                if (start != null && pos >= start) {
                  activeIdx = i;
                }
              }
              if (activeIdx >= 0 && activeIdx != _lastScrolledLyricIdx) {
                _lastScrolledLyricIdx = activeIdx;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!_lyricsScrollCtrl.hasClients) return;
                  final target = (activeIdx * 54.0 - 110.0).clamp(
                    0.0,
                    _lyricsScrollCtrl.position.maxScrollExtent,
                  );
                  _lyricsScrollCtrl.animateTo(
                    target,
                    duration: const Duration(milliseconds: 360),
                    curve: Curves.easeOutCubic,
                  );
                });
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Source: ${result.source}${result.isSynced ? ' • Tap line to seek' : ''}',
                    style: TextStyle(fontSize: 11, color: fgMuted),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: _lyricsScrollCtrl,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    itemCount: result.lines.length,
                    itemBuilder: (context, i) {
                      final line = result.lines[i];
                      final isActive = i == activeIdx;
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: line.start != null
                            ? () => handler.seek(line.start!)
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 4,
                          ),
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 180),
                            style: TextStyle(
                              fontSize: isActive ? 21 : 17,
                              fontWeight:
                                  isActive ? FontWeight.w700 : FontWeight.w500,
                              color: isActive ? fg : fg.withValues(alpha: 0.42),
                              height: 1.35,
                            ),
                            child: Text(line.text),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildBookmarksPanel(
    BuildContext context,
    AudioTrack track,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg,
    Color fgMuted,
  ) {
    final storage = ref.read(appStorageProvider);
    final marks = storage.loadBookmarks(track.id);
    return Column(
      key: ValueKey('marks_${track.id}_${marks.length}'),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Bookmarks (${marks.length})',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: fg,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () async {
                final pos = ref.read(playbackProvider).position;
                await storage.addBookmark(
                  track.id,
                  pos,
                  'At ${formatDuration(pos)}',
                );
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.bookmark_add_outlined, size: 18),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: marks.isEmpty
              ? Center(
                  child: Text(
                    'No bookmarks yet. Tap Add to save your spot.',
                    style: TextStyle(color: fgMuted),
                  ),
                )
              : ListView.builder(
                  itemCount: marks.length,
                  itemBuilder: (context, i) {
                    final m = marks[i];
                    final pos = Duration(milliseconds: m['positionMs'] as int);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.bookmark_rounded, color: accent),
                      title: Text(
                        m['note'] as String? ?? 'Bookmark',
                        style: TextStyle(color: fg),
                      ),
                      subtitle: Text(
                        formatDuration(pos),
                        style: TextStyle(color: fgMuted),
                      ),
                      trailing: IconButton(
                        icon: Icon(Icons.delete_outline, color: fgMuted, size: 20),
                        onPressed: () async {
                          await storage.removeBookmark(track.id, i);
                          if (mounted) setState(() {});
                        },
                      ),
                      onTap: () => handler.seek(pos),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _saveQueueAsPlaylist(
    BuildContext context,
    PlaybackSnapshot playback,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _SavePlaylistDialog(),
    );
    if (name == null || name.isEmpty || !mounted) return;
    final ids = playback.queue
        .where((t) => t.kind != MediaKind.podcast)
        .map((t) => t.id)
        .toList();
    if (ids.isEmpty) return;
    try {
      await ref
          .read(jellyfinClientProvider)
          .createPlaylist(name: name, itemIds: ids);
      ref.invalidate(playlistsProvider);
      if (mounted) {
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(content: Text('Saved playlist "$name"')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(content: Text('Could not save playlist: $e')),
        );
      }
    }
  }

  void _showSpeedSheet(
    BuildContext context,
    AppAudioHandler handler,
    double currentSpeed,
  ) {
    const speeds = [0.75, 1.0, 1.15, 1.25, 1.5, 1.75, 2.0, 2.5];
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: speeds.map((s) {
              return ChoiceChip(
                label: Text('${s}x'),
                selected: (currentSpeed - s).abs() < 0.01,
                onSelected: (_) {
                  handler.setPlaybackSpeed(s);
                  Navigator.pop(ctx);
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _showSleepTimerSheet(
    BuildContext context,
    AppAudioHandler handler,
    PlaybackSnapshot playback,
  ) {
    const options = [15, 30, 45, 60];
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Sleep Timer',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.skip_next_rounded),
              title: const Text('End of current track / chapter'),
              trailing: playback.sleepAtEndOfTrack
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () {
                handler.setSleepAtEndOfTrack(true);
                Navigator.pop(ctx);
              },
            ),
            for (final mins in options)
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('$mins minutes'),
                onTap: () {
                  handler.setSleepTimer(Duration(minutes: mins));
                  Navigator.pop(ctx);
                },
              ),
            if (playback.hasSleepTimer)
              ListTile(
                leading: const Icon(Icons.cancel_outlined),
                title: const Text('Cancel timer'),
                onTap: () {
                  handler.setSleepTimer(null);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SavePlaylistDialog extends StatefulWidget {
  const _SavePlaylistDialog();

  @override
  State<_SavePlaylistDialog> createState() => _SavePlaylistDialogState();
}

class _SavePlaylistDialogState extends State<_SavePlaylistDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save Queue as Playlist'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Playlist name'),
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _MiniPlayerProgressBar extends ConsumerWidget {
  const _MiniPlayerProgressBar({required this.fg, required this.accent});

  final Color fg;
  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(playbackProvider.select((s) => s.position));
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final totalMs = dur.inMilliseconds;
    final progress =
        totalMs > 0 ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;
    return LinearProgressIndicator(
      value: progress,
      minHeight: 2.5,
      backgroundColor: fg.withValues(alpha: 0.1),
      valueColor: AlwaysStoppedAnimation(accent),
    );
  }
}

class _FullPlayerSeekBar extends ConsumerStatefulWidget {
  const _FullPlayerSeekBar({required this.fg, required this.fgMuted});

  final Color fg;
  final Color fgMuted;

  @override
  ConsumerState<_FullPlayerSeekBar> createState() => _FullPlayerSeekBarState();
}

class _FullPlayerSeekBarState extends ConsumerState<_FullPlayerSeekBar> {
  double? _scrubValue;

  @override
  Widget build(BuildContext context) {
    final pos = ref.watch(playbackProvider.select((s) => s.position));
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final handler = ref.read(audioHandlerProvider);
    final durationMs = dur.inMilliseconds.toDouble();
    final positionMs = (_scrubValue ?? pos.inMilliseconds.toDouble())
        .clamp(0.0, durationMs > 0 ? durationMs : 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: widget.fg,
            inactiveTrackColor: widget.fg.withValues(alpha: 0.2),
            thumbColor: widget.fg,
          ),
          child: Slider(
            value: positionMs,
            max: durationMs > 0 ? durationMs : 1.0,
            onChanged: (v) => setState(() => _scrubValue = v),
            onChangeEnd: (v) {
              handler.seek(Duration(milliseconds: v.round()));
              setState(() => _scrubValue = null);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDuration(Duration(milliseconds: positionMs.round())),
                style: TextStyle(fontSize: 12, color: widget.fgMuted),
              ),
              Text(
                formatDuration(dur),
                style: TextStyle(fontSize: 12, color: widget.fgMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UnownedArtOverlay extends StatelessWidget {
  const _UnownedArtOverlay({required this.track});

  final AudioTrack track;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: 0.78),
            ],
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => showRequestStubSnackbar(context, track.title),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Request'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => showOpenInAnotherAppSheet(
                  context,
                  '${track.title} ${track.artist}',
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Open in app'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({
    required this.isPlaying,
    required this.isBuffering,
    required this.onTap,
  });

  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.onSurface,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: isBuffering
                ? SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: scheme.surface,
                    ),
                  )
                : Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: scheme.surface,
                    size: 38,
                  ),
          ),
        ),
      ),
    );
  }
}
