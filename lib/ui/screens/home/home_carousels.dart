part of '../home_screen.dart';

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (onTap != null) ...[
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 22,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: onTap == null
          ? row
          : Semantics(
              button: true,
              label: title,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onTap,
                child: row,
              ),
            ),
    );
  }
}

class _ContinueItem {
  const _ContinueItem({
    required this.title,
    required this.subtitle,
    required this.artworkUrl,
    required this.kind,
    required this.progress,
    required this.onTap,
    this.onLongPress,
  });

  final String title;
  final String subtitle;
  final String? artworkUrl;
  final MediaKind kind;
  final double? progress;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
}

class _ContinueListeningRow extends StatelessWidget {
  const _ContinueListeningRow({required this.items});

  final List<_ContinueItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = AdaptiveLayout.shelfItemWidth(constraints.maxWidth);
        return SizedBox(
          height: w,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final item = items[i];
              return Semantics(
                button: true,
                label: '${item.title}, ${item.subtitle}',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: item.onTap,
                  onLongPress: item.onLongPress,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: w,
                      height: w,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ArtworkImage(
                            url: item.artworkUrl,
                            size: w,
                            radius: 0,
                            kind: item.kind,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0.15, 0.52, 1.0],
                                colors: [
                                  AppTheme.transparent,
                                  AppTheme.scrimGradientMid,
                                  AppTheme.scrimGradientStrong,
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 6,
                            right: 6,
                            bottom: item.progress != null ? 8 : 6,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.mediaOverlayFg,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                    height: 1.15,
                                    shadows: [
                                      Shadow(
                                        color: AppTheme.scrimDark87,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  item.subtitle,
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
                          if (item.progress case final progress?)
                            ArtworkProgressOverlay(progress: progress),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _QuickLaunchCard extends ConsumerWidget {
  const _QuickLaunchCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final liquidGlass = watchLiquidGlassUi(ref);

    if (liquidGlass) {
      return Semantics(
        button: true,
        label: label,
        child: LiquidGlassCard(
          enabled: true,
          radius: 14,
          tintColor: scheme.primary,
          tintOpacity: 0.14,
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Row(
              children: [
                LiquidGlassSurface(
                  radius: 18,
                  variant: LiquidGlassVariant.clear,
                  enableBlur: false,
                  enableShadow: false,
                  tintColor: scheme.primary,
                  tintOpacity: 0.26,
                  borderColor: scheme.primary.withValues(alpha: 0.45),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      icon,
                      size: 20,
                      color: isDark ? Colors.white : scheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: scheme.primaryContainer,
                    child: Icon(
                      icon,
                      size: 20,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewReleasesSection extends ConsumerWidget {
  const _NewReleasesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    return ref
        .watch(newReleasesProvider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (releases) {
            if (releases.isEmpty) return const SizedBox.shrink();
            final w = _shelfItemWidth(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionTitle(l10nOf(context).homeNewReleases),
                SizedBox(
                  height: w + 54 * textScale,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: releases.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final item = releases[i];
                      final album = item.album;
                      return Semantics(
                        button: true,
                        label: l10nOf(context)
                            .mediaTitleByCreator(album.title, album.artist),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            unawaited(
                              Navigator.push(
                                context,
                                buildZoomFadeRoute(
                                  AlbumDetailScreen(album: album),
                                ),
                              ),
                            );
                          },
                          onLongPress: () {
                            unawaited(
                              showMediaContextMenu(
                                context,
                                ref,
                                MediaMenuTarget.album(album),
                              ),
                            );
                          },
                          child: SizedBox(
                            width: w,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GrayscaleIf(
                                  enabled: album.isUnowned,
                                  child: ArtworkImage(
                                    url: album.artworkUrl,
                                    size: w,
                                    radius: 10,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  album.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  [
                                    if (item.releaseTypeLabel == 'Single' ||
                                        item.releaseTypeLabel == 'EP')
                                      item.releaseTypeLabel!,
                                    album.artist,
                                  ].join(' • '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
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
}

class _SquareAlbumCarousel extends ConsumerWidget {
  const _SquareAlbumCarousel({required this.albums});

  final List<AlbumItem> albums;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = _shelfItemWidth(context);
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    return SizedBox(
      height: w + 54 * textScale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final album = albums[i];
          final heroTag = 'home_sq_${album.id}';
          return Semantics(
            button: true,
            label: l10nOf(context)
                .mediaTitleByCreator(album.title, album.artist),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                unawaited(
                  Navigator.push(
                    context,
                    buildZoomFadeRoute(
                      AlbumDetailScreen(album: album, heroTag: heroTag),
                    ),
                  ),
                );
              },
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.album(album),
                  ),
                );
              },
              child: SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: heroTag,
                      child: ArtworkImage(
                        url: album.artworkUrl,
                        size: w,
                        radius: 10,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      album.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      album.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BookRectCarousel extends ConsumerWidget {
  const _BookRectCarousel({required this.books, this.showProgress = false});

  final List<AlbumItem> books;
  final bool showProgress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final w = _shelfItemWidth(context, isBook: true);
    final h = w * 1.48;
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    return SizedBox(
      height: h + 54 * textScale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: books.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final book = books[i];
          final heroTag = 'home_book_${book.id}';
          final prog = (showProgress && book.duration.inMilliseconds > 0)
              ? (book.resumePosition.inMilliseconds /
                        book.duration.inMilliseconds)
                    .clamp(0.0, 1.0)
              : 0.0;
          return Semantics(
            button: true,
            label: l10nOf(context).mediaTitleByCreator(book.title, book.artist),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                unawaited(
                  Navigator.push(
                    context,
                    buildZoomFadeRoute(
                      AlbumDetailScreen(album: book, heroTag: heroTag),
                    ),
                  ),
                );
              },
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.album(book),
                  ),
                );
              },
              child: SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: heroTag,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: w,
                          height: h,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ArtworkImage(
                                url: book.artworkUrl,
                                size: w,
                                height: h,
                                radius: 0,
                                kind: MediaKind.audiobook,
                              ),
                              if (showProgress && prog > 0)
                                ArtworkProgressOverlay(progress: prog),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      book.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PodcastShowsCarousel extends ConsumerWidget {
  const _PodcastShowsCarousel({
    required this.shows,
    required this.inboxEpisodes,
  });

  final List<PodcastShow> shows;
  final List<AudioTrack> inboxEpisodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final liquidGlass = watchLiquidGlassUi(ref);
    final w = _shelfItemWidth(context);
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    final counts = <String, int>{};
    for (final ep in inboxEpisodes) {
      final k = ep.artist.trim().toLowerCase();
      if (k.isNotEmpty) counts[k] = (counts[k] ?? 0) + 1;
    }

    return SizedBox(
      height: w + 54 * textScale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: shows.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final show = shows[i];
          final unread = counts[show.title.trim().toLowerCase()] ?? 0;
          return Semantics(
            button: true,
            label: l10nOf(context).mediaTitleByCreator(show.title, show.author),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                unawaited(
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PodcastDetailScreen(show: show),
                    ),
                  ),
                );
              },
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.podcastShow(show),
                  ),
                );
              },
              child: SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        ArtworkImage(
                          url: show.artworkUrl,
                          size: w,
                          radius: 10,
                          kind: MediaKind.podcast,
                        ),
                        if (unread > 0)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: liquidGlass
                                ? LiquidGlassSurface(
                                    radius: 10,
                                    enableBlur: false,
                                    tintColor: scheme.primary,
                                    tintOpacity: 0.42,
                                    borderColor: scheme.primary.withValues(
                                      alpha: 0.55,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      '$unread',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white
                                            : scheme.primary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                : Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.primary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '$unread',
                                      style: TextStyle(
                                        color: scheme.onPrimary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      show.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      show.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
