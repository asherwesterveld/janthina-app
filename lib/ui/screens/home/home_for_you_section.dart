part of '../home_screen.dart';

class _ForYouTileData {
  const _ForYouTileData({
    required this.title,
    this.badge,
    this.subtitle,
    required this.onTap,
    this.onLongPress,
    this.key,
    this.artworkUrl,
    this.previewUrls = const [],
    this.accent,
    this.icon,
    this.circular = false,
  });

  final String title;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? badge;
  final String? subtitle;
  final Key? key;
  final String? artworkUrl;
  final List<String> previewUrls;
  final Color? accent;
  final IconData? icon;
  final bool circular;
}

class _ForYouGridSection extends ConsumerWidget {
  const _ForYouGridSection({
    required this.quickPicks,
    this.mood,
    this.moodLabel,
    this.offline = false,
    this.showHeading = false,
  });

  static final Set<String> _loggedImpressions = {};
  static final Expando<String> _lastWidgetSyncSig = Expando<String>();

  final String? mood;
  final String? moodLabel;
  final bool offline;
  final bool showHeading;

  final List<AudioTrack> quickPicks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = watchLiquidGlassUi(ref);
    final speedDial = ref.watch(speedDialProvider(mood));
    SpeedDialResponse? response = speedDial.isReloading
        ? null
        : speedDial.value;
    if (response == null &&
        speedDial.isLoading &&
        !speedDial.isReloading &&
        !offline &&
        ref.read(speedDialRefreshEpochProvider) == 0) {
      final settings = ref.read(settingsProvider);
      final season = ref.read(recommendationSeasonProvider);
      final options =
          '${settings.kidsSpeedDialQuota}:${season.window}:${season.active}';
      final cached = ref
          .read(appStorageProvider)
          .loadCachedSpeedDial(mood, options);
      if (cached != null) {
        try {
          response = SpeedDialResponse.fromJson(cached);
        } catch (e) {
          AppLogger.instance.log(
            'Cached SpeedDial decode failed: $e',
            level: 'D',
          );
        }
      }
    }
    final pinned = mood == null && !offline
        ? ref.watch(pinnedItemsProvider)
        : const <PinnedItem>[];
    final legacy =
        !offline && mood == null && !speedDial.isLoading && response == null;
    final hasSmartMixes =
        legacy &&
        ref.watch(
              pluginCapabilitiesProvider.select(
                (c) => c.value?.features.smartMixes,
              ),
            ) ==
            true;
    final mixCards = hasSmartMixes
        ? (ref.watch(mixCatalogProvider).value ?? const <MixCardItem>[])
        : const <MixCardItem>[];

    final tiles = <_ForYouTileData>[];

    for (final p in pinned) {
      tiles.add(
        _ForYouTileData(
          title: p.title,
          artworkUrl: p.artworkUrl,
          circular: p.kind == PinnedItemKind.artist,
          icon: Icons.push_pin_rounded,
          onTap: () => unawaited(_openPinned(context, ref, p)),
          onLongPress: () => unawaited(_openPinnedMenu(context, ref, p)),
        ),
      );
    }

