part of 'now_playing_sheet.dart';

extension _NowPlayingArtwork on _NowPlayingSheetState {
  double _portraitMidArtHeight(
    double screenWidth,
    double screenHeight,
    AdaptiveLayout layout,
  ) {
    if (layout.isTablet) {
      final maxH = screenHeight * 0.64;
      return (screenHeight * 0.60).clamp(math.min(460.0, maxH), maxH);
    }
    return screenWidth;
  }

  Widget _wrapFullBleedFeather(
    Widget child, {
    required double strength,
    required double height,
  }) {
    if (strength <= 0.01) return child;
    final topStop = (0.09 * strength).clamp(0.01, 0.14);
    final bottomStart = (1.0 - 0.28 * strength).clamp(0.65, 0.99);
    final veilHeight = (height * 0.28).clamp(24.0, 180.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, topStop, bottomStart, 1.0],
            colors: const [
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
          ).createShader(bounds),
          child: child,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: veilHeight,
          child: IgnorePointer(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.45, 0.85, 1.0],
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
              ).createShader(bounds),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 14 * strength,
                  sigmaY: 14 * strength,
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  heightFactor: 0.28,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQueueArtworkPager({
    required String qKey,
    required PlaybackSnapshot playback,
    required AppAudioHandler handler,
    required double d,
    required double drawerArtLeft,
    required double drawerArtTop,
    required double drawerArtW,
    required double drawerArtH,
    required double drawerArtRadius,
    required double midProgress,
  }) {
    final liquidGlass = watchLiquidGlassUi(ref);
    final featherStrength = liquidGlass ? (1.0 - midProgress).clamp(0.0, 1.0) : 0.0;
    return Positioned(
      left: d <= 0.52 ? 0 : drawerArtLeft,
      right: d <= 0.52 ? 0 : null,
      width: d <= 0.52 ? null : drawerArtW,
      top: drawerArtTop,
      height: drawerArtH,
      child: _SyncedQueuePager(
        key: ValueKey('pv_$qKey'),
        currentIndex: playback.currentIndex,
        currentTrackId: playback.currentTrack?.id,
        itemCount: playback.queue.length,
        physics: d > 0.52 ? const NeverScrollableScrollPhysics() : null,
        onUserPageSettled: handler.jumpToQueueIndex,
        itemBuilder: (context, idx) {
          final qTrack = playback.queue[idx];
          final isUnowned = qTrack.isUnowned;
          final art = ClipRRect(
            borderRadius: BorderRadius.circular(drawerArtRadius),
            child: FittedBox(
              fit: BoxFit.cover,
              child: GrayscaleIf(
                enabled: isUnowned,
                child: ArtworkImage(
                  key: ValueKey('pv_art_${qTrack.id}'),
                  url: highResArtworkUrl(qTrack.artworkUrl),
                  size: math.max(drawerArtW, drawerArtH),
                  radius: 0,
                  kind: qTrack.kind,
                  fadeInDuration: Duration.zero,
                  cacheWidth: 1024,
                ),
              ),
            ),
          );
          return KeyedSubtree(
            key: ValueKey('full_${qTrack.id}_$idx'),
            child: Center(
              child: SizedBox(
                width: drawerArtW,
                height: drawerArtH,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(drawerArtRadius),
                    boxShadow: (!liquidGlass && midProgress < 0.95)
                        ? [
                            BoxShadow(
                              color: AppTheme.scrimBlack.withValues(
                                alpha: 0.35 * (1.0 - midProgress),
                              ),
                              blurRadius: 28 * (1.0 - midProgress),
                              offset: Offset(0, 14 * (1.0 - midProgress)),
                            ),
                          ]
                        : null,
                  ),
                  child: _wrapFullBleedFeather(
                    art,
                    strength: featherStrength,
                    height: drawerArtH,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMorphArtwork({
    required BuildContext context,
    required PlaybackSnapshot playback,
    required AppAudioHandler handler,
    required AudioTrack track,
    required Color accent,
    required Color fg,
    required bool isLandscape,
    required double t,
    required double d,
    required double screenWidth,
    required double screenHeight,
    required double miniArtSize,
    required double miniArtLeft,
    required double miniArtTop,
    required double artLeft,
    required double artTop,
    required double artW,
    required double artH,
    required double artRadius,
    required double midProgress,
  }) {
    final liquidGlass = watchLiquidGlassUi(ref);
    final morphFeather =
        (liquidGlass && !isLandscape) ? (t * (1.0 - midProgress)).clamp(0.0, 1.0) : 0.0;
    return Positioned(
      left: isLandscape
          ? lerpDouble(
              miniArtLeft,
              (screenWidth * 0.48 -
                      math.min(screenWidth * 0.48, screenHeight)) /
                  2,
              t,
            )!
          : artLeft,
      top: isLandscape ? lerpDouble(miniArtTop, 0.0, t)! : artTop,
      width: isLandscape
          ? lerpDouble(
              miniArtSize,
              math.min(screenWidth * 0.48, screenHeight),
              t,
            )!
          : artW,
      height: isLandscape
          ? lerpDouble(
              miniArtSize,
              math.min(screenWidth * 0.48, screenHeight),
              t,
            )!
          : artH,
      child: IgnorePointer(
        ignoring: t > 0.5 && d > 0.52,
        child: isLandscape
            ? ClipRRect(
                borderRadius: BorderRadius.circular(lerpDouble(4.0, 0.0, t)!),
                child: GrayscaleIf(
                  enabled: track.isUnowned,
                  child: ArtworkImage(
                    key: ValueKey('land_morph_${track.id}'),
                    url: highResArtworkUrl(track.artworkUrl),
                    size: lerpDouble(
                      miniArtSize,
                      math.min(screenWidth * 0.48, screenHeight),
                      t,
                    )!,
                    radius: 0,
                    kind: track.kind,
                    fadeInDuration: Duration.zero,
                    cacheWidth: 1024,
                  ),
                ),
              )
            : _SpokenWordSwipeWrapper(
                enabled: t > 0.9 && track.kind.isLongForm,
                accent: accent,
                fg: fg,
                onBack10: () => _backTenSeconds(handler),
                onForward30: () => _forwardThirtySeconds(handler),
                child: Semantics(
                  button: t < 0.5,
                  label: t < 0.5 ? l10nOf(context).playerExpand : null,
                  child: GestureDetector(
                    onTap: t < 0.5 ? _expand : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(artRadius),
                            boxShadow: (!liquidGlass && t > 0.25 && midProgress < 0.95)
                                ? [
                                    BoxShadow(
                                      color: AppTheme.scrimBlack.withValues(
                                        alpha: 0.35 * t * (1.0 - midProgress),
                                      ),
                                      blurRadius: 28 * t * (1.0 - midProgress),
                                      offset: Offset(
                                        0,
                                        14 * t * (1.0 - midProgress),
                                      ),
                                    ),
                                  ]
                                : null,
                          ),
                          child: _wrapFullBleedFeather(
                            ClipRRect(
                              borderRadius: BorderRadius.circular(artRadius),
                              child: FittedBox(
                                fit: BoxFit.cover,
                                child: GrayscaleIf(
                                  enabled: track.isUnowned,
                                  child: ArtworkImage(
                                    key: ValueKey('morph_${track.id}'),
                                    url: highResArtworkUrl(track.artworkUrl),
                                    size: math.max(artW, artH),
                                    radius: 0,
                                    kind: track.kind,
                                    fadeInDuration: Duration.zero,
                                    cacheWidth: 1024,
                                  ),
                                ),
                              ),
                            ),
                            strength: morphFeather,
                            height: artH,
                          ),
                        ),
                        if (t > 0.85 &&
                            track.kind.isLongForm &&
                            playback.completedLongFormTrack?.id == track.id)
                          _buildSuggestedNextOverlay(context, track, artRadius),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSuggestedNextOverlay(
    BuildContext context,
    AudioTrack completed,
    double radius,
  ) {
    final next = _resolveSuggestedNextLongForm(completed);
    final handler = ref.read(audioHandlerProvider);
    final liquidGlass = watchLiquidGlassUi(ref);
    final scheme = Theme.of(context).colorScheme;
    final fgColor = liquidGlass ? scheme.onSurface : AppTheme.mediaOverlayFg;
    final mutedColor = liquidGlass
        ? scheme.onSurfaceVariant
        : AppTheme.mediaOverlayFgMuted;

    final overlayBody = Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              next != null
                  ? Icons.auto_awesome_rounded
                  : Icons.check_circle_outline_rounded,
              color: fgColor,
              size: 32,
            ),
            const SizedBox(height: 10),
            Text(
              next != null
                  ? l10nOf(context).playerUpNextBadge
                  : l10nOf(context).playerFinishedBadge,
              style: TextStyle(
                color: mutedColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              next?.title ?? completed.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: fgColor,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (next != null) ...[
              const SizedBox(height: 4),
              Text(
                next.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: mutedColor, fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                LiquidGlassButton(
                  enabled: liquidGlass,
                  style: LiquidGlassButtonStyle.outlined,
                  accentColor: liquidGlass ? null : AppTheme.mediaOverlayFg,
                  onPressed: handler.dismissCompletedLongFormSuggestion,
                  label: Text(l10nOf(context).playerDismiss),
                ),
                if (next != null)
                  LiquidGlassButton(
                    enabled: liquidGlass,
                    onPressed: () {
                      handler.dismissCompletedLongFormSuggestion();
                      unawaited(handler.playSingle(next));
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(l10nOf(context).playerPlayNext),
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    if (liquidGlass) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: LiquidGlassSurface(
          radius: radius,
          tintColor: scheme.surface,
          tintOpacity: 0.22,
          enableShadow: false,
          padding: const EdgeInsets.all(20),
          child: LiquidGlassBlurScope(enabled: false, child: overlayBody),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        color: AppTheme.scrimBlack.withValues(alpha: 0.78),
        padding: const EdgeInsets.all(20),
        child: overlayBody,
      ),
    );
  }
}
