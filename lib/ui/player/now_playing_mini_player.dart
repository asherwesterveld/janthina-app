part of 'now_playing_sheet.dart';

extension _NowPlayingMiniPlayer on _NowPlayingSheetState {
  Widget _buildCompactPlayerBar({
    required BuildContext context,
    required PlaybackSnapshot playback,
    required AudioTrack track,
    required Color accent,
    required Color fg,
    required Color fgMuted,
    required bool usePager,
    required bool showLeadingArtWhenNotPager,
    required double artSize,
    required VoidCallback onTap,
    required String pagerKeyPrefix,
  }) {
    final handler = ref.read(audioHandlerProvider);
    final liquidGlass = watchLiquidGlassUi(ref);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget buildCompactAction({
      required IconData icon,
      required double iconSize,
      required Color color,
      required String tooltip,
      required VoidCallback onPressed,
      bool highlighted = false,
      bool primary = false,
    }) {
      if (!liquidGlass) {
        return IconButton(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: EdgeInsets.zero,
          icon: Icon(icon, size: iconSize, color: color),
          tooltip: tooltip,
          onPressed: onPressed,
        );
      }
      final fgColor = primary
          ? (isDark ? Colors.white : accent)
          : (highlighted ? accent : color);
      return Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: LiquidGlassInteractive(
            scaleOnPress: 0.90,
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              onPressed();
            },
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: (primary || highlighted)
                    ? LiquidGlassSurface(
                        variant: LiquidGlassVariant.clear,
                        radius: 19,
                        enableBlur: false,
                        enableShadow: false,
                        tintColor: accent,
                        tintOpacity: primary ? 0.28 : 0.22,
                        borderColor: accent.withValues(
                          alpha: primary ? 0.48 : 0.42,
                        ),
                        borderWidth: 0.9,
                        child: SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(icon, size: iconSize, color: fgColor),
                        ),
                      )
                    : Icon(icon, size: iconSize, color: fgColor),
              ),
            ),
          ),
        ),
      );
    }

    Widget buildMeta(AudioTrack t) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Text(
            t.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              height: 1.15,
              color: fg,
            ),
          ),
        ),
        const SizedBox(height: 1),
        Flexible(
          child: Text(
            t.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, height: 1.15, color: fgMuted),
          ),
        ),
      ],
    );

    return _SpokenWordSwipeWrapper(
      enabled: track.kind.isLongForm,
      accent: accent,
      fg: fg,
      compact: true,
      onBack10: () => _backTenSeconds(handler),
      onForward30: () => _forwardThirtySeconds(handler),
      child: Semantics(
        button: true,
        label: l10nOf(context)
            .playerNowPlayingSemantics(track.title, track.artist),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Row(
              children: [
                Expanded(
                  child: usePager
                      ? _SyncedQueuePager(
                          key: ValueKey(
                            '${pagerKeyPrefix}_${Object.hashAll(playback.queue.map((t) => t.id))}_${playback.queue.length}',
                          ),
                          currentIndex: playback.currentIndex,
                          currentTrackId: playback.currentTrack?.id,
                          itemCount: playback.queue.length,
                          onUserPageSettled: handler.jumpToQueueIndex,
                          itemBuilder: (context, idx) {
                            final qTrack = playback.queue[idx];
                            return KeyedSubtree(
                              key: ValueKey('mini_${qTrack.id}_$idx'),
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: liquidGlass ? 10 : 12,
                                ),
                                child: Row(
                                  children: [
                                    GrayscaleIf(
                                      enabled: qTrack.isUnowned,
                                      child: ArtworkImage(
                                        url: qTrack.artworkUrl,
                                        size: artSize,
                                        radius: liquidGlass ? 12 : 4,
                                        kind: qTrack.kind,
                                        fadeInDuration: Duration.zero,
                                        cacheWidth: 128,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(child: buildMeta(qTrack)),
                                  ],
                                ),
                              ),
                            );
                          },
                        )
                      : Padding(
                          padding: EdgeInsets.only(
                            left: liquidGlass ? 10 : 12,
                          ),
                          child: Row(
                            children: [
                              if (showLeadingArtWhenNotPager)
                                GrayscaleIf(
                                  enabled: track.isUnowned,
                                  child: ArtworkImage(
                                    url: track.artworkUrl,
                                    size: artSize,
                                    radius: liquidGlass ? 12 : 4,
                                    kind: track.kind,
                                    fadeInDuration: Duration.zero,
                                    cacheWidth: 128,
                                  ),
                                )
                              else
                                SizedBox(width: artSize),
                              const SizedBox(width: 10),
                              Expanded(child: buildMeta(track)),
                            ],
                          ),
                        ),
                ),
                if (track.kind.isLongForm)
                  buildCompactAction(
                    icon: Icons.replay_10_rounded,
                    iconSize: 26,
                    color: fg,
                    tooltip: l10nOf(context).playerBack10Seconds,
                    onPressed: () => _backTenSeconds(handler),
                  )
                else
                  buildCompactAction(
                    icon: track.isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    iconSize: 22,
                    color: track.isFavorite ? accent : fg,
                    highlighted: track.isFavorite,
                    tooltip: l10nOf(context).playerFavorite,
                    onPressed: () async {
                      final wasFav = track.isFavorite;
                      final favNotifier = ref.read(favoritesProvider.notifier);
                      await handler.toggleCurrentTrackFavorite();
                      if (!mounted) return;
                      if (handler.snapshot.currentTrack?.isFavorite !=
                          !wasFav) {
                        return;
                      }
                      favNotifier.toggleOptimistic(
                        track.copyWith(isFavorite: !wasFav),
                      );
                    },
                  ),
                if (playback.isBuffering)
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  buildCompactAction(
                    icon: playback.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    iconSize: 28,
                    color: fg,
                    primary: true,
                    tooltip: playback.isPlaying
                        ? l10nOf(context).commonPause
                        : l10nOf(context).commonPlay,
                    onPressed: playback.isPlaying
                        ? handler.pause
                        : handler.play,
                  ),
                buildCompactAction(
                  icon: track.kind.isLongForm
                      ? Icons.forward_30_rounded
                      : Icons.skip_next_rounded,
                  iconSize: 26,
                  color: fg,
                  tooltip: track.kind.isLongForm
                      ? l10nOf(context).playerForward30Seconds
                      : l10nOf(context).playerNextTrack,
                  onPressed: track.kind.isLongForm
                      ? () => _forwardThirtySeconds(handler)
                      : handler.skipToNext,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniPlayer(
    BuildContext context,
    PlaybackSnapshot playback,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted,
    bool usePager, {
    double artSize = 50,
    double bottomInset = 0,
    Color? progressAccent,
  }) {
    final liquidGlass = watchLiquidGlassUi(ref);
    final bar = _buildCompactPlayerBar(
      context: context,
      playback: playback,
      track: track,
      accent: accent,
      fg: fg,
      fgMuted: fgMuted,
      usePager: usePager,
      showLeadingArtWhenNotPager: false,
      artSize: artSize,
      onTap: _expand,
      pagerKeyPrefix: 'mini_pv',
    );
    if (liquidGlass) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: MiniPlayerLiquidProgressFill(
              accent: progressAccent ?? accent,
            ),
          ),
          Column(
            children: [
              Expanded(child: bar),
              if (bottomInset > 0) SizedBox(height: bottomInset),
            ],
          ),
        ],
      );
    }
    return Column(
      children: [
        Expanded(child: bar),
        MiniPlayerProgressBar(fg: fg, accent: accent),
        if (bottomInset > 0) SizedBox(height: bottomInset),
      ],
    );
  }
}

