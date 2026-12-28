part of 'now_playing_sheet.dart';

extension _NowPlayingPanels on _NowPlayingSheetState {
  Widget _buildActivePanelWidget(
    BuildContext context,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    AudioTrack track,
    _PlayerPanel activeTab,
    Color accent,
    Color fg,
    Color fgMuted,
  ) {
    final liquidGlass = watchLiquidGlassUi(ref);
    return switch (activeTab) {
      _PlayerPanel.details => TrackDetailsPanel(
        key: ValueKey('details_${track.id}'),
        track: track,
        fg: fg,
        fgMuted: fgMuted,
        accent: accent,
        onOpenArtist: track.artist.trim().isNotEmpty
            ? () => _navigateToArtist(track)
            : null,
        onOpenAlbum: (track.album != null && track.album!.isNotEmpty)
            ? () => _navigateToAlbum(track)
            : null,
      ),
      _PlayerPanel.queue => UpNextPanel(
        key: const ValueKey('queue_panel'),
        playback: playback,
        accent: accent,
        fg: fg,
        fgMuted: fgMuted,
      ),
      _PlayerPanel.lyrics => LyricsPanel(
        key: ValueKey('lyrics_${track.id}'),
        track: track,
        fg: fg,
        fgMuted: fgMuted,
      ),
      _PlayerPanel.info => Column(
        key: ValueKey('info_${track.id}'),
        children: [
          if (track.kind == MediaKind.podcast)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: liquidGlass
                        ? LiquidGlassButton(
                            enabled: true,
                            style: LiquidGlassButtonStyle.outlined,
                            expand: true,
                            enableBlur: false,
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 10,
                            ),
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 16,
                            ),
                            label: Text(
                              l10nOf(context).playerAnalyzeForAds,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: () async {
                              final l10n = l10nOf(context);
                              final adSkip = ref.read(adSkipServiceProvider);
                              if (adSkip == null) return;
                              final svc = ref.read(podcastServiceProvider);
                              final podcasts = ref.read(podcastsProvider);
                              final dlMgr = ref.read(downloadManagerProvider);
                              _showPlayerToast(l10n.playerAnalyzingEpisodeToast);
                              var extras = svc.extrasForEpisode(track.id);
                              if (extras == null) {
                                final show = podcasts
                                    .where(
                                      (s) =>
                                          s.title.toLowerCase() ==
                                          track.artist.toLowerCase(),
                                    )
                                    .firstOrNull;
                                if (show != null) {
                                  extras = await svc.fetchEpisodeExtras(
                                    show,
                                    track.id,
                                  );
                                }
                              }
                              final cues = await svc.fetchTranscript(extras);
                              final localPath = dlMgr.getLocalPath(track.id);
                              final report = await adSkip
                                  .analyzeEpisodeDetailed(
                                    track,
                                    localFilePath: localPath,
                                    cues: cues,
                                    description: track.description,
                                    forceImmediate: true,
                                  );
                              if (!mounted) return;
                              _showPlayerToast(
                                report.shortSummary,
                                actionLabel: l10n.commonDetails,
                                onAction: () {
                                  if (!context.mounted) return;
                                  unawaited(
                                    showDialog<void>(
                                      context: context,
                                      builder: (ctx) {
                                        final dL10n = l10nOf(ctx);
                                        return LiquidGlassDialog(
                                          enabled:
                                              readLiquidGlassUiFromContext(ctx),
                                          title: Text(
                                            dL10n.playerAdAnalysisDiagnostics,
                                          ),
                                          content: SelectableText(
                                            report.toDiagnosticText(),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              height: 1.4,
                                              fontFamily: 'monospace',
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx),
                                              child: Text(dL10n.commonClose),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  );
                                },
                              );
                            },
                          )
                        : OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: fg,
                              side: BorderSide(
                                color: fgMuted.withValues(alpha: 0.35),
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 10,
                              ),
                            ),
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 16,
                            ),
                            label: Text(
                              l10nOf(context).playerAnalyzeForAds,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: () async {
                              final l10n = l10nOf(context);
                              final adSkip = ref.read(adSkipServiceProvider);
                              if (adSkip == null) return;
                              final svc = ref.read(podcastServiceProvider);
                              final podcasts = ref.read(podcastsProvider);
                              final dlMgr = ref.read(downloadManagerProvider);
                              _showPlayerToast(l10n.playerAnalyzingEpisodeToast);
                              var extras = svc.extrasForEpisode(track.id);
                              if (extras == null) {
                                final show = podcasts
                                    .where(
                                      (s) =>
                                          s.title.toLowerCase() ==
                                          track.artist.toLowerCase(),
                                    )
                                    .firstOrNull;
                                if (show != null) {
                                  extras = await svc.fetchEpisodeExtras(
                                    show,
                                    track.id,
                                  );
                                }
                              }
                              final cues = await svc.fetchTranscript(extras);
                              final localPath = dlMgr.getLocalPath(track.id);
                              final report = await adSkip
                                  .analyzeEpisodeDetailed(
                                    track,
                                    localFilePath: localPath,
                                    cues: cues,
                                    description: track.description,
                                    forceImmediate: true,
                                  );
                              if (!mounted) return;
                              _showPlayerToast(
                                report.shortSummary,
                                actionLabel: l10n.commonDetails,
                                onAction: () {
                                  if (!context.mounted) return;
                                  unawaited(
                                    showDialog<void>(
                                      context: context,
                                      builder: (ctx) {
                                        final dL10n = l10nOf(ctx);
                                        return LiquidGlassDialog(
                                          enabled:
                                              readLiquidGlassUiFromContext(ctx),
                                          title: Text(
                                            dL10n.playerAdAnalysisDiagnostics,
                                          ),
                                          content: SelectableText(
                                            report.toDiagnosticText(),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              height: 1.4,
                                              fontFamily: 'monospace',
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx),
                                              child: Text(dL10n.commonClose),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: liquidGlass
                        ? LiquidGlassButton(
                            enabled: true,
                            style: LiquidGlassButtonStyle.outlined,
                            expand: true,
                            enableBlur: false,
                            accentColor: accent,
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 10,
                            ),
                            icon: const Icon(Icons.flag_rounded, size: 16),
                            label: Text(
                              l10nOf(context).playerMarkAsAd,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: () async {
                              await handler.markRecentPodcastWindowAsAd();
                              if (!mounted || !context.mounted) return;
                              _showPlayerToast(
                                l10nOf(context).playerMarkedAsAdToast,
                              );
                            },
                          )
                        : OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: accent,
                              side: BorderSide(
                                color: accent.withValues(alpha: 0.55),
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 10,
                              ),
                            ),
                            icon: const Icon(Icons.flag_rounded, size: 16),
                            label: Text(
                              l10nOf(context).playerMarkAsAd,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: () async {
                              await handler.markRecentPodcastWindowAsAd();
                              if (!mounted || !context.mounted) return;
                              _showPlayerToast(
                                l10nOf(context).playerMarkedAsAdToast,
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: LongFormInfoPanel(
              track: track,
              fg: fg,
              fgMuted: fgMuted,
              accent: accent,
            ),
          ),
        ],
      ),
      _PlayerPanel.chapters => ChaptersTranscriptPanel(
        key: ValueKey('chapters_${track.id}'),
        track: track,
        fg: fg,
        fgMuted: fgMuted,
        accent: accent,
      ),
      _PlayerPanel.bookmarks => BookmarksPanel(
        key: ValueKey('marks_${track.id}'),
        track: track,
        accent: accent,
        fg: fg,
        fgMuted: fgMuted,
      ),
    };
  }

  Widget _buildLandscapeExpandedPlayer(
    BuildContext context,
    PlaybackSnapshot playback,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted,
    AdaptiveLayout layout, {
    required _PlayerPanel activeTab,
    required Widget panelChild,
    required Color topColor,
    required Color midColor,
    required Color botColor,
    required Color solidBase,
    required bool isLight,
    bool showArt = true,
  }) {
    final handler = ref.read(audioHandlerProvider);
    final liquidGlass = watchLiquidGlassUi(ref);
    final isLongForm = track.kind.isLongForm;
    final compact = layout.isShortLandscape;
    final topInset = MediaQuery.paddingOf(context).top;
    final l10n = l10nOf(context);
    final tabs = isLongForm
        ? [
            (_PlayerPanel.info, Icons.info_outline_rounded, l10n.playerTabInfo),
            (
              _PlayerPanel.chapters,
              Icons.list_alt_rounded,
              l10n.playerTabChapters,
            ),
            (
              _PlayerPanel.bookmarks,
              Icons.bookmark_border_rounded,
              l10n.playerTabMarks,
            ),
          ]
        : [
            (
              _PlayerPanel.details,
              Icons.info_outline_rounded,
              l10n.playerTabDetails,
            ),
            (
              _PlayerPanel.queue,
              Icons.queue_music_rounded,
              l10n.playerTabQueue,
            ),
            (_PlayerPanel.lyrics, Icons.lyrics_outlined, l10n.playerTabLyrics),
          ];

    return Row(
      children: [
        Expanded(
          flex: 48,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (showArt)
                RepaintBoundary(
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        AppTheme.mediaOverlayFg,
                        AppTheme.mediaOverlayFg,
                        AppTheme.transparent,
                      ],
                      stops: [0.0, 0.80, 1.0],
                    ).createShader(bounds),
                    child: ClipRect(
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final artSide = math.min(c.maxWidth, c.maxHeight);
                          return (!isLongForm && playback.queue.length > 1)
                              ? _SyncedQueuePager(
                                  key: ValueKey(
                                    'land_pv_${Object.hashAll(playback.queue.map((t) => t.id))}_${playback.queue.length}',
                                  ),
                                  currentIndex: playback.currentIndex,
                                  currentTrackId: playback.currentTrack?.id,
                                  itemCount: playback.queue.length,
                                  onUserPageSettled: handler.jumpToQueueIndex,
                                  itemBuilder: (context, idx) {
                                    final qTrack = playback.queue[idx];
                                    return KeyedSubtree(
                                      key: ValueKey(
                                        'land_art_${qTrack.id}_$idx',
                                      ),
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        child: SizedBox(
                                          width: artSide,
                                          height: artSide,
                                          child: GrayscaleIf(
                                            enabled: qTrack.isUnowned,
                                            child: ArtworkImage(
                                              url: highResArtworkUrl(
                                                qTrack.artworkUrl,
                                              ),
                                              size: artSide,
                                              radius: 0,
                                              kind: qTrack.kind,
                                              fadeInDuration: Duration.zero,
                                              cacheWidth: 1024,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                )
                              : _SpokenWordSwipeWrapper(
                                  enabled: isLongForm,
                                  accent: accent,
                                  fg: fg,
                                  onBack10: () => _backTenSeconds(handler),
                                  onForward30: () =>
                                      _forwardThirtySeconds(handler),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: SizedBox(
                                      width: artSide,
                                      height: artSide,
                                      child: GrayscaleIf(
                                        enabled: track.isUnowned,
                                        child: ArtworkImage(
                                          key: ValueKey('land_art_${track.id}'),
                                          url: highResArtworkUrl(
                                            track.artworkUrl,
                                          ),
                                          size: artSide,
                                          radius: 0,
                                          kind: track.kind,
                                          fadeInDuration: Duration.zero,
                                          cacheWidth: 1024,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                        },
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset + (compact ? 64 : 84),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          solidBase.withValues(alpha: 0.72),
                          AppTheme.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: compact ? 230 : 320,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppTheme.transparent,
                          midColor.withValues(alpha: 0.82),
                          botColor.withValues(alpha: 0.98),
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              if (isLongForm && playback.completedLongFormTrack?.id == track.id)
                _buildSuggestedNextOverlay(context, track, 0),
              SafeArea(
                right: false,
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 8 : 16,
                      ),
                      child: LayoutBuilder(
                        builder: (context, c) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: c.maxWidth),
                            child: _buildPlayerTopBarRow(
                              context,
                              track,
                              accent,
                              fg,
                              compact: compact || c.maxWidth < 220,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 14 : 24,
                        0,
                        compact ? 18 : 28,
                        compact ? 6 : 16,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildTrackMetadataBlock(
                            context,
                            handler,
                            track,
                            accent,
                            fg,
                            fgMuted,
                            compact: compact,
                          ),
                          SizedBox(height: compact ? 4 : 10),
                          FullPlayerSeekBar(fg: fg, fgMuted: fgMuted),
                          SizedBox(height: compact ? 4 : 12),
                          LayoutBuilder(
                            builder: (context, c) => FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minWidth: c.maxWidth,
                                ),
                                child: isLongForm
                                    ? _buildLongFormControls(
                                        context,
                                        playback,
                                        handler,
                                        accent,
                                        fg,
                                        compact: compact,
                                      )
                                    : _buildMusicControls(
                                        context,
                                        playback,
                                        handler,
                                        accent,
                                        fg,
                                        fgMuted,
                                        compact: compact,
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 52,
          child: SafeArea(
            left: false,
            child: Column(
              children: [
                Padding(
                  padding: liquidGlass
                      ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                      : EdgeInsets.zero,
                  child: Row(
                    children: [
                      for (final (tab, icon, label) in tabs)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: activeTab == tab,
                            label: label,
                            child: liquidGlass
                                ? LiquidGlassInteractive(
                                    scaleOnPress: 0.96,
                                    onTap: () {
                                      unawaited(
                                        HapticFeedback.selectionClick(),
                                      );
                                      _setActiveTab(tab);
                                    },
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minHeight: 48,
                                      ),
                                      child: Center(
                                        heightFactor: 1.0,
                                        child: LiquidGlassSurface(
                                          enabled: activeTab == tab,
                                          enableBlur: false,
                                          variant: LiquidGlassVariant.clear,
                                          radius: 999,
                                          tintColor: accent,
                                          tintOpacity: 0.24,
                                          borderColor: accent.withValues(
                                            alpha: 0.50,
                                          ),
                                          enableShadow: false,
                                          child: Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: compact ? 8 : 10,
                                            ),
                                            child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                icon,
                                                size: 16,
                                                color: activeTab == tab
                                                    ? accent
                                                    : fgMuted,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.8,
                                                    color: activeTab == tab
                                                        ? accent
                                                        : fgMuted,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                : InkWell(
                                    onTap: () => _setActiveTab(tab),
                                    child: Container(
                                      constraints: const BoxConstraints(
                                        minHeight: 48,
                                      ),
                                      padding: EdgeInsets.symmetric(
                                        vertical: compact ? 10 : 14,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: activeTab == tab
                                                ? accent
                                                : AppTheme.transparent,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            icon,
                                            size: 16,
                                            color: activeTab == tab
                                                ? accent
                                                : fgMuted,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.8,
                                                color: activeTab == tab
                                                    ? accent
                                                    : fgMuted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                    ],
                  ),
                ),
                Divider(height: 1, color: fg.withValues(alpha: 0.08)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 16, 4),
                    child: LiquidGlassBlurScope(
                      enabled: !liquidGlass,
                      child: panelChild,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFullPlayer(
    BuildContext context,
    PlaybackSnapshot playback,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted,
    Color solidBase,
    Color drawerTintBase,
    bool isLight,
    double fullArtSize,
    double maxTravel, {
    required _PlayerPanel activeTab,
    required Widget panelChild,
  }) {
    final handler = ref.read(audioHandlerProvider);
    final liquidGlass = watchLiquidGlassUi(ref);
    final isLongForm = track.kind.isLongForm;

    final mediaSize = MediaQuery.sizeOf(context);
    final screenHeight = mediaSize.height;
    final screenWidth = mediaSize.width;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.0);

    final d = _drawerCtrl.value;
    final collapsedDrawerH =
        bottomInset + math.max(72.0, 48.0 + 24.0 * textScale);
    final fullDrawerH = (screenHeight - topInset - 64.0).clamp(
      collapsedDrawerH + 140.0,
      screenHeight,
    );
    final midArtTarget = _portraitMidArtHeight(
      screenWidth,
      screenHeight,
      AdaptiveLayout(mediaSize),
    );
    final midDrawerH = (screenHeight - midArtTarget).clamp(
      collapsedDrawerH + 120.0,
      math.max(collapsedDrawerH + 120.0, fullDrawerH - 80.0),
    );
    final drawerTravel = d <= kDrawerMidStop
        ? ((midDrawerH - collapsedDrawerH) / kDrawerMidStop).clamp(
            1.0,
            double.infinity,
          )
        : ((fullDrawerH - midDrawerH) / (1.0 - kDrawerMidStop)).clamp(
            1.0,
            double.infinity,
          );
    final drawerH = d <= kDrawerMidStop
        ? lerpDouble(collapsedDrawerH, midDrawerH, d / kDrawerMidStop)!
        : lerpDouble(
            midDrawerH,
            fullDrawerH,
            (d - kDrawerMidStop) / (1.0 - kDrawerMidStop),
          )!;

    final controlsOpacity = (1.0 - ((d - 0.5) / 0.28)).clamp(0.0, 1.0);
    final topMiniOpacity = ((d - 0.65) / 0.35).clamp(0.0, 1.0);
    final midProgress = (d / 0.5).clamp(0.0, 1.0);
    final controlsBottom = lerpDouble(
      collapsedDrawerH + 6,
      midDrawerH,
      midProgress,
    )!;

    final drawerOpaqueColor = Color.alphaBlend(
      drawerTintBase.withValues(alpha: isLight ? 0.92 : 0.96),
      solidBase,
    );
    final drawerBgAlpha = (d / 0.12).clamp(0.0, 1.0);
    final drawerSurfaceColor = Color.lerp(
      AppTheme.transparent,
      drawerOpaqueColor,
      drawerBgAlpha,
    )!;

    final l10n = l10nOf(context);
    final tabs = isLongForm
        ? [
            (_PlayerPanel.info, Icons.info_outline_rounded, l10n.playerTabInfo),
            (
              _PlayerPanel.chapters,
              Icons.list_alt_rounded,
              l10n.playerTabChapters,
            ),
            (
              _PlayerPanel.bookmarks,
              Icons.bookmark_border_rounded,
              l10n.playerTabMarks,
            ),
          ]
        : [
            (
              _PlayerPanel.details,
              Icons.info_outline_rounded,
              l10n.playerTabDetails,
            ),
            (
              _PlayerPanel.queue,
              Icons.queue_music_rounded,
              l10n.playerTabQueue,
            ),
            (_PlayerPanel.lyrics, Icons.lyrics_outlined, l10n.playerTabLyrics),
          ];

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topInset + 56,
          child: IgnorePointer(
            ignoring: controlsOpacity < 0.1,
            child: Opacity(
              opacity: controlsOpacity,
              child: Container(
                padding: EdgeInsets.fromLTRB(20, topInset, 20, 0),
                decoration: midProgress > 0.02
                    ? BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            solidBase.withValues(alpha: 0.72 * midProgress),
                            solidBase.withValues(alpha: 0.0),
                          ],
                        ),
                      )
                    : null,
                child: _buildPlayerTopBarRow(context, track, accent, fg),
              ),
            ),
          ),
        ),
        Positioned(
          top: topInset,
          left: 0,
          right: 0,
          height: 64,
          child: IgnorePointer(
            ignoring: topMiniOpacity < 0.1,
            child: Opacity(
              opacity: topMiniOpacity,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (det) =>
                    _onDrawerDragUpdate(det, drawerTravel),
                onVerticalDragEnd: _onDrawerDragEnd,
                onVerticalDragCancel: _onDrawerDragCancel,
                child: _buildCompactPlayerBar(
                  context: context,
                  playback: playback,
                  track: track,
                  accent: accent,
                  fg: fg,
                  fgMuted: fgMuted,
                  usePager:
                      d >= 0.995 &&
                      !track.kind.isLongForm &&
                      playback.queue.length > 1,
                  showLeadingArtWhenNotPager: d >= 0.995,
                  artSize: 46,
                  onTap: () => _animateDrawerTo(0.0),
                  pagerKeyPrefix: 'top_mini_pv',
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: (controlsBottom - 26.0 * midProgress).clamp(
            0.0,
            screenHeight,
          ),
          child: IgnorePointer(
            ignoring: controlsOpacity < 0.1,
            child: Opacity(
              opacity: controlsOpacity,
              child: Container(
                decoration: midProgress > 0.02
                    ? BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            drawerOpaqueColor.withValues(alpha: 0.0),
                            drawerOpaqueColor.withValues(
                              alpha: 0.78 * midProgress,
                            ),
                            drawerOpaqueColor.withValues(
                              alpha: 1.0 * midProgress,
                            ),
                          ],
                          stops: const [0.0, 0.35, 1.0],
                        ),
                      )
                    : null,
                padding: EdgeInsets.fromLTRB(
                  20,
                  24,
                  20,
                  lerpDouble(4, 10, midProgress)! + 26.0 * midProgress,
                ),
                child: RepaintBoundary(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildTrackMetadataBlock(
                        context,
                        handler,
                        track,
                        accent,
                        fg,
                        fgMuted,
                      ),
                      const SizedBox(height: 10),
                      FullPlayerSeekBar(fg: fg, fgMuted: fgMuted),
                      const SizedBox(height: 12),
                      if (isLongForm)
                        _buildLongFormControls(
                          context,
                          playback,
                          handler,
                          accent,
                          fg,
                        )
                      else
                        _buildMusicControls(
                          context,
                          playback,
                          handler,
                          accent,
                          fg,
                          fgMuted,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: drawerH,
          child: Builder(
            builder: (context) {
              final drawerBody = Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragStart: (details) {
                        final screenHeight = MediaQuery.sizeOf(context).height;
                        final bottomGuard =
                            math.max(
                              MediaQuery.paddingOf(context).bottom,
                              24.0,
                            ) +
                            20.0;
                        if (_drawerCtrl.value < 0.05 &&
                            details.globalPosition.dy >=
                                screenHeight - bottomGuard) {
                          _ignoreDrawerDrag = true;
                          return;
                        }
                        _ignoreDrawerDrag = false;
                        if (_drawerCtrl.value < 0.05) {
                          final third = screenWidth / 3;
                          final idx = (details.localPosition.dx / third)
                              .floor()
                              .clamp(0, 2);
                          _setActiveTab(tabs[idx].$1);
                        }
                      },
                      onVerticalDragUpdate: (det) {
                        if (_ignoreDrawerDrag) return;
                        _onDrawerDragUpdate(det, drawerTravel);
                      },
                      onVerticalDragEnd: (det) {
                        if (_ignoreDrawerDrag) {
                          _ignoreDrawerDrag = false;
                          return;
                        }
                        _onDrawerDragEnd(det);
                      },
                      onVerticalDragCancel: () {
                        if (_ignoreDrawerDrag) {
                          _ignoreDrawerDrag = false;
                          return;
                        }
                        _onDrawerDragCancel();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              button: true,
                              label: d < 0.1
                                  ? l10n.playerExpandDrawer
                                  : l10n.playerCollapseDrawer,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (d < 0.1) {
                                    _animateDrawerTo(kDrawerMidStop);
                                  } else {
                                    _animateDrawerTo(0.0);
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    top: 10,
                                    bottom: 4,
                                  ),
                                  child: Center(
                                    child: Container(
                                      width: 38,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        color: fg.withValues(alpha: 0.35),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                for (final tab in tabs)
                                  Expanded(
                                    child: liquidGlass
                                        ? Semantics(
                                            button: true,
                                            selected:
                                                d >= 0.1 && activeTab == tab.$1,
                                            label: tab.$3,
                                            child: LiquidGlassInteractive(
                                              onTap: () {
                                                unawaited(
                                                  HapticFeedback
                                                      .selectionClick(),
                                                );
                                                _onTabTapped(tab.$1);
                                              },
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                      minHeight: 48,
                                                    ),
                                                child: Center(
                                                  heightFactor: 1.0,
                                                  child: LiquidGlassSurface(
                                                    enabled:
                                                        d >= 0.1 &&
                                                        activeTab == tab.$1,
                                                    enableBlur: false,
                                                    variant:
                                                        LiquidGlassVariant
                                                            .clear,
                                                    radius: 999,
                                                    tintColor: accent,
                                                    tintOpacity: 0.24,
                                                    borderColor: accent
                                                        .withValues(
                                                          alpha: 0.50,
                                                        ),
                                                    enableShadow: false,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 10,
                                                            vertical: 8,
                                                          ),
                                                      child: Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      children: [
                                                        Icon(
                                                          tab.$2,
                                                          size: 18,
                                                          color:
                                                              (d >= 0.1 &&
                                                                  activeTab ==
                                                                      tab.$1)
                                                              ? accent
                                                              : fgMuted,
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        Flexible(
                                                          child: Text(
                                                            tab.$3,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 13,
                                                              fontWeight:
                                                                  (d >= 0.1 &&
                                                                      activeTab ==
                                                                          tab.$1)
                                                                  ? FontWeight
                                                                        .w700
                                                                  : FontWeight
                                                                        .w500,
                                                              color:
                                                                  (d >= 0.1 &&
                                                                      activeTab ==
                                                                          tab.$1)
                                                                  ? accent
                                                                  : fgMuted,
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
                                        )
                                        : TextButton.icon(
                                            onPressed: () =>
                                                _onTabTapped(tab.$1),
                                            icon: Icon(tab.$2, size: 18),
                                            label: Text(
                                              tab.$3,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            style: TextButton.styleFrom(
                                              minimumSize: const Size(48, 48),
                                              tapTargetSize:
                                                  MaterialTapTargetSize.padded,
                                              foregroundColor:
                                                  (d >= 0.1 &&
                                                      activeTab == tab.$1)
                                                  ? accent
                                                  : fgMuted,
                                            ),
                                          ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (d > 0.14) ...[
                      Divider(height: 1, color: fg.withValues(alpha: 0.08)),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(16, 4, 16, bottomInset),
                          child: panelChild,
                        ),
                      ),
                    ] else
                      SizedBox(height: bottomInset + 4),
                  ],
                ),
              );

              if (liquidGlass && d > 0.12) {
                return ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: LiquidGlassSurface(
                    radius: 24,
                    tintColor: drawerTintBase,
                    tintOpacity: 0.28,
                    enableShadow: d > 0.05,
                    child: LiquidGlassBlurScope(
                      enabled: false,
                      child: drawerBody,
                    ),
                  ),
                );
              }

              return Container(
                decoration: BoxDecoration(
                  color: liquidGlass
                      ? drawerSurfaceColor.withValues(
                          alpha: 0.65 * drawerBgAlpha,
                        )
                      : drawerSurfaceColor,
                  boxShadow: !liquidGlass && d > 0.05
                      ? [
                          BoxShadow(
                            color: AppTheme.scrimBlack.withValues(
                              alpha: 0.28 * drawerBgAlpha,
                            ),
                            blurRadius: 20,
                            offset: const Offset(0, -4),
                          ),
                        ]
                      : null,
                ),
                child: drawerBody,
              );
            },
          ),
        ),
      ],
    );
  }
}

void showSleepTimerSheet(
  BuildContext context,
  AppAudioHandler handler,
  PlaybackSnapshot playback,
) {
  const options = [15, 30, 45, 60];
  final liquidGlass = readLiquidGlassUiFromContext(context);
  unawaited(
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      constraints: modalSheetConstraints(context),
      backgroundColor: liquidGlass ? AppTheme.transparent : null,
      elevation: liquidGlass ? 0 : null,
      builder: (ctx) {
        final l10n = l10nOf(ctx);
        return LiquidGlassSheetContainer(
          enabled: liquidGlass,
          child: MediaQuery.removePadding(
            context: ctx,
            removeLeft: true,
            removeRight: true,
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              bottom: !liquidGlass,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: Text(
                        l10n.playerSleepTimer,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.skip_next_rounded),
                      title: Text(l10n.playerSleepEndOfTrack),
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
                        title: Text(l10n.playerSleepMinutes(mins)),
                        onTap: () {
                          handler.setSleepTimer(Duration(minutes: mins));
                          Navigator.pop(ctx);
                        },
                      ),
                    if (playback.hasSleepTimer)
                      ListTile(
                        leading: const Icon(Icons.cancel_outlined),
                        title: Text(l10n.playerSleepCancelTimer),
                        onTap: () {
                          handler.setSleepTimer(null);
                          Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _SyncedQueuePager extends StatefulWidget {
  const _SyncedQueuePager({
    super.key,
    required this.currentIndex,
    required this.itemCount,
    required this.itemBuilder,
    required this.onUserPageSettled,
    this.currentTrackId,
    this.physics,
  });

  final int currentIndex;
  final String? currentTrackId;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ValueChanged<int> onUserPageSettled;
  final ScrollPhysics? physics;

  @override
  State<_SyncedQueuePager> createState() => _SyncedQueuePagerState();
}

class _SyncedQueuePagerState extends State<_SyncedQueuePager> {
  late final PageController _ctrl;
  bool _userDragged = false;
  bool _isProgrammatic = false;

  int get _safeInitialPage {
    if (widget.itemCount <= 0) return 0;
    return widget.currentIndex.clamp(0, widget.itemCount - 1);
  }

  @override
  void initState() {
    super.initState();
    _ctrl = PageController(initialPage: _safeInitialPage, keepPage: false);
  }

  @override
  void didUpdateWidget(covariant _SyncedQueuePager oldWidget) {
    super.didUpdateWidget(oldWidget);
    final indexChanged = widget.currentIndex != oldWidget.currentIndex;
    final trackChanged = widget.currentTrackId != oldWidget.currentTrackId;
    if ((indexChanged || trackChanged) &&
        widget.currentIndex >= 0 &&
        widget.currentIndex < widget.itemCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_ctrl.hasClients ||
            _ctrl.position.isScrollingNotifier.value) {
          return;
        }
        final currentPage = _ctrl.page?.round() ?? -1;
        if (currentPage != widget.currentIndex) {
          if (!indexChanged || (currentPage - widget.currentIndex).abs() > 1) {
            _isProgrammatic = true;
            _ctrl.jumpToPage(widget.currentIndex);
            _isProgrammatic = false;
          } else {
            _isProgrammatic = true;
            unawaited(
              _ctrl
                  .animateToPage(
                    widget.currentIndex,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                  )
                  .whenComplete(() => _isProgrammatic = false),
            );
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth != 0 || n.metrics.axis != Axis.horizontal) {
          return false;
        }
        if (n is UserScrollNotification && n.direction.name != 'idle') {
          _userDragged = true;
          return false;
        }
        if (n is ScrollEndNotification) {
          final wasUser = _userDragged;
          _userDragged = false;
          if (!wasUser || _isProgrammatic || !_ctrl.hasClients) {
            return false;
          }
          final settled = _ctrl.page?.round() ?? -1;
          if (settled >= 0 &&
              settled < widget.itemCount &&
              settled != widget.currentIndex) {
            widget.onUserPageSettled(settled);
          }
        }
        return false;
      },
      child: PageView.builder(
        controller: _ctrl,
        physics: widget.physics,
        itemCount: widget.itemCount,
        itemBuilder: widget.itemBuilder,
      ),
    );
  }
}
