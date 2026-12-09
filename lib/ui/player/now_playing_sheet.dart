import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../core/audio/app_audio_handler.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/external_links.dart';
import '../widgets/playing_indicator.dart';

enum _PlayerPanel { artwork, queue, lyrics }

class NowPlayingSheet extends ConsumerStatefulWidget {
  const NowPlayingSheet({
    super.key,
    required this.controller,
    required this.minHeight,
    required this.bottomNavHeight,
  });

  final AnimationController controller;
  final double minHeight;
  final double bottomNavHeight;

  @override
  ConsumerState<NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends ConsumerState<NowPlayingSheet> {
  _PlayerPanel _panel = _PlayerPanel.artwork;
  double? _scrubValue;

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

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(playbackProvider);
    final track = playback.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final artScheme = ref.watch(albumArtSchemeProvider(track.artworkUrl)).value;
    final themeScheme = Theme.of(context).colorScheme;
    final accent = artScheme?.primary ?? themeScheme.primary;

    // 100% opaque colors blended onto solid surface so nothing behind ever bleeds through
    final solidBase = themeScheme.surface;
    final miniSolid = themeScheme.surfaceContainerLow;
    final fullTop = Color.alphaBlend(
      (artScheme?.primaryContainer ?? themeScheme.primaryContainer)
          .withValues(alpha: 0.65),
      solidBase,
    );
    final fullMid = Color.alphaBlend(
      (artScheme?.surfaceContainerLow ?? themeScheme.surfaceContainerLow)
          .withValues(alpha: 0.85),
      solidBase,
    );

    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxTravel =
        screenHeight - widget.minHeight - widget.bottomNavHeight - bottomInset;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final t = widget.controller.value;
        final currentHeight = lerpDouble(widget.minHeight, screenHeight, t)!;
        final bottomOffset =
            lerpDouble(widget.bottomNavHeight + bottomInset, 0, t)!;

        // Squared off & flat solid color when mini; opaque gradient when full
        final topColor = Color.lerp(miniSolid, fullTop, t)!;
        final midColor = Color.lerp(miniSolid, fullMid, t)!;
        final botColor = Color.lerp(miniSolid, solidBase, t)!;

        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomOffset),
            child: SizedBox(
              height: currentHeight,
              width: double.infinity,
              child: GestureDetector(
                onVerticalDragUpdate: (d) => _onDragUpdate(d, maxTravel),
                onVerticalDragEnd: _onDragEnd,
                child: Material(
                  color: solidBase,
                  child: Container(
                    decoration: BoxDecoration(
                      border: t < 0.05
                          ? Border(
                              top: BorderSide(
                                color: Colors.white.withValues(alpha: 0.08),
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
                        if (t > 0.08)
                          Opacity(
                            opacity: ((t - 0.08) / 0.92).clamp(0.0, 1.0),
                            child: _buildFullPlayer(
                              context,
                              playback,
                              track,
                              accent,
                            ),
                          ),
                        if (t < 0.45)
                          Opacity(
                            opacity: (1.0 - (t / 0.35)).clamp(0.0, 1.0),
                            child: _buildMiniPlayer(
                              context,
                              playback,
                              track,
                              accent,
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
  ) {
    final handler = ref.read(audioHandlerProvider);
    final totalMs = playback.duration.inMilliseconds;
    final progress = totalMs > 0
        ? (playback.position.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -300) {
          handler.skipToNext();
        } else if (v > 300) {
          handler.skipToPrevious();
        }
      },
      child: InkWell(
        onTap: _expand,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    ArtworkImage(
                      url: track.artworkUrl,
                      size: 46,
                      radius: 4,
                      kind: track.kind,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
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
                          size: 30,
                        ),
                        onPressed:
                            playback.isPlaying ? handler.pause : handler.play,
                      ),
                    IconButton(
                      icon: Icon(
                        track.kind.isLongForm
                            ? Icons.forward_30_rounded
                            : Icons.skip_next_rounded,
                        size: 26,
                      ),
                      onPressed: track.kind.isLongForm
                          ? handler.fastForward
                          : handler.skipToNext,
                    ),
                  ],
                ),
              ),
            ),
            LinearProgressIndicator(
              value: progress,
              minHeight: 2.5,
              backgroundColor: Colors.white.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation(accent),
            ),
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
  ) {
    final handler = ref.read(audioHandlerProvider);
    final durationMs = playback.duration.inMilliseconds.toDouble();
    final positionMs =
        (_scrubValue ?? playback.position.inMilliseconds.toDouble())
            .clamp(0.0, durationMs > 0 ? durationMs : 1.0);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
                  onPressed: _collapse,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        track.kind.label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                      if (track.album != null)
                        Text(
                          track.album!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded),
                  onPressed: () => showTrackOptionsSheet(context, ref, track),
                ),
              ],
            ),

            // Main area: Artwork, Up Next Queue, or Synced Lyrics
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                child: switch (_panel) {
                  _PlayerPanel.artwork => Center(
                      key: ValueKey('art_${track.id}'),
                      child: AnimatedScale(
                        scale: playback.isPlaying ? 1.0 : 0.92,
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutBack,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 28,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final artSize = (constraints.maxWidth * 0.88)
                                  .clamp(200.0, 340.0);
                              return ArtworkImage(
                                url: track.artworkUrl,
                                size: artSize,
                                radius: 14,
                                kind: track.kind,
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  _PlayerPanel.queue =>
                    _buildQueuePanel(context, playback, handler, accent),
                  _PlayerPanel.lyrics =>
                    _buildLyricsPanel(context, track, playback, handler, accent),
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
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.white.withValues(alpha: 0.72),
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
                      color: track.isFavorite ? accent : Colors.white70,
                    ),
                    onPressed: () {
                      ref
                          .read(jellyfinClientProvider)
                          .toggleFavorite(track.id, !track.isFavorite);
                    },
                  ),
              ],
            ),

            const SizedBox(height: 10),

            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3.5,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: Colors.white,
                inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
                thumbColor: Colors.white,
              ),
              child: Slider(
                value: positionMs,
                min: 0,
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
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                  Text(
                    formatDuration(playback.duration),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            if (track.kind.isLongForm)
              _buildLongFormControls(context, playback, handler, accent)
            else
              _buildMusicControls(playback, handler, accent),

            const SizedBox(height: 14),

            // Bottom YTM-style tabs: UP NEXT / LYRICS / SLEEP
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
                        _panel == _PlayerPanel.queue ? accent : Colors.white70,
                  ),
                ),
                if (track.kind == MediaKind.music)
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _panel = _panel == _PlayerPanel.lyrics
                          ? _PlayerPanel.artwork
                          : _PlayerPanel.lyrics;
                    }),
                    icon: const Icon(Icons.lyrics_outlined, size: 19),
                    label: const Text('LYRICS'),
                    style: TextButton.styleFrom(
                      foregroundColor: _panel == _PlayerPanel.lyrics
                          ? accent
                          : Colors.white70,
                    ),
                  ),
                TextButton.icon(
                  onPressed: () =>
                      _showSleepTimerSheet(context, handler, playback),
                  icon: Icon(
                    Icons.bedtime_outlined,
                    size: 19,
                    color: playback.hasSleepTimer ? accent : Colors.white70,
                  ),
                  label: Text(playback.hasSleepTimer ? 'TIMER ON' : 'SLEEP'),
                  style: TextButton.styleFrom(
                    foregroundColor:
                        playback.hasSleepTimer ? accent : Colors.white70,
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
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          icon: Icon(
            Icons.shuffle_rounded,
            color: playback.shuffleEnabled ? accent : Colors.white70,
          ),
          onPressed: handler.toggleShuffle,
        ),
        IconButton(
          icon: const Icon(Icons.skip_previous_rounded, size: 36),
          onPressed: handler.skipToPrevious,
        ),
        _PlayPauseButton(
          isPlaying: playback.isPlaying,
          isBuffering: playback.isBuffering,
          onTap: playback.isPlaying ? handler.pause : handler.play,
        ),
        IconButton(
          icon: const Icon(Icons.skip_next_rounded, size: 36),
          onPressed: handler.skipToNext,
        ),
        IconButton(
          icon: Icon(
            playback.repeatMode == LoopMode.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            color:
                playback.repeatMode != LoopMode.off ? accent : Colors.white70,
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
          icon: const Icon(Icons.replay_10_rounded, size: 34),
          tooltip: 'Back 15s',
          onPressed: handler.rewind,
        ),
        _PlayPauseButton(
          isPlaying: playback.isPlaying,
          isBuffering: playback.isBuffering,
          onTap: playback.isPlaying ? handler.pause : handler.play,
        ),
        IconButton(
          icon: const Icon(Icons.forward_30_rounded, size: 34),
          tooltip: 'Forward 30s',
          onPressed: handler.fastForward,
        ),
        IconButton(
          icon: const Icon(Icons.skip_next_rounded, size: 28),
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
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            if (ref.read(jellyfinClientProvider).isAuthenticated)
              TextButton.icon(
                onPressed: () => _saveQueueAsPlaylist(context, playback),
                icon: const Icon(Icons.playlist_add_rounded, size: 18),
                label: const Text('Save Playlist'),
              ),
          ],
        ),
        Expanded(
          child: ReorderableListView.builder(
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
                      color: isCurrent ? accent : null,
                    ),
                  ),
                  subtitle: Text(
                    item.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
                      const Icon(
                        Icons.drag_handle_rounded,
                        size: 20,
                        color: Colors.white38,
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
  ) {
    final lyricsAsync = ref.watch(lyricsProvider(track));
    return lyricsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('Lyrics unavailable')),
      data: (result) {
        if (result == null || result.lines.isEmpty) {
          return const Center(
            child: Text(
              'No lyrics found for this track',
              style: TextStyle(color: Colors.white60),
            ),
          );
        }

        int activeIdx = -1;
        if (result.isSynced) {
          for (var i = 0; i < result.lines.length; i++) {
            final start = result.lines[i].start;
            if (start != null && playback.position >= start) {
              activeIdx = i;
            }
          }
        }

        return Column(
          key: ValueKey('lyrics_${track.id}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Source: ${result.source}${result.isSynced ? ' • Tap line to seek' : ''}',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 12),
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
                        vertical: 8,
                        horizontal: 4,
                      ),
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        style: TextStyle(
                          fontSize: isActive ? 21 : 17,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w500,
                          color: isActive
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.45),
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
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: isBuffering
                ? const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.black,
                    ),
                  )
                : Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.black,
                    size: 38,
                  ),
          ),
        ),
      ),
    );
  }
}