/// Interactive list-style swipe wrapper for spoken-word artwork & mini-player:
/// - Swipe LEFT (`dx < 0`): shifts content left, reveals `+30s` on right, seeks forward 30s.
/// - Swipe RIGHT (`dx > 0`): shifts content right, reveals `-10s` on left, seeks back 10s.
class _SpokenWordSwipeWrapper extends StatefulWidget {
  const _SpokenWordSwipeWrapper({
    required this.enabled,
    required this.accent,
    required this.fg,
    required this.onBack10,
    required this.onForward30,
    required this.child,
    this.compact = false,
  });

  final bool enabled;
  final Color accent;
  final Color fg;
  final VoidCallback onBack10;
  final VoidCallback onForward30;
  final Widget child;
  final bool compact;

  @override
  State<_SpokenWordSwipeWrapper> createState() =>
      _SpokenWordSwipeWrapperState();
}

class _SpokenWordSwipeWrapperState extends State<_SpokenWordSwipeWrapper>
    with SingleTickerProviderStateMixin {
  static const double _maxOffset = 88.0;
  static const double _threshold = 52.0;

  double _offset = 0.0;
  bool _passedThreshold = false;
  late final AnimationController _bounceCtrl;
  double _bounceStart = 0.0;

  @override
  void initState() {
    super.initState();
    _bounceCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addListener(() {
          final v = Curves.easeOutCubic.transform(_bounceCtrl.value);
          setState(() => _offset = lerpDouble(_bounceStart, 0.0, v)!);
        });
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _bounceCtrl.stop();
    final delta = details.primaryDelta ?? 0.0;
    final resistance = _offset.abs() >= _threshold ? 0.45 : 1.0;
    final next = (_offset + delta * resistance).clamp(-_maxOffset, _maxOffset);
    final crossed = next.abs() >= _threshold;
    if (crossed && !_passedThreshold) {
      unawaited(HapticFeedback.lightImpact());
    }
    setState(() {
      _offset = next;
      _passedThreshold = crossed;
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final v = details.primaryVelocity ?? 0.0;
    final shouldForward30 = _offset <= -_threshold || v < -300;
    final shouldBack10 = _offset >= _threshold || v > 300;

    if (shouldForward30) {
      if (!_passedThreshold) unawaited(HapticFeedback.lightImpact());
      widget.onForward30();
    } else if (shouldBack10) {
      if (!_passedThreshold) unawaited(HapticFeedback.lightImpact());
      widget.onBack10();
    }

    _bounceStart = _offset;
    _passedThreshold = false;
    unawaited(_bounceCtrl.forward(from: 0.0));
  }

  void _onDragCancel() {
    _bounceStart = _offset;
    _passedThreshold = false;
    unawaited(_bounceCtrl.forward(from: 0.0));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    final progress = (_offset.abs() / _threshold).clamp(0.0, 1.0);
    final active = _offset.abs() >= _threshold;
    final iconColor = active
        ? widget.accent
        : widget.fg.withValues(alpha: 0.72);
    final iconSize = widget.compact ? 22.0 : 30.0;
    final labelSize = widget.compact ? 11.0 : 13.0;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      onHorizontalDragCancel: _onDragCancel,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (_offset > 2)
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Opacity(
                    opacity: progress,
                    child: Transform.scale(
                      scale: 0.75 + 0.25 * progress,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.replay_10_rounded,
                            size: iconSize,
                            color: iconColor,
                          ),
                          Text(
                            '-10s',
                            style: TextStyle(
                              fontSize: labelSize,
                              fontWeight: FontWeight.w700,
                              color: iconColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_offset < -2)
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Opacity(
                    opacity: progress,
                    child: Transform.scale(
                      scale: 0.75 + 0.25 * progress,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.forward_30_rounded,
                            size: iconSize,
                            color: iconColor,
                          ),
                          Text(
                            '+30s',
                            style: TextStyle(
                              fontSize: labelSize,
                              fontWeight: FontWeight.w700,
                              color: iconColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Transform.translate(offset: Offset(_offset, 0), child: widget.child),
        ],
      ),
    );
  }
}
