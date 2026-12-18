import 'dart:async';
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
import 'details/smart_mix_screen.dart';
import 'dislikes_screen.dart';
import 'logs_screen.dart';
import 'media_requests_screen.dart';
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
    final offlineMode = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final scheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(homeFeedProvider);
        ref.invalidate(pluginCapabilitiesProvider);
        ref.invalidate(mixCatalogProvider);
        ref.invalidate(newReleasesProvider);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            floating: true,
            title: Image.asset(
              Theme.of(context).brightness == Brightness.dark
                  ? 'assets/logos/janthina_full_logo_light.png'
                  : 'assets/logos/janthina_full_logo_dark.png',
              height: 36,
              fit: BoxFit.contain,
            ),
            actions: [
              if (offlineMode)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ActionChip(
                    avatar: Icon(
                      Icons.cloud_off_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                    label: const Text(
                      'Offline',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      final cur = ref.read(settingsProvider);
                      ref
                          .read(settingsProvider.notifier)
                          .update(cur.copyWith(offlineMode: false));
                    },
                  ),
                ),
              const _HomeCastButton(),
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
                  } else if (value == 'logs') {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const LogsScreen(),
                      ),
                    );
                  } else if (value == 'requests') {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const MediaRequestsScreen(),
                      ),
                    );
                  } else if (value == 'dislikes') {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const DislikesScreen(),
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
                  if (ref.read(pluginCapabilitiesProvider).value?.features.mediaRequests ==
                      true)
                    const PopupMenuItem<String>(
                      value: 'requests',
                      child: Text('My requests'),
                    ),
                  const PopupMenuItem<String>(
                    value: 'dislikes',
                    child: Text('My dislikes'),
                  ),
                  const PopupMenuItem<String>(
                    value: 'logs',
                    child: Text('App logs'),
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

          if (offlineMode)
            _buildOfflineSliver(context)
          else
            homeAsync.when(
            loading: () => const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) {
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
            data: (data) {
              return SliverList(
                delegate: SliverChildListDelegate([
                if (session == null &&
                    ref.watch(podcastsProvider.select((p) => p.isEmpty)))
                  _buildEmptyBanner(context),

                // Pinned items
                if (_filter == _HomeFilter.all || _filter == _HomeFilter.music)
                  _PinnedHomeSection(
                    onOpenItem: (item) async {
                      switch (item.kind) {
                        case PinnedItemKind.song:
                          final songs = ref.read(songsProvider).value ??
                              const <AudioTrack>[];
                          final match = songs.cast<AudioTrack?>().firstWhere(
                                (t) => t!.id == item.id,
                                orElse: () => null,
                              );
                          final track = match ??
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
                          final show = shows.cast<PodcastShow?>().firstWhere(
                                (s) => s!.feedUrl == (item.feedUrl ?? item.id),
                                orElse: () => null,
                              );
                          if (show == null || !context.mounted) return;
                          await Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PodcastDetailScreen(show: show),
                            ),
                          );
                      }
                    },
                  ),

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

                // Mixed for you (when Janthina Companion Plugin is connected)
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.music) &&
                    ref.watch(pluginCapabilitiesProvider).value?.features.smartMixes ==
                        true)
                  ref.watch(mixCatalogProvider).when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (rawCards) {
                          final isDec = DateTime.now().month == 12;
                          final cards = rawCards
                              .where((c) => c.id != 'christmas' || isDec)
                              .toList();
                          if (cards.isEmpty) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionTitle('Mixed for you'),
                              SizedBox(
                                height: 162,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  itemCount: cards.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 12),
                                  itemBuilder: (context, i) {
                                    final card = cards[i];
                                    final accent = _parseHexColor(
                                      card.accentHex,
                                      const Color(0xFF5B4B8A),
                                    );
                                    final icon = switch (card.id) {
                                      'christmas' => Icons.ac_unit_rounded,
                                      'supermix' => Icons.auto_awesome_rounded,
                                      'on-repeat' => Icons.repeat_rounded,
                                      'explore' => Icons.travel_explore_rounded,
                                      'forgotten-favorites' =>
                                        Icons.history_rounded,
                                      'recently-discovered' =>
                                        Icons.explore_rounded,
                                      _ => card.category == 'artist'
                                          ? Icons.person_rounded
                                          : card.category == 'genre'
                                              ? Icons.music_note_rounded
                                              : Icons.calendar_month_rounded,
                                    };
                                    final hasArtwork =
                                        card.previewArtworkUrls.isNotEmpty ||
                                            card.artworkUrl != null;
                                    final displayTitle = (card.id == 'supermix' &&
                                            card.title
                                                .toLowerCase()
                                                .contains('supermix'))
                                        ? 'My Mix'
                                        : card.title;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => Navigator.push(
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
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: SizedBox(
                                          width: 156,
                                          height: 162,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              _MixQuadPreview(
                                                previewUrls:
                                                    card.previewArtworkUrls,
                                                fallbackArtUrl: card.artworkUrl,
                                                accent: accent,
                                                surfaceFallback:
                                                    scheme.surfaceContainerHigh,
                                              ),
                                              DecoratedBox(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    stops: const [
                                                      0.0,
                                                      0.45,
                                                      1.0,
                                                    ],
                                                    colors: hasArtwork
                                                        ? [
                                                            Colors.black
                                                                .withValues(
                                                              alpha: 0.12,
                                                            ),
                                                            Colors.black
                                                                .withValues(
                                                              alpha: 0.35,
                                                            ),
                                                            Colors.black
                                                                .withValues(
                                                              alpha: 0.86,
                                                            ),
                                                          ]
                                                        : [
                                                            Colors.transparent,
                                                            Colors.black
                                                                .withValues(
                                                              alpha: 0.15,
                                                            ),
                                                            Colors.black
                                                                .withValues(
                                                              alpha: 0.55,
                                                            ),
                                                          ],
                                                  ),
                                                ),
                                              ),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.all(12),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Container(
                                                      width: 32,
                                                      height: 32,
                                                      decoration: BoxDecoration(
                                                        color: Colors.black
                                                            .withValues(
                                                          alpha: 0.45,
                                                        ),
                                                        shape: BoxShape.circle,
                                                        border: Border.all(
                                                          color: accent
                                                              .withValues(
                                                            alpha: 0.8,
                                                          ),
                                                          width: 1.5,
                                                        ),
                                                      ),
                                                      child: Icon(
                                                        icon,
                                                        color: Colors.white,
                                                        size: 17,
                                                      ),
                                                    ),
                                                    Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          displayTitle,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontSize: 14,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 2,
                                                        ),
                                                        Text(
                                                          card.subtitle,
                                                          maxLines: 2,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 11,
                                                            color:
                                                                Colors.white70,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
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
                      ),

                // Latest Albums
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.music) &&
                    data.latestAlbums.isNotEmpty) ...[
                  const _SectionTitle('Recently added albums'),
                  _AlbumCarousel(albums: data.latestAlbums),
                ],

                // New releases (from followed & related artists — owned + unowned)
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.music) &&
                    !offlineMode)
                  ref.watch(newReleasesProvider).when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (releases) {
                          if (releases.isEmpty) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionTitle('New releases'),
                              SizedBox(
                                height: 214,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  itemCount: releases.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 12),
                                  itemBuilder: (context, i) {
                                    final item = releases[i];
                                    final album = item.album;
                                    final isUnowned = album.isUnowned;
                                    return GrayscaleIf(
                                      enabled: isUnowned,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => Navigator.push(
                                          context,
                                          buildZoomFadeRoute(
                                            AlbumDetailScreen(
                                              album: album,
                                              heroTag:
                                                  'new_rel_${album.id}_$i',
                                            ),
                                          ),
                                        ),
                                        child: SizedBox(
                                          width: 146,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Stack(
                                                children: [
                                                  Hero(
                                                    tag:
                                                        'new_rel_${album.id}_$i',
                                                    child: ArtworkImage(
                                                      url: album.artworkUrl,
                                                      size: 146,
                                                      radius: 12,
                                                    ),
                                                  ),
                                                  if (isUnowned)
                                                    Positioned(
                                                      right: 6,
                                                      bottom: 6,
                                                      child: Builder(
                                                        builder: (context) {
                                                          ref.watch(
                                                            mediaRequestsProvider,
                                                          );
                                                          final isRequested = ref
                                                                  .read(
                                                                    mediaRequestsProvider
                                                                        .notifier,
                                                                  )
                                                                  .findMatch(
                                                                    externalId:
                                                                        album.id,
                                                                    title: album
                                                                        .title,
                                                                    artist: album
                                                                        .artist,
                                                                  ) !=
                                                              null;
                                                          return Material(
                                                            color: Colors.black
                                                                .withValues(
                                                              alpha: 0.7,
                                                            ),
                                                            shape:
                                                                const CircleBorder(),
                                                            child: InkWell(
                                                              customBorder:
                                                                  const CircleBorder(),
                                                              onTap: () =>
                                                                  toggleMediaRequest(
                                                                context,
                                                                ref,
                                                                title:
                                                                    album.title,
                                                                artist: album
                                                                    .artist,
                                                                album:
                                                                    album.title,
                                                                kind: 'album',
                                                                externalId:
                                                                    album.id,
                                                              ),
                                                              child: Padding(
                                                                padding:
                                                                    const EdgeInsets.all(
                                                                  6,
                                                                ),
                                                                child: Icon(
                                                                  isRequested
                                                                      ? Icons
                                                                          .check_circle_rounded
                                                                      : Icons
                                                                          .add_circle_outline_rounded,
                                                                  size: 18,
                                                                  color: isRequested
                                                                      ? Theme.of(
                                                                          context,
                                                                        )
                                                                          .colorScheme
                                                                          .primary
                                                                      : Colors
                                                                          .white,
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                album.title,
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                ),
                                              ),
                                              Text(
                                                [
                                                  if (item.releaseTypeLabel ==
                                                          'Single' ||
                                                      item.releaseTypeLabel ==
                                                          'EP')
                                                    item.releaseTypeLabel!,
                                                  album.artist,
                                                  if (item.isRelatedArtist &&
                                                      item.relatedToArtist !=
                                                          null)
                                                    'Similar'
                                                  else
                                                    item.releaseDate,
                                                ].join(' • '),
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.white60,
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
                      ),

                // Audiobooks
                if ((_filter == _HomeFilter.all ||
                        _filter == _HomeFilter.audiobooks) &&
                    data.audiobooks.isNotEmpty) ...[
                  const _SectionTitle('Audiobooks'),
                  _AlbumCarousel(albums: data.audiobooks),
                ],

                if (_filter == _HomeFilter.all ||
                    _filter == _HomeFilter.podcasts)
                  const _HomePodcastsSection(),

                const SizedBox(height: 160),
              ]),
            );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineSliver(BuildContext context) {
    final dlState = ref.watch(downloadsProvider);
    final allPodcasts = ref.watch(podcastsProvider);
    final podcasts = allPodcasts
        .where((s) => dlState.items.values.any(
              (d) =>
                  d.kind == MediaKind.podcast &&
                  (d.artist.toLowerCase() == s.title.toLowerCase() ||
                      (d.album?.toLowerCase() == s.title.toLowerCase())),
            ))
        .toList();
    final settings = ref.read(settingsProvider);
    final allItems = dlState.items.values.toList()
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));

    final musicTracks = allItems
        .where((d) => d.kind == MediaKind.music)
        .map((d) => d.toAudioTrack())
        .toList();

    final albumMap = <String, AlbumItem>{};
    for (final d in allItems) {
      if (d.kind != MediaKind.music) continue;
      final title = (d.album != null && d.album!.isNotEmpty) ? d.album! : d.title;
      final key = d.albumId ?? 'dl_album:$title:${d.artist}';
      albumMap.putIfAbsent(
        key,
        () => AlbumItem(
          id: key,
          title: title,
          artist: d.artist,
          artistId: d.artistId,
          artworkUrl: d.artworkUrl,
        ),
      );
    }
    final downloadedAlbums = albumMap.values.toList();

    final bookMap = <String, AlbumItem>{};
    for (final d in allItems) {
      if (d.kind != MediaKind.audiobook) continue;
      final title = (d.album != null && d.album!.isNotEmpty) ? d.album! : d.title;
      final key = d.albumId ?? d.album ?? d.trackId;
      bookMap.putIfAbsent(
        key,
        () => AlbumItem(
          id: key,
          title: title,
          artist: d.artist,
          artistId: d.artistId,
          artworkUrl: d.artworkUrl,
          kind: MediaKind.audiobook,
        ),
      );
    }
    final downloadedBooks = bookMap.values.toList();

    final downloadedEpisodes = allItems
        .where((d) => d.kind == MediaKind.podcast)
        .map((d) => d.toAudioTrack())
        .toList();

    final showMusic = _filter == _HomeFilter.all || _filter == _HomeFilter.music;
    final showBooks =
        _filter == _HomeFilter.all || _filter == _HomeFilter.audiobooks;
    final showPodcasts =
        _filter == _HomeFilter.all || _filter == _HomeFilter.podcasts;

    final hasVisible = (showMusic &&
            (musicTracks.isNotEmpty || downloadedAlbums.isNotEmpty)) ||
        (showBooks && downloadedBooks.isNotEmpty) ||
        (showPodcasts &&
            (downloadedEpisodes.isNotEmpty || podcasts.isNotEmpty));

    if (!hasVisible) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  size: 48,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                const Text(
                  'No downloaded items yet.',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Turn off offline mode to stream or download music, books, and podcasts.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.cloud_off_rounded),
                  label: const Text('Turn off offline mode'),
                  onPressed: () => ref
                      .read(settingsProvider.notifier)
                      .update(settings.copyWith(offlineMode: false)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildListDelegate([
        if (showMusic && musicTracks.isNotEmpty) ...[
          const _SectionTitle('Downloaded music'),
          _TrackPagerGrid(tracks: musicTracks),
        ],
        if (showMusic && downloadedAlbums.isNotEmpty) ...[
          const _SectionTitle('Downloaded albums'),
          _AlbumCarousel(albums: downloadedAlbums),
        ],
        if (showBooks && downloadedBooks.isNotEmpty) ...[
          const _SectionTitle('Downloaded audiobooks'),
          _AlbumCarousel(albums: downloadedBooks),
        ],
        if (showPodcasts && downloadedEpisodes.isNotEmpty) ...[
          const _SectionTitle('Downloaded episodes'),
          _TrackPagerGrid(
            tracks: downloadedEpisodes,
            rowsPerPage: 3,
            isPodcastInbox: true,
          ),
        ],
        if (showPodcasts && podcasts.isNotEmpty) ...[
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
                    onTap: () {
                      final tapped = slice[i];
                      if (!isPodcastInbox &&
                          tapped.kind == MediaKind.music &&
                          !tapped.isUnowned) {
                        unawaited(playTrackWithRadio(ref, tapped));
                      } else {
                        ref
                            .read(audioHandlerProvider)
                            .playQueue(tracks, initialIndex: start + i);
                      }
                    },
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

    final singleUrl =
        previewUrls.isNotEmpty ? previewUrls.first : fallbackArtUrl;
    if (singleUrl != null) {
      return ArtworkImage(url: singleUrl, size: 162, radius: 0);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.78),
            surfaceFallback,
          ],
        ),
      ),
    );
  }
}


class _HomeCastButton extends ConsumerWidget {
  const _HomeCastButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isConnected = ref.watch(
      castStateProvider.select((c) => c.isConnected),
    );
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      icon: Icon(
        isConnected ? Icons.cast_connected_rounded : Icons.cast_rounded,
        color: isConnected ? scheme.primary : null,
      ),
      tooltip: 'Cast',
      onPressed: () => showCastPickerSheet(context, ref),
    );
  }
}

class _HomePodcastsSection extends ConsumerWidget {
  const _HomePodcastsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final podcasts = ref.watch(podcastsProvider);
    if (podcasts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ref.watch(podcastInboxProvider).when(
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
              data: (episodes) {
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
    );
  }
}

class _PinnedHomeSection extends ConsumerWidget {
  const _PinnedHomeSection({required this.onOpenItem});

  final Future<void> Function(PinnedItem item) onOpenItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinned = ref.watch(pinnedItemsProvider);
    if (pinned.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Pinned'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final item in pinned)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => unawaited(onOpenItem(item)),
                  onLongPress: () async {
                    await ref
                        .read(pinnedItemsProvider.notifier)
                        .togglePin(item);
                    if (context.mounted) {
                      showAppToast(
                        context,
                        ref,
                        'Unpinned "${item.title}"',
                      );
                    }
                  },
                  child: Container(
                    width: 164,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        ArtworkImage(
                          url: item.artworkUrl,
                          size: 44,
                          circular: item.kind == PinnedItemKind.artist,
                          kind: item.kind == PinnedItemKind.podcast
                              ? MediaKind.podcast
                              : MediaKind.music,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                item.subtitle,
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
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
