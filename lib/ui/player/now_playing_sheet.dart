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
  bool _showQueue = false;
  double? _scrubValue;

  void _expand() {
    widget.controller.animateTo(
      1.0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _collapse() {
    setState(() => _showQueue = false);
    widget.controller.animateTo(
      0.0,
      duration: const Duration(milliseconds: 280),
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
    final bgTop = artScheme?.primaryContainer.withValues(alpha: 0.72) ??
        themeScheme.primaryContainer.withValues(alpha: 0.45);
    final bgMid = artScheme?.surfaceContainerLow ?? const Color(0xFF14141A);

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
            lerpDouble(widget.bottomNavHeight + bottomInset + 6, 0, t)!;
        final horizontalMargin = lerpDouble(10, 0, t)!;
        final cornerRadius = lerpDouble(14, 0, t)!;

        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(
              left: horizontalMargin,
              right: horizontalMargin,
              bottom: bottomOffset,
            ),
            child: SizedBox(
              height: currentHeight,
              width: double.infinity,
              child: GestureDetector(
                onVerticalDragUpdate: (d) => _onDragUpdate(d, maxTravel),
                onVerticalDragEnd: _onDragEnd,
                child: Material(
                  color: Colors.transparent,
                  elevation: lerpDouble(8, 0, t)!,
                  borderRadius: BorderRadius.circular(cornerRadius),
                  clipBehavior: Clip.antiAlias,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      border: t < 0.1
                          ? Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                            )
                          : null,
                      borderRadius: BorderRadius.circular(cornerRadius),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(
                            themeScheme.surfaceContainerHigh,
                            bgTop,
                            t,
                          )!,
                          Color.lerp(
                            themeScheme.surfaceContainer,
                            bgMid,
                            t,
                          )!,
                          const Color(0xFF09090C),
                        ],
                      ),
                    ),
                    child: Stack(
                      children: [
                        // Full screen player fades in as t approaches 1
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
                        // Mini player fades out quickly as sheet lifts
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

    return InkWell(
      onTap: _expand,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  ArtworkImage(
                    url: track.artworkUrl,
                    size: 46,
                    radius: 8,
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
                      onPressed: playback.isPlaying
                          ? handler.pause
                          : handler.play,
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
            // Top bar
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

            // Main area: either Artwork or Queue
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                child: _showQueue
                    ? _buildQueueList(playback, handler)
                    : Center(
                        key: ValueKey(track.id),
                        child: AnimatedScale(
                          scale: playback.isPlaying ? 1.0 : 0.92,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutBack,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 32,
                                  offset: const Offset(0, 16),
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
                                  radius: 18,
                                  kind: track.kind,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
              ),
            ),

            // Title & artist row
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

            const SizedBox(height: 12),

            // Scrubber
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

            const SizedBox(height: 16),

            // Adaptive Playback Controls
            if (track.kind.isLongForm)
              _buildLongFormControls(context, playback, handler, accent)
            else
              _buildMusicControls(playback, handler, accent),

            const SizedBox(height: 18),

            // Bottom YTM-style action bar (Up Next / Sleep Timer)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton.icon(
                  onPressed: () => setState(() => _showQueue = !_showQueue),
                  icon: Icon(
                    _showQueue
                        ? Icons.album_rounded
                        : Icons.queue_music_rounded,
                    size: 20,
                  ),
                  label: Text(_showQueue ? 'ARTWORK' : 'UP NEXT'),
                  style: TextButton.styleFrom(
                    foregroundColor: _showQueue ? accent : Colors.white70,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showSleepTimerSheet(context, handler, playback),
                  icon: Icon(
                    Icons.bedtime_outlined,
                    size: 20,
                    color: playback.sleepTimerEndsAt != null
                        ? accent
                        : Colors.white70,
                  ),
                  label: Text(
                    playback.sleepTimerEndsAt != null ? 'TIMER ON' : 'SLEEP',
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: playback.sleepTimerEndsAt != null
                        ? accent
                        : Colors.white70,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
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
            color: playback.repeatMode != LoopMode.off
                ? accent
                : Colors.white70,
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

  Widget _buildQueueList(PlaybackSnapshot playback, AppAudioHandler handler) {
    if (playback.queue.isEmpty) {
      return const Center(child: Text('Queue is empty'));
    }
    return ListView.builder(
      key: const ValueKey('queue_list'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: playback.queue.length,
      itemBuilder: (context, index) {
        final item = playback.queue[index];
        final isCurrent = index == playback.currentIndex;
        return ListTile(
          dense: true,
          selected: isCurrent,
          leading: ArtworkImage(
            url: item.artworkUrl,
            size: 44,
            kind: item.kind,
          ),
          title: Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          subtitle: Text(
            item.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: isCurrent
              ? const Icon(Icons.equalizer_rounded, size: 20)
              : Text(
                  formatDuration(item.duration),
                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                ),
          onTap: () => handler.jumpToQueueIndex(index),
        );
      },
    );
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
            for (final mins in options)
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('$mins minutes'),
                onTap: () {
                  handler.setSleepTimer(Duration(minutes: mins));
                  Navigator.pop(ctx);
                },
              ),
            if (playback.sleepTimerEndsAt != null)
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
