part of 'now_playing_sheet.dart';

extension _NowPlayingControls on _NowPlayingSheetState {
  Widget _buildPlayerTopBarRow(
    BuildContext context,
    AudioTrack track,
    Color accent,
    Color fg, {
    bool compact = false,
  }) {
    final l10n = l10nOf(context);
    final isDownloaded = ref.watch(
      downloadsProvider.select((s) => s.isDownloaded(track.id)),
    );
    final dlProgress = ref.watch(
      downloadProgressProvider.select((m) => m[track.id]),
    );
    final castSupported = ref.watch(
      castStateProvider.select((s) => s.isSupported),
    );
    final castConnected = ref.watch(
      castStateProvider.select((s) => s.isConnected),
    );
    final query = '${track.title.replaceAll(' (Preview)', '')} ${track.artist}';
    const btnConstraints = BoxConstraints(minWidth: 48, minHeight: 48);
    final btnPadding = compact ? EdgeInsets.zero : null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          constraints: btnConstraints,
          padding: btnPadding,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: compact ? 26 : 30,
            color: fg,
          ),
          tooltip: l10n.playerMinimize,
          onPressed: _collapse,
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (track.isUnowned) ...[
              Builder(
                builder: (context) {
                  ref.watch(mediaRequestsProvider);
                  final isRequested =
                      ref
                          .read(mediaRequestsProvider.notifier)
                          .findMatch(
                            externalId: track.id,
                            title: track.title,
                            artist: track.artist,
                          ) !=
                      null;
                  final style = FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  );
                  void onTap() => unawaited(
                    toggleMediaRequest(
                      context,
                      ref,
                      title: track.title,
                      artist: track.artist,
                      album: track.album,
                      kind: track.kind.name,
                      externalId: track.id,
                    ),
                  );
                  if (isRequested) {
                    return FilledButton.tonalIcon(
                      onPressed: onTap,
                      icon: const Icon(Icons.check_circle_rounded, size: 17),
                      label: Text(
                        l10n.commonRequested,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: style,
                    );
                  }
                  return FilledButton.icon(
                    onPressed: onTap,
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      size: 17,
                    ),
                    label: Text(
                      l10n.commonRequest,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: style,
                  );
                },
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: () {
                  showOpenInAnotherAppSheet(context, query, kind: track.kind);
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: Text(
                  l10n.commonOpen,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
              ),
            ] else ...[
              IconButton(
                constraints: btnConstraints,
                padding: btnPadding,
                icon: dlProgress != null
                    ? Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              value: dlProgress,
                              strokeWidth: 2,
                              color: accent,
                            ),
                          ),
                          Icon(Icons.close_rounded, size: 12, color: accent),
                        ],
                      )
                    : Icon(
                        downloadIconFor(
                          isDownloaded: isDownloaded,
                          isSmart: ref.watch(
                            downloadsProvider.select(
                              (s) => s.items[track.id]?.isSmart ?? false,
                            ),
                          ),
                        ),
                        color: isDownloaded
                            ? (ref.watch(
                                    downloadsProvider.select(
                                      (s) =>
                                          s.items[track.id]?.isSmart ?? false,
                                    ),
                                  )
                                  ? fg.withValues(alpha: 0.78)
                                  : accent)
                            : fg,
                      ),
                style: isDownloaded
                    ? IconButton.styleFrom(
                        backgroundColor: accent.withValues(alpha: 0.18),
                      )
                    : null,
                tooltip: downloadTooltipFor(
                  isDownloaded: isDownloaded,
                  isSmart: ref.watch(
                    downloadsProvider.select(
                      (s) => s.items[track.id]?.isSmart ?? false,
                    ),
                  ),
                  isDownloading: dlProgress != null,
                  l10n: l10n,
                ),
                onPressed: () {
                  unawaited(handleTrackDownloadTap(context, ref, track));
                },
              ),
              SizedBox(width: compact ? 2 : 4),
              IconButton(
                constraints: btnConstraints,
                padding: btnPadding,
                icon: Icon(Icons.open_in_new_rounded, color: fg),
                tooltip: l10n.commonOpenInAnotherApp,
                onPressed: () {
                  showOpenInAnotherAppSheet(context, query, kind: track.kind);
                },
              ),
            ],
            if (castSupported) ...[
              SizedBox(width: compact ? 2 : 4),
              IconButton(
                constraints: btnConstraints,
                padding: btnPadding,
                icon: Icon(
                  castConnected
                      ? Icons.cast_connected_rounded
                      : Icons.cast_rounded,
                  color: castConnected ? accent : fg,
                ),
                tooltip: l10n.castTooltip,
                onPressed: () {
                  showCastPickerSheet(context, ref);
                },
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildTrackMetadataBlock(
    BuildContext context,
    AppAudioHandler handler,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted, {
    bool compact = false,
  }) {
    final l10n = l10nOf(context);
    final disliked = ref.watch(dislikedTracksProvider).contains(track.id);
    final titleSize = compact ? 17.0 : 20.0;
    final subSize = compact ? 13.0 : 14.0;
    final iconSize = compact ? 21.0 : 24.0;
    const btnMin = 48.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: _playerToastText == null
              ? const SizedBox.shrink()
              : Padding(
                  key: ValueKey(_playerToastText),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh
                        .withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(12),
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _playerToastText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fg,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (_playerToastActionLabel != null &&
                              _playerToastAction != null)
                            TextButton(
                              onPressed: _playerToastAction,
                              style: TextButton.styleFrom(
                                foregroundColor: accent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                minimumSize: const Size(48, 48),
                                tapTargetSize: MaterialTapTargetSize.padded,
                              ),
                              child: Text(
                                _playerToastActionLabel!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        if (track.kind == MediaKind.music) ...[
          Row(
            children: [
              Expanded(
                child: MarqueeText(
                  track.title,
                  style: TextStyle(
                    fontSize: titleSize,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (!track.isUnowned)
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: btnMin,
                    minHeight: btnMin,
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: iconSize,
                  icon: Icon(Icons.playlist_add_rounded, color: fgMuted),
                  tooltip: l10n.playerAddToPlaylist,
                  onPressed: () {
                    unawaited(showAddToPlaylistSheet(context, ref, track));
                  },
                ),
              IconButton(
                constraints: const BoxConstraints(
                  minWidth: btnMin,
                  minHeight: btnMin,
                ),
                padding: EdgeInsets.zero,
                iconSize: iconSize,
                icon: Icon(
                  disliked
                      ? Icons.thumb_down_rounded
                      : Icons.thumb_down_outlined,
                  color: disliked ? accent : fgMuted,
                ),
                tooltip: l10n.playerDislikeTooltip,
                onPressed: () async {
                  await ref
                      .read(dislikedTracksProvider.notifier)
                      .toggle(track.id);
                  unawaited(
                    ref
                        .read(excludedRecommendationsProvider.notifier)
                        .toggle(track.id, exclude: !disliked),
                  );
                  if (mounted) {
                    _showPlayerToast(
                      !disliked
                          ? l10n.playerExcludedFromAutoMixes
                          : l10n.playerRemovedDislike,
                      actionLabel: !disliked ? l10n.playerDislikesLabel : null,
                      onAction: !disliked
                          ? () {
                              _dismissPlayerToast();
                              _collapse();
                              unawaited(
                                Navigator.of(context, rootNavigator: true).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const DislikesScreen(),
                                  ),
                                ),
                              );
                            }
                          : null,
                    );
                  }
                },
              ),
              IconButton(
                constraints: const BoxConstraints(
                  minWidth: btnMin,
                  minHeight: btnMin,
                ),
                padding: EdgeInsets.zero,
                iconSize: iconSize,
                icon: Icon(
                  track.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: track.isFavorite ? accent : fgMuted,
                ),
                tooltip: l10n.playerFavorite,
                onPressed: () async {
                  final wasFav = track.isFavorite;
                  await handler.toggleCurrentTrackFavorite();
                  ref
                      .read(favoritesProvider.notifier)
                      .toggleOptimistic(track.copyWith(isFavorite: !wasFav));
                  if (mounted) {
                    _showPlayerToast(
                      !wasFav
                          ? l10n.playerAddedToFavorites
                          : l10n.playerRemovedFromFavorites,
                      actionLabel: !wasFav ? l10n.commonView : null,
                      onAction: !wasFav
                          ? () {
                              _dismissPlayerToast();
                              _collapse();
                              widget.onOpenFavorites();
                            }
                          : null,
                    );
                  }
                },
              ),
            ],
          ),
          SizedBox(height: compact ? 1 : 3),
          SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    button: track.artist.trim().isNotEmpty,
                    label: track.artist,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: track.artist.trim().isNotEmpty
                          ? () => _navigateToArtist(track)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          track.artist,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: subSize,
                            color: fgMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (track.album != null && track.album!.isNotEmpty) ...[
                    Text(
                      ' • ',
                      style: TextStyle(fontSize: subSize, color: fgMuted),
                    ),
                    Semantics(
                      button: true,
                      label: track.album!,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => _navigateToAlbum(track),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            track.album!,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: subSize,
                              color: fgMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ] else ...[
          ValueListenableBuilder<PodcastAdSegment?>(
            valueListenable: handler.activeManualSkipAdNotifier,
            builder: (context, manualAd, _) {
              return AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: manualAd == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Material(
                            color: AppTheme.statusAdSkip.withValues(
                              alpha: 0.18,
                            ),
                            borderRadius: BorderRadius.circular(999),
                            child: Semantics(
                              button: true,
                              label: l10n.playerSkipAd,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () {
                                  unawaited(handler.skipActiveManualAd());
                                },
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AppTheme.statusAdSkip.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.fast_forward_rounded,
                                        size: 15,
                                        color: AppTheme.statusAdSkip,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        l10n.playerSkipAd,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.statusAdSkip,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              );
            },
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      button: track.kind == MediaKind.audiobook,
                      label: track.title,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: track.kind == MediaKind.audiobook
                            ? () => _navigateToBook(track)
                            : null,
                        child: Text(
                          track.title,
                          maxLines: compact ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: titleSize,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 2 : 4),
                    Semantics(
                      button:
                          track.kind == MediaKind.podcast ||
                          track.kind == MediaKind.audiobook ||
                          track.albumId != null,
                      label: track.artist,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: track.kind == MediaKind.podcast
                            ? () => _navigateToPodcast(context, track)
                            : (track.kind == MediaKind.audiobook
                                  ? () => _navigateToAuthor(track)
                                  : (track.albumId != null
                                        ? () => _navigateToAlbum(track)
                                        : null)),
                        child: Text(
                          track.kind == MediaKind.audiobook &&
                                  track.album != null &&
                                  track.album != track.title
                              ? '${track.album} • ${track.artist}'
                              : track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 13 : 15,
                            color: fgMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (track.kind == MediaKind.podcast)
                Builder(
                  builder: (context) {
                    final epState = ref
                        .watch(episodeStatesProvider)
                        .value?[track.id];
                    final inInboxList = ref.watch(
                      podcastInboxProvider.select(
                        (async) =>
                            async.value?.any((e) => e.id == track.id) ?? false,
                      ),
                    );
                    final inInbox =
                        epState?.inboxState == 1 ||
                        ((epState?.inboxState ?? 0) != -1 && inInboxList);
                    return IconButton(
                      iconSize: compact ? 22 : 26,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      style: inInbox
                          ? IconButton.styleFrom(
                              backgroundColor: accent.withValues(alpha: 0.18),
                            )
                          : null,
                      icon: Icon(
                        inInbox ? Icons.inbox_rounded : Icons.inbox_outlined,
                        color: inInbox ? accent : fgMuted,
                      ),
                      tooltip: inInbox
                          ? l10n.playerRemoveFromInbox
                          : l10n.playerAddToInbox,
                      onPressed: () async {
                        await setPodcastEpisodeInInbox(ref, track.id, !inInbox);
                      },
                    );
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildMusicControls(
    BuildContext context,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg,
    Color fgMuted, {
    bool compact = false,
  }) {
    final l10n = l10nOf(context);
    final skipSize = compact ? 28.0 : 36.0;
    const btnConstraints = BoxConstraints(minWidth: 48, minHeight: 48);
    return LayoutBuilder(
      builder: (context, constraints) {
        final row = Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              constraints: btnConstraints,
              tooltip: playback.shuffleEnabled
                  ? l10n.playerShuffleOn
                  : l10n.playerShuffleOff,
              icon: Icon(
                Icons.shuffle_rounded,
                color: playback.shuffleEnabled ? accent : fgMuted,
              ),
              onPressed: handler.toggleShuffle,
            ),
            IconButton(
              constraints: btnConstraints,
              tooltip: l10n.playerPreviousTrack,
              icon: Icon(
                Icons.skip_previous_rounded,
                size: skipSize,
                color: fg,
              ),
              onPressed: handler.skipToPrevious,
            ),
            _PlayPauseButton(
              isPlaying: playback.isPlaying,
              isBuffering: playback.isBuffering,
              onTap: playback.isPlaying ? handler.pause : handler.play,
              size: compact ? 50 : 68,
            ),
            IconButton(
              constraints: btnConstraints,
              tooltip: l10n.playerNextTrack,
              icon: Icon(Icons.skip_next_rounded, size: skipSize, color: fg),
              onPressed: handler.skipToNext,
            ),
            IconButton(
              constraints: btnConstraints,
              tooltip: switch (playback.repeatMode) {
                LoopMode.one => l10n.playerRepeatOne,
                LoopMode.all => l10n.playerRepeatAll,
                LoopMode.off => l10n.playerRepeatOff,
              },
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
        if (!constraints.hasBoundedWidth) return row;
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: row,
          ),
        );
      },
    );
  }

  Widget _buildLongFormControls(
    BuildContext context,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg, {
    bool compact = false,
  }) {
    final l10n = l10nOf(context);
    final skipSize = compact ? 28.0 : 34.0;
    const btnConstraints = BoxConstraints(minWidth: 48, minHeight: 48);
    return LayoutBuilder(
      builder: (context, constraints) {
        final row = Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () =>
                  _showSpeedSheet(context, handler, playback.speed),
              style: TextButton.styleFrom(
                foregroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: Text(
                '${playback.speed.toStringAsFixed(playback.speed % 1 == 0 ? 1 : 2)}x',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            IconButton(
              constraints: btnConstraints,
              icon: Icon(Icons.replay_10_rounded, size: skipSize, color: fg),
              tooltip: l10n.playerBack10Seconds,
              onPressed: () => _backTenSeconds(handler),
            ),
            _PlayPauseButton(
              isPlaying: playback.isPlaying,
              isBuffering: playback.isBuffering,
              onTap: playback.isPlaying ? handler.pause : handler.play,
              size: compact ? 50 : 68,
            ),
            IconButton(
              constraints: btnConstraints,
              icon: Icon(Icons.forward_30_rounded, size: skipSize, color: fg),
              tooltip: l10n.playerForward30Seconds,
              onPressed: () => _forwardThirtySeconds(handler),
            ),
            IconButton(
              constraints: btnConstraints,
              icon: Icon(
                playback.hasSleepTimer
                    ? Icons.bedtime_rounded
                    : Icons.bedtime_outlined,
                size: compact ? 22 : 26,
                color: playback.hasSleepTimer ? accent : fg,
              ),
              tooltip: l10n.playerSleepTimer,
              onPressed: () => showSleepTimerSheet(context, handler, playback),
            ),
          ],
        );
        if (!constraints.hasBoundedWidth) return row;
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: row,
          ),
        );
      },
    );
  }

  void _showSpeedSheet(
    BuildContext context,
    AppAudioHandler handler,
    double currentSpeed,
  ) {
    const presets = [1.0, 1.25, 1.5, 1.75, 2.0];
    var speed = currentSpeed.clamp(0.5, 3.0);
    String formatSpeed(double v) {
      final s = v.toStringAsFixed(2);
      if (s.endsWith('0')) return v.toStringAsFixed(1);
      return s;
    }

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        constraints: modalSheetConstraints(context),
        backgroundColor: AppTheme.scrimDark,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) {
          final textScale = MediaQuery.textScalerOf(ctx)
              .scale(1.0)
              .clamp(1.0, 2.5);
          return StatefulBuilder(
            builder: (ctx, setModalState) {
              final accent = Theme.of(ctx).colorScheme.primary;
              final fraction = ((speed - 0.5) / 2.5).clamp(0.0, 1.0);
              return MediaQuery.removePadding(
                context: ctx,
                removeLeft: true,
                removeRight: true,
                child: SafeArea(
                  top: false,
                  left: false,
                  right: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppTheme.mediaOverlayHandle,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10nOf(ctx).playerPlaybackSpeed,
                          style: const TextStyle(
                            color: AppTheme.mediaOverlayFg,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 22),
                        LayoutBuilder(
                          builder: (_, constraints) {
                            const labelWidth = 88.0;
                            const sidePad = 14.0;
                            final trackWidth =
                                (constraints.maxWidth - sidePad * 2).clamp(
                                  1.0,
                                  9999.0,
                                );
                            final targetCenter =
                                sidePad + trackWidth * fraction;
                            final left = (targetCenter - labelWidth / 2).clamp(
                              0.0,
                              (constraints.maxWidth - labelWidth).clamp(
                                0.0,
                                9999.0,
                              ),
                            );
                            return SizedBox(
                              height: 36.0 * textScale,
                              width: double.infinity,
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: left,
                                    width: labelWidth,
                                    child: Text(
                                      formatSpeed(speed),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppTheme.mediaOverlayFg,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800,
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        SliderTheme(
                          data: SliderTheme.of(ctx).copyWith(
                            activeTrackColor: accent,
                            inactiveTrackColor: AppTheme.mediaOverlayTrack,
                            thumbColor: AppTheme.mediaOverlayFg,
                            overlayColor: accent.withValues(alpha: 0.2),
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 8,
                            ),
                          ),
                          child: Slider(
                            value: ((speed.clamp(0.5, 3.0) * 4).round() / 4.0)
                                .clamp(0.5, 3.0),
                            min: 0.5,
                            max: 3.0,
                            divisions: 10,
                            onChanged: (v) {
                              final rounded = (v * 4).round() / 4.0;
                              setModalState(() => speed = rounded);
                              unawaited(handler.setPlaybackSpeed(rounded));
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            for (var i = 0; i < presets.length; i++) ...[
                              if (i > 0) const SizedBox(width: 10),
                              Expanded(
                                child: Semantics(
                                  button: true,
                                  label: l10nOf(ctx).playerSpeedPresetSemantics(
                                    formatSpeed(presets[i]),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () {
                                      setModalState(() => speed = presets[i]);
                                      unawaited(
                                        handler.setPlaybackSpeed(presets[i]),
                                      );
                                    },
                                    child: Container(
                                      constraints: const BoxConstraints(
                                        minHeight: 48,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: (speed - presets[i]).abs() < 0.01
                                            ? accent.withValues(alpha: 0.22)
                                            : AppTheme.scrimDarkElevated,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color:
                                              (speed - presets[i]).abs() < 0.01
                                              ? accent
                                              : AppTheme.mediaOverlaySurface,
                                        ),
                                      ),
                                      child: Text(
                                        formatSpeed(presets[i]),
                                        style: TextStyle(
                                          color:
                                              (speed - presets[i]).abs() < 0.01
                                              ? accent
                                              : AppTheme.mediaOverlayFg,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({
    required this.isPlaying,
    required this.isBuffering,
    required this.onTap,
    this.size = 68,
  });

  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: isPlaying ? l10n.commonPause : l10n.commonPlay,
      child: Material(
        color: scheme.onSurface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: isBuffering
                  ? SizedBox(
                      width: size * 0.38,
                      height: size * 0.38,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: scheme.surface,
                      ),
                    )
                  : Icon(
                      isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: scheme.surface,
                      size: size * 0.56,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
