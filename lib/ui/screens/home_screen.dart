import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/cast_sheet.dart';
import '../widgets/external_links.dart';
import 'detail_screens.dart';
import 'settings_screen.dart';

enum _HomeFilter { all, music, audiobooks, podcasts }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.onOpenLogin});

  final VoidCallback onOpenLogin;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _HomeFilter _filter = _HomeFilter.all;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);
    final homeAsync = ref.watch(homeFeedProvider);
    final allPodcasts = ref.watch(podcastsProvider);
    final settings = ref.watch(settingsProvider);
    final offlineMode = settings.offlineMode;
    final dlState = ref.watch(downloadsProvider);
    final podcasts = offlineMode
        ? allPodcasts
            .where((s) => dlState.items.values.any(
                  (d) => d.kind == MediaKind.podcast && d.artist == s.title,
                ))
            .toList()
        : allPodcasts;
    final scheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(homeFeedProvider);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            floating: true,
            title: Row(
              children: [
                Icon(Icons.graphic_eq_rounded, color: scheme.primary, size: 26),
                const SizedBox(width: 10),
                const Text(
                  'Home',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 22),
                ),
              ],
            ),
            actions: [
              if (offlineMode)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ActionChip(
                    avatar: Icon(
                      Icons.download_done_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                    label: const Text(
                      'Offline',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => ref
                        .read(settingsProvider.notifier)
                        .update(settings.copyWith(offlineMode: false)),
                  ),
                ),
              IconButton(
                icon: Icon(
                  ref.watch(castStateProvider).isConnected
                      ? Icons.cast_connected_rounded
                      : Icons.cast_rounded,
                  color: ref.watch(castStateProvider).isConnected
                      ? scheme.primary
                      : null,
                ),
                tooltip: 'Cast',
                onPressed: () => showCastPickerSheet(context, ref),
              ),
              PopupMenuButton<String>(
                icon: CircleAvatar(
                  radius: 15,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(
                    session != null && session.username.isNotEmpty
                        ? session.username[0].toUpperCase()
                        : 'P',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                onSelected: (value) {
                  if (value == 'settings') {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    );
                  } else if (value == 'logout') {
                    ref.read(authProvider.notifier).logout();
                  } else if (value == 'login') {
                    widget.onOpenLogin();
                  }
                },
                itemBuilder: (_) => [
                  if (session != null) ...[
                    PopupMenuItem<String>(
                      enabled: false,
                      child: Text(
                        '${session.username} @ ${session.serverName ?? 'Jellyfin'}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const PopupMenuDivider(),
                  ],
                  const PopupMenuItem<String>(
                    value: 'settings',
                    child: Text('Settings'),
                  ),
                  if (session != null)
                    const PopupMenuItem<String>(
                      value: 'logout',
                      child: Text('Sign out'),
                    )
                  else
                    const PopupMenuItem<String>(
                      value: 'login',
                      child: Text('Connect Jellyfin server'),
                    ),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),

          // YTM-style horizontal filter pills
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  for (final entry in const [
                    (_HomeFilter.all, 'All'),
                    (_HomeFilter.music, 'Music'),
                    (_HomeFilter.audiobooks, 'Audiobooks'),
                    (_HomeFilter.podcasts, 'Podcasts'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: _filter == entry.$1,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = entry.$1),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),

          homeAsync.when(
            loading: () => const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) {
              if (offlineMode) {
                final offlinePicks = dlState.items.values
                    .where((d) => d.kind == MediaKind.music)
                    .map((d) => d.toAudioTrack())
                    .toList();
                return SliverList(
                  delegate: SliverChildListDelegate([
                    if (offlinePicks.isNotEmpty) ...[
                      const _SectionTitle('Downloaded music'),
                      _TrackPagerGrid(tracks: offlinePicks),
                    ] else
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Offline mode is active. No downloaded tracks yet.',
                        ),
                      ),
                    const SizedBox(height: 160),
                  ]),
                );
              }
              return SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text('Could not load home feed: $err'),
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                        onPressed: () => ref.invalidate(homeFeedProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            },
            data: (raw) {
              final data = offlineMode
                  ? HomeFeedData(
                      quickPicks: raw.quickPicks
                          .where((t) => dlState.isDownloaded(t.id))
                          .toList(),
                      latestAlbums: raw.latestAlbums
                          .where((a) => dlState.items.values
                              .any((d) => d.albumId == a.id))
                          .toList(),
                      continueListening: raw.continueListening
                          .where((t) => dlState.isDownloaded(t.id))
                          .toList(),
                      audiobooks: raw.audiobooks
                          .where((b) => dlState.items.values
                              .any((d) => d.albumId == b.id))
                          .toList(),
                      favorites: raw.favorites
                          .where((t) => dlState.isDownloaded(t.id))
                          .toList(),
                    )
                  : raw;
              return SliverList(
                delegate: SliverChildListDelegate([
                if (session == null && podcasts.isEmpty)
                  _buildEmptyBanner(context),

                // Continue Listening (Audiobooks / Resumable)
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.audiobooks) &&
                    data.continueListening.isNotEmpty) ...[
                  const _SectionTitle('Continue listening'),
                  SizedBox(
                    height: 112,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: data.continueListening.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final track = data.continueListening[i];
                        final progress = track.duration.inMilliseconds > 0
                            ? (track.resumePosition.inMilliseconds /
                                    track.duration.inMilliseconds)
                                .clamp(0.0, 1.0)
                            : 0.0;
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => ref
                              .read(audioHandlerProvider)
                              .playSingle(track),
                          child: Container(
                            width: 260,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                ArtworkImage(
                                  url: track.artworkUrl,
                                  size: 86,
                                  radius: 10,
                                  kind: track.kind,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        track.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        formatDuration(track.resumePosition),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: scheme.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: progress,
                                          minHeight: 3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                // YTM-style 4-row Quick Picks horizontal pager
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.music) &&
                    data.quickPicks.isNotEmpty) ...[
                  const _SectionTitle('Quick picks'),
                  _TrackPagerGrid(tracks: data.quickPicks),
                ],

                // Latest Albums
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.music) &&
                    data.latestAlbums.isNotEmpty) ...[
                  const _SectionTitle('Recently added albums'),
                  _AlbumCarousel(albums: data.latestAlbums),
                ],

                // Audiobooks
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.audiobooks) &&
                    data.audiobooks.isNotEmpty) ...[
                  const _SectionTitle('Audiobooks'),
                  _AlbumCarousel(albums: data.audiobooks),
                ],

                // Podcast Inbox — 3-tall horizontal paging slider like Quick Picks
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.podcasts) &&
                    podcasts.isNotEmpty)
                  ref.watch(podcastInboxProvider).when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (rawEpisodes) {
                          final episodes = offlineMode
                              ? rawEpisodes
                                  .where((e) => dlState.isDownloaded(e.id))
                                  .toList()
                              : rawEpisodes;
                          if (episodes.isEmpty) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionTitle('Podcast inbox'),
                              _TrackPagerGrid(
                                tracks: episodes,
                                rowsPerPage: 3,
                                isPodcastInbox: true,
                              ),
                            ],
                          );
                        },
                      ),

                // Subscribed Podcasts
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.podcasts) &&
                    podcasts.isNotEmpty) ...[
                  const _SectionTitle('Your podcasts'),
                  SizedBox(
                    height: 196,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: podcasts.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final show = podcasts[i];
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PodcastDetailScreen(show: show),
                            ),
                          ),
                          child: SizedBox(
                            width: 140,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ArtworkImage(
                                  url: show.artworkUrl,
                                  size: 140,
                                  radius: 12,
                                  kind: MediaKind.podcast,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  show.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  show.author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white60,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 160),
              ]),
            );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyBanner(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Welcome!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Connect your Jellyfin server for Music & Audiobooks, or head to Search to discover and subscribe to Podcasts.',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: widget.onOpenLogin,
                icon: const Icon(Icons.dns_rounded),
                label: const Text('Connect Jellyfin'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

class _TrackPagerGrid extends ConsumerWidget {
  const _TrackPagerGrid({
    required this.tracks,
    this.rowsPerPage = 4,
    this.isPodcastInbox = false,
  });

  final List<AudioTrack> tracks;
  final int rowsPerPage;
  final bool isPodcastInbox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageCount = (tracks.length / rowsPerPage).ceil();
    return SizedBox(
      height: rowsPerPage * 69.0,
      child: PageView.builder(
        controller: PageController(viewportFraction: 0.90),
        padEnds: false,
        itemCount: pageCount,
        itemBuilder: (context, pageIndex) {
          final start = pageIndex * rowsPerPage;
          final end = (start + rowsPerPage).clamp(0, tracks.length);
          final slice = tracks.sublist(start, end);
          return Padding(
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: Column(
              children: [
                for (var i = 0; i < slice.length; i++)
                  ListTile(
                    dense: true,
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
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      slice[i].artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.more_vert_rounded, size: 18),
                      onPressed: () => showTrackOptionsSheet(
                        context,
                        ref,
                        slice[i],
                        isPodcastInbox: isPodcastInbox,
                      ),
                    ),
                    onTap: () => ref
                        .read(audioHandlerProvider)
                        .playQueue(tracks, initialIndex: start + i),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AlbumCarousel extends StatelessWidget {
  const _AlbumCarousel({required this.albums});

  final List<AlbumItem> albums;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 204,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final album = albums[i];
          final tag = 'home_${album.kind.name}_${album.id}';
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.push(
              context,
              buildZoomFadeRoute(
                AlbumDetailScreen(album: album, heroTag: tag),
              ),
            ),
            child: SizedBox(
              width: 144,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Hero(
                    tag: tag,
                    child: ArtworkImage(
                      url: album.artworkUrl,
                      size: 144,
                      radius: 12,
                      kind: album.kind,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    album.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    album.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white60,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
