part of '../home_screen.dart';

class _TrackPagerGrid extends ConsumerStatefulWidget {
  const _TrackPagerGrid({required this.tracks, this.isPodcastInbox = false});

  final List<AudioTrack> tracks;
  final bool isPodcastInbox;

  @override
  ConsumerState<_TrackPagerGrid> createState() => _TrackPagerGridState();
}

class _TrackPagerGridState extends ConsumerState<_TrackPagerGrid> {
  PageController? _controller;
  double _lastFraction = 0.94;

  double _targetFraction(AdaptiveLayout layout) {
    if (layout.isLandscape) return 0.45;
    if (layout.isWidePortrait) return 0.62;
    return 0.94;
  }

  PageController _ensureController(double fraction) {
    if (_controller == null || (_lastFraction - fraction).abs() > 0.01) {
      final oldPage = _controller?.hasClients == true
          ? (_controller!.page?.round() ?? 0)
          : 0;
      _controller?.dispose();
      _lastFraction = fraction;
      _controller = PageController(
        initialPage: oldPage,
        viewportFraction: fraction,
      );
    }
    return _controller!;
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const rowsPerPage = 3;
    final tracks = widget.tracks;
    final isPodcastInbox = widget.isPodcastInbox;
    final liquidGlass = watchLiquidGlassUi(ref);
    final currentId = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id),
    );
    final scheme = Theme.of(context).colorScheme;
    final pageCount = (tracks.length / rowsPerPage).ceil();
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    final rowHeight = 69.0 + 30.0 * (textScale - 1.0);
    final controller = _ensureController(
      _targetFraction(AdaptiveLayout.of(context)),
    );
    return SizedBox(
      height: rowsPerPage * rowHeight,
      child: PageView.builder(
        controller: controller,
        padEnds: false,
        itemCount: pageCount,
        itemBuilder: (context, pageIndex) {
          final start = pageIndex * rowsPerPage;
          final end = (start + rowsPerPage).clamp(0, tracks.length);
          final slice = tracks.sublist(start, end);
          return Padding(
            padding: const EdgeInsets.only(left: 16, right: 6),
            child: Column(
              children: [
                for (var i = 0; i < slice.length; i++)
                  SizedBox(
                    height: rowHeight,
                    child: Center(
                      child: Builder(
                        builder: (context) {
                          final isCurrent =
                              liquidGlass && slice[i].id == currentId;
                          final tile = ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            leading: ArtworkImage(
                              url: slice[i].artworkUrl,
                              size: 48,
                              kind: slice[i].kind,
                            ),
                            title: Text(
                              slice[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: isCurrent ? scheme.primary : null,
                              ),
                            ),
                            subtitle: Text(
                              slice[i].artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: LiquidGlassIconButton(
                              enabled: liquidGlass,
                              visualSize: 36,
                              iconSize: 18,
                              tooltip: l10nOf(context).commonMoreOptions,
                              icon: Icons.more_vert_rounded,
                              onPressed: () => showTrackOptionsSheet(
                                context,
                                ref,
                                slice[i],
                                isPodcastInbox: isPodcastInbox,
                              ),
                            ),
                            onTap: () {
                              final tapped = slice[i];
                              if (!isPodcastInbox &&
                                  tapped.kind == MediaKind.music &&
                                  !ref.read(settingsProvider).offlineMode) {
                                unawaited(playTrackWithRadio(ref, tapped));
                              } else {
                                unawaited(
                                  ref
                                      .read(audioHandlerProvider)
                                      .playQueue(
                                        tracks,
                                        initialIndex: start + i,
                                      ),
                                );
                              }
                            },
                          );
                          if (!isCurrent) return tile;
                          return LiquidGlassSurface(
                            radius: 12,
                            variant: LiquidGlassVariant.clear,
                            enableBlur: false,
                            enableShadow: false,
                            tintColor: scheme.primary,
                            tintOpacity: 0.16,
                            borderColor: scheme.primary.withValues(alpha: 0.35),
                            child: tile,
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