    if (response != null && response.activeMood == mood) {
      if (!offline) {
        final newIds = response.tiles
            .map((t) => t.id)
            .where(_ForYouGridSection._loggedImpressions.add)
            .toList();
        if (newIds.isNotEmpty) {
          final storage = ref.read(appStorageProvider);
          unawaited(
            Future<void>.microtask(() async {
              for (final id in newIds) {
                await storage.queueTelemetryEvent(
                  eventType: 'speed_dial_impression',
                  itemId: id,
                );
              }
            }),
          );
        }
      }
      final pinnedSongIds = pinned
          .where((p) => p.kind == PinnedItemKind.song)
          .map((p) => _dialTrackId(p.id))
          .toSet();
      final artwork = ref.watch(jellyfinClientProvider).artworkUrl;
      if (mood == null && !offline) {
        final widgetSync = ref.read(widgetSyncServiceProvider);
        if (widgetSync != null) {
          final widgetTiles = <Map<String, dynamic>>[];
          final sigBuf = StringBuffer();
          for (final p in pinned) {
            if (p.kind != PinnedItemKind.song) continue;
            final art = p.artworkUrl ?? '';
            if (art.isEmpty) continue;
            final itemId = _dialTrackId(p.id);
            widgetTiles.add({
              'id': 'pin_${p.id}',
              'title': p.title,
              'artworkUrl': art,
              'kind': 'song',
              'itemId': itemId,
            });
            sigBuf
              ..write('pin_')
              ..write(p.id)
              ..write('|')
              ..write(p.title)
              ..write('|')
              ..write(art)
              ..write('\n');
          }
          for (final t in response.tiles) {
            if (t.id.isEmpty || t.title.isEmpty) continue;
            final isMix = t.isMix && (t.mixId?.isNotEmpty ?? false);
            final isSong =
                !t.isMix && t.tileType == 'song' && t.trackIds.isNotEmpty;
            if (!isMix && !isSong) continue;
            if (isSong && pinnedSongIds.contains(_dialTrackId(t.trackIds.first))) {
              continue;
            }
            final primaryArt = artwork(t.artworkItemId);
            final previewUrls = t.previewArtworkIds
                .map((id) => artwork(id))
                .whereType<String>()
                .where((u) => u.isNotEmpty)
                .take(4)
                .toList();
            final fallbackArt =
                (primaryArt == null || primaryArt.isEmpty) &&
                    previewUrls.isNotEmpty
                ? previewUrls.first
                : null;
            final resolvedArt = primaryArt?.isNotEmpty == true
                ? primaryArt!
                : (fallbackArt ?? '');
            if (resolvedArt.isEmpty) continue;
            final kind = isMix ? 'mix' : 'song';
            final itemId = isMix ? t.mixId! : t.trackIds.first;
            widgetTiles.add({
              'id': t.id,
              'title': t.title,
              'artworkUrl': resolvedArt,
              if (isMix && previewUrls.isNotEmpty)
                'previewArtworkUrls': previewUrls,
              'kind': kind,
              'itemId': itemId,
            });
            sigBuf
              ..write(t.id)
              ..write('|')
              ..write(t.title)
              ..write('|')
              ..write(resolvedArt)
              ..write('|')
              ..write(previewUrls.join(','))
              ..write('|')
              ..write(kind)
              ..write('|')
              ..write(itemId)
              ..write('\n');
            if (widgetTiles.length >= 45) break;
          }
          final sig = sigBuf.toString();
          if (_ForYouGridSection._lastWidgetSyncSig[widgetSync] != sig) {
            _ForYouGridSection._lastWidgetSyncSig[widgetSync] = sig;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              widgetSync.updateForYouTiles(widgetTiles);
            });
          }
        }
      }
      final downloads = offline
          ? {
              for (final item in ref.watch(downloadsProvider).items.values)
                if (item.kind == MediaKind.music)
                  _dialTrackId(item.trackId): item,
            }
          : null;
      final excluded = offline
          ? ref.watch(excludedRecommendationsProvider).map(_dialTrackId).toSet()
          : const <String>{};
      for (final tile in response.tiles) {
        if (tile.id.isEmpty || tile.title.isEmpty) continue;
        if (mood == 'kids' && tile.lane != 'kids') continue;
        if (tile.isMix && (tile.mixId == null || tile.mixId!.isEmpty)) continue;
        if (!tile.isMix && (tile.tileType != 'song' || tile.trackIds.isEmpty)) {
          continue;
        }
        if (!tile.isMix &&
            pinnedSongIds.contains(_dialTrackId(tile.trackIds.first))) {
          continue;
        }

        List<AudioTrack> offlineTracks() => [
          for (final id in tile.trackIds.map(_dialTrackId).toSet())
            if (downloads?[id] case final item?)
              if (!excluded.contains(id) &&
                  !excluded.contains(_dialTrackId(item.albumId ?? '')) &&
                  !excluded.contains(_dialTrackId(item.artistId ?? '')) &&
                  item.localPath.isNotEmpty &&
                  File(item.localPath).existsSync())
                item.toAudioTrack(),
        ];
        const minimum = 1;
        final downloadedCount = offline ? offlineTracks().length : 0;
        if (offline && downloadedCount < minimum) continue;

        tiles.add(
          _ForYouTileData(
            key: ValueKey('speed-dial-${tile.id}'),
            title: tile.title,
            artworkUrl: artwork(tile.artworkItemId),
            previewUrls: tile.previewArtworkIds
                .map((id) => artwork(id))
                .whereType<String>()
                .toList(),
            icon: tile.isMix ? Icons.graphic_eq_rounded : null,
            badge: tile.isMix ? tile.badge?.trim() : null,
            subtitle: !tile.isMix
                ? null
                : offline
                ? l10n.homeDownloadedCount(downloadedCount)
                : tile.subtitle.trim().replaceFirst(
                    RegExp(r'^featuring\s+', caseSensitive: false),
                    '',
                  ),
            onLongPress: tile.isMix
                ? () {
                    unawaited(
                      showMediaContextMenu(
                        context,
                        ref,
                        MediaMenuTarget.autoMix(
                          route: (id: tile.mixId!, recommendation: true),
                          title: tile.title,
                          subtitle: tile.subtitle,
                          artworkUrl: artwork(tile.artworkItemId),
                        ),
                      ),
                    );
                  }
                : () {
                    final rawId = _dialTrackId(tile.trackIds.first);
                    final dlTrack = downloads?[rawId]?.toAudioTrack();
                    final songs =
                        ref.read(songsProvider).value ?? const <AudioTrack>[];
                    final libTrack = songs
                        .where((s) => s.id == rawId)
                        .firstOrNull;
                    final track =
                        dlTrack ??
                        libTrack ??
                        AudioTrack(
                          id: rawId,
                          title: tile.title,
                          artist: tile.subtitle.trim().replaceFirst(
                            RegExp(r'^featuring\s+', caseSensitive: false),
                            '',
                          ),
                          artworkUrl: artwork(tile.artworkItemId),
                          kind: MediaKind.music,
                        );
                    showTrackOptionsSheet(context, ref, track);
                  },
            onTap: () {
              unawaited(() async {
                if (offline && tile.isMix) {
                  final tracks = offlineTracks();
                  if (tracks.length < minimum) {
                    showAppToast(context, ref, l10n.homeNotEnoughDownloaded);
                    return;
                  }
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SmartMixScreen(
                        mixType: tile.mixId!,
                        recommendation: true,
                        title: tile.title,
                        subtitle: tile.subtitle,
                        accentColor: scheme.primary,
                        offlineTracks: tracks,
                      ),
                    ),
                  );
                } else if (offline) {
                  final tracks = offlineTracks();
                  if (tracks.length < minimum) {
                    showAppToast(context, ref, l10n.homeNotEnoughDownloaded);
                    return;
                  }
                  await ref
                      .read(audioHandlerProvider)
                      .playQueue(tracks, suppressAutoplayPrefetch: true);
                } else if (tile.isMix) {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SmartMixScreen(
                        mixType: tile.mixId!,
                        recommendation: true,
                        title: tile.title,
                        subtitle: tile.subtitle,
                        accentColor: scheme.primary,
                      ),
                    ),
                  );
                } else {
                  await _playRecommendationSong(context, ref, tile);
                }
              }());
            },
          ),
        );
      }
    }

    final season = ref.watch(recommendationSeasonProvider);
    for (final card in mixCards) {
      if (isChristmasMix(card.id) && !season.active) continue;
      final displayTitle =
          (card.id == 'supermix' &&
              card.title.toLowerCase().contains('supermix'))
          ? l10n.homeMyMix
          : card.title;
      final accent = _parseHexColor(card.accentHex, scheme.primary);
      final icon = switch (card.id) {
        'christmas' => Icons.ac_unit_rounded,
        'supermix' => Icons.auto_awesome_rounded,
        'on-repeat' => Icons.repeat_rounded,
        'explore' => Icons.travel_explore_rounded,
        'forgotten-favorites' => Icons.history_rounded,
        _ => Icons.graphic_eq_rounded,
      };
      tiles.add(
        _ForYouTileData(
          title: displayTitle,
          artworkUrl: card.artworkUrl,
          previewUrls: card.previewArtworkUrls,
          accent: accent,
          icon: icon,
          onLongPress: () {
            unawaited(
              showMediaContextMenu(
                context,
                ref,
                MediaMenuTarget.autoMix(
                  route: (id: card.endpoint, recommendation: false),
                  title: displayTitle,
                  subtitle: card.subtitle,
                  artworkUrl: card.artworkUrl,
                ),
              ),
            );
          },
          onTap: () {
            unawaited(
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => SmartMixScreen(
                    mixType: card.endpoint,
                    title: displayTitle,
                    subtitle: card.subtitle,
                    accentColor: accent,
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    for (final t in legacy ? quickPicks : const <AudioTrack>[]) {
      tiles.add(
        _ForYouTileData(
          title: t.title,
          artworkUrl: t.artworkUrl,
          onTap: () => unawaited(playTrackWithRadio(ref, t)),
          onLongPress: () => showTrackOptionsSheet(context, ref, t),
        ),
      );
    }

    final label = moodLabel ?? l10n.homeForYou;
    if (speedDial.isLoading && response == null && tiles.isEmpty) {
      const gap = 8.0;
      const hPad = 16.0;
      final layout = AdaptiveLayout.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showHeading) _SectionTitle(l10n.homeForYou),
          LayoutBuilder(
            builder: (context, constraints) {
              final spec = AdaptiveLayout.speedDialLayout(
                constraints.maxWidth,
                layout,
              );
              if (spec.singleRowScroll) {
                return SizedBox(
                  height: spec.tileSize,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: hPad),
                    itemCount: 8,
                    separatorBuilder: (_, _) => const SizedBox(width: gap),
                    itemBuilder: (_, _) => liquidGlass
                        ? LiquidGlassCard(
                            enabled: true,
                            enableBlur: false,
                            radius: 10,
                            child: SizedBox(
                              width: spec.tileSize,
                              height: spec.tileSize,
                            ),
                          )
                        : Container(
                            width: spec.tileSize,
                            height: spec.tileSize,
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: hPad),
                child: Column(
                  children: [
                    for (var r = 0; r < spec.rows; r++) ...[
                      if (r > 0) const SizedBox(height: gap),
                      Row(
                        children: [
                          for (var c = 0; c < spec.columns; c++) ...[
                            if (c > 0) const SizedBox(width: gap),
                            if (liquidGlass)
                              LiquidGlassCard(
                                enabled: true,
                                enableBlur: false,
                                radius: 10,
                                child: SizedBox(
                                  width: spec.tileSize,
                                  height: spec.tileSize,
                                ),
                              )
                            else
                              Container(
                                width: spec.tileSize,
                                height: spec.tileSize,
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      );
    }
    final message = speedDial.isLoading && response == null
        ? l10n.homeLoadingRecommendations
        : offline && tiles.isEmpty
        ? l10n.homeNoDownloadedRecs(label)
        : !offline && mood != null && response == null
        ? l10n.homeRecsUnavailable(label)
        : tiles.isEmpty
        ? l10n.homeNoRecsFor(label)
        : null;
    final status = message == null
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(message),
          );
    if (tiles.isEmpty) return status ?? const SizedBox.shrink();

    final cappedTiles = tiles.length > 45 ? tiles.sublist(0, 45) : tiles;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeading)
          _SectionTitle(legacy ? l10n.homeLegacyPicks : l10n.homeForYou)
        else if (legacy)
          _SectionTitle(l10n.homeLegacyPicks),
        ?status,
        _PaginatedForYouGrid(
          key: ValueKey('for_you_pager_${mood ?? 'all'}'),
          tiles: cappedTiles,
        ),
      ],
    );
  }

  static String _dialTrackId(String id) => id.replaceAll('-', '').toLowerCase();

  Future<void> _playRecommendationSong(
    BuildContext context,
    WidgetRef ref,
    SpeedDialTile tile,
  ) async {
    final id = tile.trackIds.first;
    final tracks = await ref.read(jellyfinClientProvider).getTracksByIds([id]);
    if (!context.mounted || ref.read(settingsProvider).offlineMode) return;
    final track = tracks
        .where(
          (track) =>
              _dialTrackId(track.id) == _dialTrackId(id) &&
              track.kind == MediaKind.music,
        )
        .firstOrNull;
    if (track == null) {
      showAppToast(
        context,
        ref,
        l10nOf(context).homeCouldNotLoadTrack(tile.title),
      );
      return;
    }
    await ref.read(audioHandlerProvider).playQueue([track]);
  }

  Future<void> _openPinned(
    BuildContext context,
    WidgetRef ref,
    PinnedItem item,
  ) async {
    switch (item.kind) {
      case PinnedItemKind.song:
        final songs = ref.read(songsProvider).value ?? const <AudioTrack>[];
        final match = songs.where((t) => t.id == item.id).firstOrNull;
        final track =
            match ??
            AudioTrack(
              id: item.id,
              title: item.title,
              artist: item.subtitle,
              albumId: item.albumId,
              artistId: item.artistId,
              artworkUrl: item.artworkUrl,
              kind: MediaKind.music,
            );
        await playTrackWithRadio(ref, track);
      case PinnedItemKind.album:
        if (!context.mounted) return;
        await Navigator.push(
          context,
          buildZoomFadeRoute(
            AlbumDetailScreen(
              album: AlbumItem(
                id: item.id,
                title: item.title,
                artist: item.subtitle,
                artistId: item.artistId,
                artworkUrl: item.artworkUrl,
              ),
            ),
          ),
        );
      case PinnedItemKind.artist:
        if (!context.mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ArtistDetailScreen(
              artist: ArtistItem(
                id: item.id,
                name: item.title,
                artworkUrl: item.artworkUrl,
              ),
            ),
          ),
        );
      case PinnedItemKind.playlist:
        if (!context.mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PlaylistDetailScreen(
              playlist: PlaylistItem(
                id: item.id,
                name: item.title,
                artworkUrl: item.artworkUrl,
              ),
            ),
          ),
        );
      case PinnedItemKind.podcast:
        final shows = ref.read(podcastsProvider);
        final show = shows
            .where((s) => s.feedUrl == (item.feedUrl ?? item.id))
            .firstOrNull;
        if (show == null || !context.mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PodcastDetailScreen(show: show),
          ),
        );
    }
  }

  Future<void> _openPinnedMenu(
    BuildContext context,
    WidgetRef ref,
    PinnedItem item,
  ) async {
    switch (item.kind) {
      case PinnedItemKind.song:
        final songs = ref.read(songsProvider).value ?? const <AudioTrack>[];
        final match = songs.where((t) => t.id == item.id).firstOrNull;
        final track =
            match ??
            AudioTrack(
              id: item.id,
              title: item.title,
              artist: item.subtitle,
              albumId: item.albumId,
              artistId: item.artistId,
              artworkUrl: item.artworkUrl,
              kind: MediaKind.music,
            );
        showTrackOptionsSheet(context, ref, track);
      case PinnedItemKind.album:
        await showMediaContextMenu(
          context,
          ref,
          MediaMenuTarget.album(
            AlbumItem(
              id: item.id,
              title: item.title,
              artist: item.subtitle,
              artistId: item.artistId,
              artworkUrl: item.artworkUrl,
            ),
          ),
        );
      case PinnedItemKind.artist:
        await showMediaContextMenu(
          context,
          ref,
          MediaMenuTarget.artist(
            ArtistItem(
              id: item.id,
              name: item.title,
              artworkUrl: item.artworkUrl,
            ),
          ),
        );
      case PinnedItemKind.playlist:
        await showMediaContextMenu(
          context,
          ref,
          MediaMenuTarget.playlist(
            PlaylistItem(
              id: item.id,
              name: item.title,
              artworkUrl: item.artworkUrl,
            ),
          ),
        );
      case PinnedItemKind.podcast:
        final shows = ref.read(podcastsProvider);
        final show = shows
            .where((s) => s.feedUrl == (item.feedUrl ?? item.id))
            .firstOrNull;
        if (show != null) {
          await showMediaContextMenu(
            context,
            ref,
            MediaMenuTarget.podcastShow(show),
          );
        } else {
          await ref.read(pinnedItemsProvider.notifier).togglePin(item);
          if (context.mounted) {
            showAppToast(
              context,
              ref,
              l10nOf(context).homeUnpinnedToast(item.title),
            );
          }
        }
    }
  }
}

class _PaginatedForYouGrid extends StatefulWidget {
  const _PaginatedForYouGrid({super.key, required this.tiles});

  final List<_ForYouTileData> tiles;

  @override
  State<_PaginatedForYouGrid> createState() => _PaginatedForYouGridState();
}

class _PaginatedForYouGridState extends State<_PaginatedForYouGrid> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void didUpdateWidget(covariant _PaginatedForYouGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pageCount = (widget.tiles.length / 9).ceil().clamp(1, 5);
    if (_page >= pageCount) {
      _page = pageCount - 1;
      if (_controller.hasClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_controller.hasClients) _controller.jumpToPage(_page);
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = readLiquidGlassUiFromContext(context);
    final layout = AdaptiveLayout.of(context);
    const gap = 8.0;
    const hPad = 16.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final spec = AdaptiveLayout.speedDialLayout(
          constraints.maxWidth,
          layout,
        );
        if (spec.singleRowScroll) {
          return SizedBox(
            height: spec.tileSize,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: hPad),
              itemCount: widget.tiles.length,
              separatorBuilder: (_, _) => const SizedBox(width: gap),
              itemBuilder: (context, i) => _ForYouCell(
                key: widget.tiles[i].key,
                tile: widget.tiles[i],
                size: spec.tileSize,
              ),
            ),
          );
        }

        final perPage = spec.columns * spec.rows;
        final pageCount = (widget.tiles.length / perPage).ceil().clamp(1, 5);
        final gridHeight = spec.tileSize * spec.rows + gap * (spec.rows - 1);
        final currentPage = _page.clamp(0, pageCount - 1);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: gridHeight,
              child: PageView.builder(
                controller: _controller,
                itemCount: pageCount,
                onPageChanged: (idx) => setState(() => _page = idx),
                itemBuilder: (context, pageIdx) {
                  final start = pageIdx * perPage;
                  final end = (start + perPage).clamp(0, widget.tiles.length);
                  final pageTiles = widget.tiles.sublist(start, end);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: hPad),
                    child: Column(
                      children: [
                        for (var row = 0; row < spec.rows; row++) ...[
                          if (row > 0) const SizedBox(height: gap),
                          Row(
                            children: [
                              for (var col = 0; col < spec.columns; col++) ...[
                                if (col > 0) const SizedBox(width: gap),
                                if (row * spec.columns + col < pageTiles.length)
                                  _ForYouCell(
                                    key:
                                        pageTiles[row * spec.columns + col].key,
                                    tile: pageTiles[row * spec.columns + col],
                                    size: spec.tileSize,
                                  )
                                else
                                  SizedBox(
                                    width: spec.tileSize,
                                    height: spec.tileSize,
                                  ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            if (pageCount > 1)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Center(
                  heightFactor: 1.0,
                  child: liquidGlass
                      ? LiquidGlassSurface(
                          radius: 999,
                          variant: LiquidGlassVariant.clear,
                          enableBlur: false,
                          enableShadow: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < pageCount; i++)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  width: i == currentPage ? 16 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: i == currentPage
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant.withValues(
                                            alpha: 0.40,
                                          ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                            ],
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < pageCount; i++)
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                width: i == currentPage ? 16 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i == currentPage
                                      ? scheme.primary
                                      : scheme.outlineVariant,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                          ],
                        ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ForYouCell extends StatelessWidget {
  const _ForYouCell({super.key, required this.tile, required this.size});

  final _ForYouTileData tile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = readLiquidGlassUiFromContext(context);
    return Semantics(
      button: true,
      label: tile.title,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: tile.onTap,
        onLongPress: tile.onLongPress,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (tile.previewUrls.isNotEmpty || tile.accent != null)
                  _MixQuadPreview(
                    previewUrls: tile.previewUrls,
                    fallbackArtUrl: tile.artworkUrl,
                    accent: tile.accent ?? scheme.primary,
                    surfaceFallback: scheme.surfaceContainerHigh,
                  )
                else
                  ArtworkImage(url: tile.artworkUrl, size: size, radius: 0),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(0, 0.05),
                      end: Alignment.bottomCenter,
                      colors: [
                        AppTheme.transparent,
                        AppTheme.scrimGradientCard,
                      ],
                    ),
                  ),
                ),
                if (tile.icon != null)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: liquidGlass
                        ? Theme(
                            data: Theme.of(
                              context,
                            ).copyWith(brightness: Brightness.dark),
                            child: LiquidGlassSurface(
                              radius: 999,
                              variant: LiquidGlassVariant.clear,
                              enableBlur: false,
                              enableShadow: false,
                              tintColor: Colors.black,
                              tintOpacity: 0.62,
                              borderColor:
                                  tile.accent ??
                                  Colors.white.withValues(alpha: 0.35),
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                tile.icon,
                                size: 12,
                                color: AppTheme.mediaOverlayFg,
                              ),
                            ),
                          )
                        : Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppTheme.scrimDark54,
                              shape: BoxShape.circle,
                              border: tile.accent != null
                                  ? Border.all(color: tile.accent!)
                                  : null,
                            ),
                            child: Icon(
                              tile.icon,
                              size: 12,
                              color: AppTheme.mediaOverlayFg,
                            ),
                          ),
                  ),
                if (tile.badge?.isNotEmpty ?? false)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: liquidGlass
                        ? Theme(
                            data: Theme.of(
                              context,
                            ).copyWith(brightness: Brightness.dark),
                            child: LiquidGlassSurface(
                              radius: 999,
                              variant: LiquidGlassVariant.clear,
                              enableBlur: false,
                              enableShadow: false,
                              tintColor: Colors.black,
                              tintOpacity: 0.62,
                              borderColor: Colors.white.withValues(alpha: 0.32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Text(
                                tile.badge!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppTheme.mediaOverlayFg,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                        : DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppTheme.scrimDark87,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              child: Text(
                                tile.badge!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppTheme.mediaOverlayFg,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                  ),
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tile.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.mediaOverlayFg,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                          shadows: [
                            Shadow(color: AppTheme.scrimDark87, blurRadius: 4),
                          ],
                        ),
                      ),
                      if (tile.subtitle?.isNotEmpty ?? false)
                        Text(
                          tile.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.mediaOverlayFgMuted,
                            fontSize: 9.5,
                            height: 1.2,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color _parseHexColor(String hex, Color fallback) {
  final cleaned = hex.replaceFirst('#', '').trim();
  if (cleaned.length == 6) {
    final val = int.tryParse('FF$cleaned', radix: 16);
    if (val != null) return Color(val);
  } else if (cleaned.length == 8) {
    final val = int.tryParse(cleaned, radix: 16);
    if (val != null) return Color(val);
  }
  return fallback;
}

class _MixQuadPreview extends StatelessWidget {
  const _MixQuadPreview({
    required this.previewUrls,
    required this.fallbackArtUrl,
    required this.accent,
    required this.surfaceFallback,
  });

  final List<String> previewUrls;
  final String? fallbackArtUrl;
  final Color accent;
  final Color surfaceFallback;

  @override
  Widget build(BuildContext context) {
    final unique = <String>[];
    for (final u in previewUrls) {
      if (u.isNotEmpty && !unique.contains(u)) {
        unique.add(u);
      }
    }
    if (unique.length >= 2) {
      final tiles = [
        unique[0],
        unique[1],
        unique[unique.length > 2 ? 2 : 0],
        unique[unique.length > 3 ? 3 : 1],
      ];
      return Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: ArtworkImage(url: tiles[0], size: 81, radius: 0),
                ),
                Expanded(
                  child: ArtworkImage(url: tiles[1], size: 81, radius: 0),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: ArtworkImage(url: tiles[2], size: 81, radius: 0),
                ),
                Expanded(
                  child: ArtworkImage(url: tiles[3], size: 81, radius: 0),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final singleUrl = previewUrls.isNotEmpty
        ? previewUrls.first
        : fallbackArtUrl;
    if (singleUrl != null) {
      return ArtworkImage(url: singleUrl, size: 162, radius: 0);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withValues(alpha: 0.78), surfaceFallback],
        ),
      ),
    );
  }
}
