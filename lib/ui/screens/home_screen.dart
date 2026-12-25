import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/plugin/janthina_plugin_client.dart' show MixCardItem, SpeedDialResponse, SpeedDialTile;
import '../../core/providers/app_providers.dart';
import '../../core/storage/library_db.dart' show EpisodeStateRecord;
import '../widgets/account_sheet.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/external_links.dart';
import '../theme/adaptive_layout.dart';
import '../widgets/media_context_menu.dart';
import '../widgets/podcast_episode_tile.dart';
import 'debug/mix_inspector_sheet.dart';
import 'detail_screens.dart';
import 'details/smart_mix_screen.dart';

enum _HomeFilter { all, music, books, podcasts }

double _shelfItemWidth(
  BuildContext context, {
  bool isBook = false,
  double? availableWidth,
}) {
  final layout = AdaptiveLayout.of(context);
  final rawWidth = availableWidth ??
      (MediaQuery.sizeOf(context).width -
          (layout.isLandscape ? layout.railWidth : 0));
  return AdaptiveLayout.shelfItemWidth(
    rawWidth.clamp(240.0, 1200.0),
    isBook: isBook,
  );
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenLogin,
    this.resetTickListenable,
  });

  final VoidCallback onOpenLogin;
  final Listenable? resetTickListenable;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _HomeFilter _filter = _HomeFilter.all;
  String? _activeMood;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.resetTickListenable?.addListener(_onHomeReset);
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetTickListenable != widget.resetTickListenable) {
      oldWidget.resetTickListenable?.removeListener(_onHomeReset);
      widget.resetTickListenable?.addListener(_onHomeReset);
    }
  }

  @override
  void dispose() {
    widget.resetTickListenable?.removeListener(_onHomeReset);
    _scrollController.dispose();
    super.dispose();
  }

  void _onHomeReset() {
    if (!mounted) return;
    if (_filter != _HomeFilter.all) {
      setState(() => _filter = _HomeFilter.all);
    }
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _shuffleAllMusic(HomeFeedData data) async {
    var songs = ref.read(songsProvider).value ?? const <AudioTrack>[];
    if (songs.isEmpty) {
      songs = data.quickPicks;
    }
    if (songs.isEmpty) {
      if (mounted) showAppToast(context, ref, 'No music tracks available yet');
      return;
    }
    final shuffled = List<AudioTrack>.from(songs)..shuffle();
    await ref.read(audioHandlerProvider).playQueue(shuffled);
  }

  Future<void> _playRandomAlbum(HomeFeedData data) async {
    var albums = ref.read(albumsProvider).value ?? const <AlbumItem>[];
    if (albums.isEmpty) {
      albums = data.latestAlbums;
    }
    if (albums.isEmpty) {
      if (mounted) showAppToast(context, ref, 'No albums available yet');
      return;
    }
    final picked = albums[math.Random().nextInt(albums.length)];
    final tracks = await ref
        .read(libraryRepositoryProvider)
        .getAlbumTracks(picked.id);
    if (tracks.isEmpty) {
      if (mounted) {
        showAppToast(context, ref, 'Could not load tracks for "${picked.title}"');
      }
      return;
    }
    await ref.read(audioHandlerProvider).playQueue(tracks);
    if (mounted) {
      showAppToast(context, ref, 'Playing "${picked.title}"');
    }
  }

  _HomeFilter _effectiveFilter({
    required bool showMusic,
    required bool showAudiobooks,
    required bool showPodcasts,
  }) {
    final enabled = <_HomeFilter>[
      if (showMusic) _HomeFilter.music,
      if (showAudiobooks) _HomeFilter.books,
      if (showPodcasts) _HomeFilter.podcasts,
    ];
    if (enabled.length == 1) return enabled.first;
    if (_filter == _HomeFilter.all) return _HomeFilter.all;
    if (enabled.contains(_filter)) return _filter;
    return enabled.isEmpty ? _HomeFilter.all : _HomeFilter.all;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);
    final offlineMode = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final liquidGlass = ref.watch(
      settingsProvider.select((s) => s.liquidGlassUi),
    );
    final showMusic = ref.watch(settingsProvider.select((s) => s.showMusic));
    final showAudiobooks =
        ref.watch(settingsProvider.select((s) => s.showAudiobooks));
    final showPodcasts =
        ref.watch(settingsProvider.select((s) => s.showPodcasts));
    final activeFilter = _effectiveFilter(
      showMusic: showMusic,
      showAudiobooks: showAudiobooks,
      showPodcasts: showPodcasts,
    );
    final filterChips = <(_HomeFilter, String)>[
      if ((showMusic ? 1 : 0) +
              (showAudiobooks ? 1 : 0) +
              (showPodcasts ? 1 : 0) >=
          2)
        (_HomeFilter.all, 'All'),
      if (showMusic) (_HomeFilter.music, 'Music'),
      if (showAudiobooks) (_HomeFilter.books, 'Books'),
      if (showPodcasts) (_HomeFilter.podcasts, 'Podcasts'),
    ];

    final homeAsync = offlineMode
        ? const AsyncData(HomeFeedData.empty)
        : ref.watch(homeFeedProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(homeFeedProvider);
        ref.invalidate(pluginCapabilitiesProvider);
        ref.invalidate(mixCatalogProvider);
        ref.invalidate(newReleasesProvider);
        if (!offlineMode && session != null) {
          unawaited(
            ref
                .read(janthinaPluginClientProvider)
                .syncPodcasts()
                .then((ok) {
              if (ok && mounted) {
                ref.invalidate(podcastInboxProvider);
              }
            }),
          );
        }
        if (_filter == _HomeFilter.all || _filter == _HomeFilter.music) {
          final mood = _filter == _HomeFilter.all ? null :
              _effectiveMood(ref.read(settingsProvider).isChristmasWindowActive());
          ref.read(speedDialRefreshEpochProvider.notifier).bump();
          final dial = speedDialProvider(mood);
          ref.invalidate(dial);
          await ref.read(dial.future);
        }
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 52,
            surfaceTintColor: Colors.transparent,
            backgroundColor: Theme.of(context).colorScheme.surface,
            automaticallyImplyLeading: false,
            titleSpacing: 0,
            title: SizedBox(
              height: 52,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    AccountAvatarButton(onOpenLogin: widget.onOpenLogin),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            if (filterChips.length > 1)
                              for (final entry in filterChips)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _filter = entry.$1),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: activeFilter == entry.$1
                                          ? (liquidGlass
                                              ? Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                                  .withValues(alpha: 0.28)
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .primary)
                                          : Theme.of(context)
                                              .colorScheme
                                              .surfaceContainerHigh
                                              .withValues(
                                                alpha: liquidGlass ? 0.45 : 0.9,
                                              ),
                                      border: liquidGlass
                                          ? Border.all(
                                              color: activeFilter == entry.$1
                                                  ? Theme.of(context)
                                                      .colorScheme
                                                      .primary
                                                      .withValues(alpha: 0.55)
                                                  : Colors.white
                                                      .withValues(alpha: 0.20),
                                              width: 0.6,
                                            )
                                          : null,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      entry.$2,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: activeFilter == entry.$1
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: activeFilter == entry.$1
                                            ? (liquidGlass
                                                ? Theme.of(context)
                                                    .colorScheme
                                                    .onSurface
                                                : Theme.of(context)
                                                    .colorScheme
                                                    .onPrimary)
                                            : Theme.of(context)
                                                .colorScheme
                                                .onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (offlineMode)
            _buildOfflineSliver(context)
          else if (activeFilter == _HomeFilter.music)
            _buildOnlineMusic(context, homeAsync.value ?? HomeFeedData.empty)
          else
            homeAsync.when(
              loading: () => const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => SliverToBoxAdapter(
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
              ),
              data: (data) => _buildOnlineContent(context, data, session),
            ),
        ],
          ),
        ),
      ),
    );
  }

  String? _effectiveMood(bool christmasActive) =>
      _activeMood == 'christmas' && !christmasActive ? null : _activeMood;

  List<Widget> _musicControls(
    BuildContext context, {
    required bool offline,
    HomeFeedData? online,
  }) {
      final xmasActive = ref.watch(recommendationSeasonProvider).active;
      final mood = _effectiveMood(xmasActive);
      final moodPills = <(String, String)>[
        ('energize', 'Energize'),
        ('chill', 'Chill'),
        ('focus', 'Focus'),
        ('workout', 'Workout'),
        ('sad', 'Sad'),
        ('kids', 'Kids'),
        if (xmasActive) ('christmas', 'Christmas'),
      ];
      final scheme = Theme.of(context).colorScheme;

      return [
        if (online != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: _QuickLaunchCard(
                    icon: Icons.shuffle_rounded,
                    label: 'Shuffle All',
                    onTap: () => unawaited(_shuffleAllMusic(online)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickLaunchCard(
                    icon: Icons.album_rounded,
                    label: 'Random Album',
                    onTap: () => unawaited(_playRandomAlbum(online)),
                  ),
                ),
              ],
            ),
          ),
          // Mood & Domain Filter Pills with sticky clear button on the right
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 2),
            child: SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        2,
                        mood != null ? 2 : 16,
                        4,
                      ),
                      itemCount: moodPills.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final (id, label) = moodPills[i];
                        final selected = mood == id;
                        return FilterChip(
                          label: Text(label),
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: scheme.primary,
                          labelStyle: TextStyle(
                            color: selected ? scheme.onPrimary : scheme.onSurface,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) => setState(() {
                            _activeMood = selected ? null : id;
                          }),
                        );
                      },
                    ),
                  ),
                  if (mood != null)
                    IconButton(
                      tooltip: 'Clear mood',
                      onPressed: () => setState(() => _activeMood = null),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                ],
              ),
            ),
          ),
          // For You header with trailing Why these? button
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
            child: Row(
              children: [
                Text(
                  'For You',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                if (!offline)
                  TextButton.icon(
                    onPressed: () => showForYouInspectorSheet(
                      context,
                      mood: mood,
                      moodLabel: moodPills
                          .where((entry) => entry.$1 == mood)
                          .firstOrNull
                          ?.$2,
                    ),
                    icon: const Icon(Icons.query_stats_rounded, size: 17),
                    label: const Text('Why these?'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
              ],
            ),
          ),
          _ForYouGridSection(
            mood: mood,
            moodLabel: moodPills.where((entry) => entry.$1 == mood).firstOrNull?.$2,
            offline: offline,
            quickPicks: online?.quickPicks ?? const [],
          ),
      ];
  }

  Widget _buildOnlineMusic(BuildContext context, HomeFeedData data) {
    return SliverList(
      delegate: SliverChildListDelegate([
        ..._musicControls(context, offline: false, online: data),
        const _NewReleasesSection(),
        if (data.latestAlbums.isNotEmpty) ...[
          const _SectionTitle('Recent music additions'),
          _SquareAlbumCarousel(albums: data.latestAlbums),
        ],
        const SizedBox(height: 160),
      ]),
    );
  }

  Widget _buildOnlineContent(
    BuildContext context,
    HomeFeedData data,
    JellyfinSession? session,
  ) {
    final podcasts = ref.watch(podcastsProvider);
    final inboxEpisodes =
        ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[];
    final showMusic = ref.watch(settingsProvider.select((s) => s.showMusic));
    final showAudiobooks =
        ref.watch(settingsProvider.select((s) => s.showAudiobooks));
    final showPodcasts =
        ref.watch(settingsProvider.select((s) => s.showPodcasts));
    final activeFilter = _effectiveFilter(
      showMusic: showMusic,
      showAudiobooks: showAudiobooks,
      showPodcasts: showPodcasts,
    );
    final allBooks = ref.watch(audiobooksProvider).value ?? data.audiobooks;

    if (activeFilter == _HomeFilter.books) {
      final inProgressBooks = allBooks
          .where((b) => b.resumePosition > Duration.zero)
          .toList();
      final otherBooks = allBooks
          .where((b) => b.resumePosition == Duration.zero)
          .toList();

      return SliverList(
        delegate: SliverChildListDelegate([
          if (inProgressBooks.isNotEmpty) ...[
            const _SectionTitle('Continue listening'),
            _BookRectCarousel(
              books: inProgressBooks,
              showProgress: true,
            ),
          ],
          if (otherBooks.isNotEmpty) ...[
            const _SectionTitle('Browse audiobooks'),
            _BookRectCarousel(books: otherBooks),
          ],
          const SizedBox(height: 160),
        ]),
      );
    }

    if (activeFilter == _HomeFilter.podcasts) {
      final sortedShows = _sortShowsByRecentEpisode(podcasts, inboxEpisodes);
      return SliverList(
        delegate: SliverChildListDelegate([
          if (sortedShows.isNotEmpty) ...[
            const _SectionTitle('Your shows'),
            _PodcastShowsCarousel(
              shows: sortedShows,
              inboxEpisodes: inboxEpisodes,
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 12, 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Podcast inbox',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                if (inboxEpisodes.isNotEmpty)
                  Builder(
                    builder: (context) {
                      final adSkip = ref.read(adSkipServiceProvider);
                      if (adSkip == null) return const SizedBox.shrink();
                      return ValueListenableBuilder<bool>(
                        valueListenable: adSkip.sweepRunningNotifier,
                        builder: (context, running, _) {
                          return FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                            onPressed: running
                                ? null
                                : () {
                                    unawaited(
                                      adSkip.runChargingSweep(
                                        ignoreCharging: true,
                                      ),
                                    );
                                    showAppToast(
                                      context,
                                      ref,
                                      'Downloading & analyzing inbox episodes...',
                                    );
                                  },
                            icon: running
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.download_for_offline_rounded,
                                    size: 16,
                                  ),
                            label: Text(
                              running ? 'Analyzing...' : 'Download & Analyze',
                              style: const TextStyle(fontSize: 12),
                            ),
                          );
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
          if (inboxEpisodes.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Text(
                podcasts.isEmpty
                    ? 'Subscribe to podcasts in Search to see episodes here.'
                    : 'Your podcast inbox is empty.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (var i = 0; i < inboxEpisodes.length; i++)
              PodcastEpisodeTile(
                keyPrefix: 'home_pod_$i',
                episode: inboxEpisodes[i],
                isPlayed: (ref.watch(episodeStatesProvider).value ??
                            const <String, EpisodeStateRecord>{})[
                        inboxEpisodes[i].id]
                    ?.played ??
                    false,
              ),
          const SizedBox(height: 160),
        ]),
      );
    }

    // Default: _HomeFilter.all
    return SliverList(
      delegate: SliverChildListDelegate([
        if (session == null && podcasts.isEmpty) _buildEmptyBanner(context),
        _continueListening(),
        if (showMusic)
          _ForYouGridSection(quickPicks: data.quickPicks, showHeading: true),
        if (showPodcasts && podcasts.isNotEmpty && inboxEpisodes.isNotEmpty) ...[
          _SectionTitle(
            'Podcast inbox',
            onTap: () => setState(() => _filter = _HomeFilter.podcasts),
          ),
          _TrackPagerGrid(
            tracks: inboxEpisodes,
            isPodcastInbox: true,
          ),
        ],
        if (showMusic) const _NewReleasesSection(),
        if (showMusic && data.latestAlbums.isNotEmpty) ...[
          const _SectionTitle('Recent music additions'),
          _SquareAlbumCarousel(albums: data.latestAlbums),
        ],
        if (showAudiobooks && data.audiobooks.isNotEmpty) ...[
          const _SectionTitle('Audiobooks'),
          _BookRectCarousel(books: data.audiobooks),
        ],
        const SizedBox(height: 160),
      ]),
    );
  }

  Widget _continueListening() {
    final storage = ref.watch(appStorageProvider);
    return ListenableBuilder(
      listenable: storage.continueChanges,
      builder: (context, _) {
        final items = _buildAllContinueItems();
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _SectionTitle('Continue listening'),
          _ContinueListeningRow(items: items),
        ]);
      },
    );
  }

  bool _canContinue(AudioTrack track) {
    if (!ref.read(settingsProvider).offlineMode) return true;
    final item = ref.read(downloadsProvider).items[track.id];
    if (item == null || item.kind != track.kind || item.trackId != track.id) return false;
    final stat = FileStat.statSync(item.localPath);
    return stat.type == FileSystemEntityType.file && stat.size > 0;
  }

  List<_ContinueItem> _buildAllContinueItems() {
    final storage = ref.read(appStorageProvider);
    final resumeMap = ref.watch(resumePositionsProvider).value ??
        const <String, dynamic>{};
    final epStates = ref.watch(episodeStatesProvider).value ??
        const <String, EpisodeStateRecord>{};
    final allEpisodes =
        ref.watch(allPodcastEpisodesProvider).value ?? const <AudioTrack>[];
    final inboxEpisodes =
        ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[];
    final books = ref.watch(audiobooksProvider).value ?? const <AlbumItem>[];

    final entries = <({_ContinueItem item, int updatedAt})>[];

    // 1. Up to 3 most recent unique music queues
    final recentQueues = storage.loadRecentMusicQueues();
    if (recentQueues.isNotEmpty) {
      for (final q in recentQueues.take(3)) {
        final saved = q.playback;
        final track = saved.queue[saved.currentIndex];
        if (!_canContinue(track)) continue;
        if (track.duration > Duration.zero && saved.position >= track.duration) {
          continue;
        }
        final duration = track.duration.inMilliseconds;
        entries.add((
          updatedAt: q.updatedAtMs,
          item: _ContinueItem(
            title: track.title,
            subtitle: track.artist,
            artworkUrl: track.artworkUrl,
            kind: MediaKind.music,
            progress:
                duration > 0 ? (saved.position.inMilliseconds / duration).clamp(0.0, 1.0) : null,
            onTap: () {
              if (!_canContinue(track)) {
                setState(() {});
                return;
              }
              unawaited(ref.read(audioHandlerProvider).playQueue(
                    saved.queue,
                    initialIndex: saved.currentIndex,
                    startPosition: saved.position,
                  ));
            },
            onLongPress: () => showTrackOptionsSheet(context, ref, track),
          ),
        ));
      }
    } else {
      final saved = storage.loadContinueListening(MediaKind.music);
      if (saved != null) {
        final track = saved.queue[saved.currentIndex];
        if (_canContinue(track)) {
          final duration = track.duration.inMilliseconds;
          entries.add((
            updatedAt: 1,
            item: _ContinueItem(
              title: track.title,
              subtitle: track.artist,
              artworkUrl: track.artworkUrl,
              kind: MediaKind.music,
              progress:
                  duration > 0 ? (saved.position.inMilliseconds / duration).clamp(0.0, 1.0) : null,
              onTap: () {
                if (!_canContinue(track)) {
                  setState(() {});
                  return;
                }
                unawaited(ref.read(audioHandlerProvider).playQueue(
                      saved.queue,
                      initialIndex: saved.currentIndex,
                      startPosition: saved.position,
                    ));
              },
              onLongPress: () => showTrackOptionsSheet(context, ref, track),
            ),
          ));
        }
      }
    }

    // 2. Up to 3 most recent in-progress podcasts (fallback: oldest in inbox)
    final inProgressPods = <({AudioTrack ep, Duration pos, int updatedAt})>[];
    for (final ep in allEpisodes) {
      if (!_canContinue(ep)) continue;
      if (epStates[ep.id]?.played == true) continue;
      final rec = resumeMap[ep.id];
      final pos = (rec?.position as Duration?) ?? ep.resumePosition;
      if (pos <= Duration.zero) continue;
      if (ep.duration > Duration.zero && pos >= ep.duration) continue;
      inProgressPods.add((
        ep: ep,
        pos: pos,
        updatedAt: (rec?.updatedAt as int?) ?? 0,
      ));
    }
    inProgressPods.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    if (inProgressPods.isNotEmpty) {
      for (final p in inProgressPods.take(3)) {
        final dur = p.ep.duration.inMilliseconds;
        entries.add((
          updatedAt: p.updatedAt,
          item: _ContinueItem(
            title: p.ep.title,
            subtitle: p.ep.artist,
            artworkUrl: p.ep.artworkUrl,
            kind: MediaKind.podcast,
            progress: dur > 0 ? (p.pos.inMilliseconds / dur).clamp(0.0, 1.0) : null,
            onTap: () => unawaited(
              ref.read(audioHandlerProvider).playQueue(
                [p.ep.copyWith(resumePosition: p.pos)],
              ),
            ),
            onLongPress: () => showTrackOptionsSheet(context, ref, p.ep),
          ),
        ));
      }
    } else {
      final savedPod = storage.loadContinueListening(MediaKind.podcast);
      if (savedPod != null &&
          _canContinue(savedPod.queue[savedPod.currentIndex])) {
        final track = savedPod.queue[savedPod.currentIndex];
        final dur = track.duration.inMilliseconds;
        entries.add((
          updatedAt: 1,
          item: _ContinueItem(
            title: track.title,
            subtitle: track.artist,
            artworkUrl: track.artworkUrl,
            kind: MediaKind.podcast,
            progress: dur > 0
                ? (savedPod.position.inMilliseconds / dur).clamp(0.0, 1.0)
                : null,
            onTap: () => unawaited(
              ref.read(audioHandlerProvider).playQueue(
                [track.copyWith(resumePosition: savedPod.position)],
              ),
            ),
            onLongPress: () => showTrackOptionsSheet(context, ref, track),
          ),
        ));
      } else if (inboxEpisodes.isNotEmpty) {
        final oldest = inboxEpisodes.first;
        if (_canContinue(oldest)) {
          entries.add((
            updatedAt: 0,
            item: _ContinueItem(
              title: oldest.title,
              subtitle: oldest.artist,
              artworkUrl: oldest.artworkUrl,
              kind: MediaKind.podcast,
              progress: 0.0,
              onTap: () =>
                  unawaited(ref.read(audioHandlerProvider).playSingle(oldest)),
              onLongPress: () => showTrackOptionsSheet(context, ref, oldest),
            ),
          ));
        }
      }
    }

    // 3. Up to 3 most recent in-progress audiobooks
    final inProgressBooks = <({AlbumItem book, Duration pos, int updatedAt})>[];
    for (final b in books) {
      final rec = resumeMap[b.id];
      final pos = (rec?.position as Duration?) ?? b.resumePosition;
      if (pos <= Duration.zero) continue;
      if (b.duration > Duration.zero && pos >= b.duration) continue;
      inProgressBooks.add((
        book: b,
        pos: pos,
        updatedAt: (rec?.updatedAt as int?) ?? 0,
      ));
    }
    inProgressBooks.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    if (inProgressBooks.isNotEmpty) {
      for (final bk in inProgressBooks.take(3)) {
        final dur = bk.book.duration.inMilliseconds;
        entries.add((
          updatedAt: bk.updatedAt,
          item: _ContinueItem(
            title: bk.book.title,
            subtitle: bk.book.artist,
            artworkUrl: bk.book.artworkUrl,
            kind: MediaKind.audiobook,
            progress: dur > 0 ? (bk.pos.inMilliseconds / dur).clamp(0.0, 1.0) : null,
            onTap: () => Navigator.push(
              context,
              buildZoomFadeRoute(AlbumDetailScreen(album: bk.book)),
            ),
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.album(bk.book),
            ),
          ),
        ));
      }
    } else {
      final savedBook = storage.loadContinueListening(MediaKind.audiobook);
      if (savedBook != null &&
          _canContinue(savedBook.queue[savedBook.currentIndex])) {
        final track = savedBook.queue[savedBook.currentIndex];
        final dur = track.duration.inMilliseconds;
        entries.add((
          updatedAt: 1,
          item: _ContinueItem(
            title: track.title,
            subtitle: track.artist,
            artworkUrl: track.artworkUrl,
            kind: MediaKind.audiobook,
            progress: dur > 0
                ? (savedBook.position.inMilliseconds / dur).clamp(0.0, 1.0)
                : null,
            onTap: () => unawaited(
              ref.read(audioHandlerProvider).playQueue(
                [track.copyWith(resumePosition: savedBook.position)],
              ),
            ),
            onLongPress: () => showTrackOptionsSheet(context, ref, track),
          ),
        ));
      }
    }

    entries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return [for (final e in entries) e.item];
  }

  List<PodcastShow> _sortShowsByRecentEpisode(
    List<PodcastShow> shows,
    List<AudioTrack> inboxEpisodes,
  ) {
    final latestMs = <String, int>{};
    for (final ep in inboxEpisodes) {
      final key = ep.artist.trim().toLowerCase();
      final ms = ep.publishedAt?.millisecondsSinceEpoch ?? 0;
      if (ms > (latestMs[key] ?? 0)) {
        latestMs[key] = ms;
      }
    }
    final copy = List<PodcastShow>.from(shows);
    copy.sort((a, b) {
      final ta = latestMs[a.title.trim().toLowerCase()] ?? 0;
      final tb = latestMs[b.title.trim().toLowerCase()] ?? 0;
      return tb.compareTo(ta);
    });
    return copy;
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

    final activeFilter = _effectiveFilter(
      showMusic: settings.showMusic,
      showAudiobooks: settings.showAudiobooks,
      showPodcasts: settings.showPodcasts,
    );
    final musicTab = activeFilter == _HomeFilter.music;
    final activeOfflineMood = musicTab
        ? _effectiveMood(ref.watch(recommendationSeasonProvider).active)
        : null;
    final showMusic = settings.showMusic &&
        (activeFilter == _HomeFilter.all ||
            (musicTab && activeOfflineMood == null));
    final showBooks = settings.showAudiobooks &&
        (activeFilter == _HomeFilter.all || activeFilter == _HomeFilter.books);
    final showPodcasts = settings.showPodcasts &&
        (activeFilter == _HomeFilter.all ||
            activeFilter == _HomeFilter.podcasts);

    final hasVisible = musicTab || (showMusic &&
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
                  'Turn off offline mode in Account to stream or download music, books, and podcasts.',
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
        if (_filter == _HomeFilter.all) _continueListening(),
        if (musicTab) ..._musicControls(context, offline: true),
        if (showMusic && musicTracks.isNotEmpty) ...[
          const _SectionTitle('Downloaded music'),
          _TrackPagerGrid(tracks: musicTracks),
        ],
        if (showMusic && downloadedAlbums.isNotEmpty) ...[
          const _SectionTitle('Downloaded albums'),
          _SquareAlbumCarousel(albums: downloadedAlbums),
        ],
        if (showBooks && downloadedBooks.isNotEmpty) ...[
          const _SectionTitle('Downloaded books'),
          _BookRectCarousel(books: downloadedBooks),
        ],
        if (showPodcasts && podcasts.isNotEmpty) ...[
          const _SectionTitle('Your shows'),
          _PodcastShowsCarousel(shows: podcasts, inboxEpisodes: downloadedEpisodes),
        ],
        if (showPodcasts && downloadedEpisodes.isNotEmpty) ...[
          const _SectionTitle('Downloaded episodes'),
          for (var i = 0; i < downloadedEpisodes.length; i++)
            PodcastEpisodeTile(
              keyPrefix: 'home_dl_pod_$i',
              episode: downloadedEpisodes[i],
              isPlayed: (ref.watch(episodeStatesProvider).value ??
                          const <String, EpisodeStateRecord>{})[
                      downloadedEpisodes[i].id]
                  ?.played ??
                  false,
              isDownloaded: true,
            ),
        ],
        const SizedBox(height: 160),
      ]),
    );
  }

  Widget _buildEmptyBanner(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Card(
        color: scheme.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Welcome!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Connect your Jellyfin server for Music & Books, or head to Search to discover and subscribe to Podcasts.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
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
  const _SectionTitle(this.title, {this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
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
          : InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: row,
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
    final scheme = Theme.of(context).colorScheme;
    final progressColor =
        ThemeData.estimateBrightnessForColor(scheme.primary) == Brightness.dark
            ? Colors.white
            : scheme.primary;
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
          return InkWell(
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
                            Colors.transparent,
                            Color(0x7A000000),
                            Color(0xEB000000),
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
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                              height: 1.15,
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 4),
                              ],
                            ),
                          ),
                          Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 9.5,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (item.progress case final progress?)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 3.5,
                          backgroundColor:
                              Colors.black.withValues(alpha: 0.65),
                          valueColor:
                              AlwaysStoppedAnimation<Color>(progressColor),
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
      },
    );
  }
}

class _QuickLaunchCard extends StatelessWidget {
  const _QuickLaunchCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: scheme.primaryContainer,
                child: Icon(icon, size: 20, color: scheme.onPrimaryContainer),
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
}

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

  final String? mood;
  final String? moodLabel;
  final bool offline;
  final bool showHeading;

  final List<AudioTrack> quickPicks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final speedDial = ref.watch(speedDialProvider(mood));
    SpeedDialResponse? response = speedDial.isReloading ? null : speedDial.value;
    if (response == null &&
        speedDial.isLoading &&
        !speedDial.isReloading &&
        !offline &&
        ref.read(speedDialRefreshEpochProvider) == 0) {
      final settings = ref.read(settingsProvider);
      final season = ref.read(recommendationSeasonProvider);
      final options = '${settings.kidsSpeedDialQuota}:${season.window}:${season.active}';
      final cached = ref.read(appStorageProvider).loadCachedSpeedDial(mood, options);
      if (cached != null) {
        try {
          response = SpeedDialResponse.fromJson(cached);
        } catch (_) {}
      }
    }
    final pinned = mood == null && !offline
        ? ref.watch(pinnedItemsProvider)
        : const <PinnedItem>[];
    // Older servers may not expose Speed Dial. Keep the unfiltered legacy
    // grid, but never present it as a response to a particular mood.
    final legacy = !offline && mood == null && !speedDial.isLoading && response == null;
    final hasSmartMixes = legacy && ref.watch(
          pluginCapabilitiesProvider.select((c) => c.value?.features.smartMixes),
        ) == true;
    final mixCards = hasSmartMixes
        ? (ref.watch(mixCatalogProvider).value ?? const <MixCardItem>[])
        : const <MixCardItem>[];

    final tiles = <_ForYouTileData>[];

    // 1. Pinned items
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
      final artwork = offline ? null : ref.watch(jellyfinClientProvider).artworkUrl;
      if (mood == null && !offline) {
        final widgetSync = ref.read(widgetSyncServiceProvider);
        if (widgetSync != null) {
          final widgetTiles = <Map<String, dynamic>>[];
          for (final t in response.tiles) {
            if (t.id.isEmpty || t.title.isEmpty) continue;
            final isMix = t.isMix && (t.mixId?.isNotEmpty ?? false);
            final isSong = !t.isMix && t.tileType == 'song' && t.trackIds.isNotEmpty;
            if (!isMix && !isSong) continue;
            final primaryArt = artwork?.call(t.artworkItemId);
            final fallbackArt = (primaryArt == null || primaryArt.isEmpty) &&
                    t.previewArtworkIds.isNotEmpty
                ? artwork?.call(t.previewArtworkIds.first)
                : null;
            final resolvedArt = primaryArt?.isNotEmpty == true
                ? primaryArt!
                : (fallbackArt ?? '');
            if (resolvedArt.isEmpty) continue;
            widgetTiles.add({
              'id': t.id,
              'title': t.title,
              'artworkUrl': resolvedArt,
              'kind': isMix ? 'mix' : 'song',
              'itemId': isMix ? t.mixId! : t.trackIds.first,
            });
            if (widgetTiles.length >= 45) break;
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            widgetSync.updateForYouTiles(widgetTiles);
          });
        }
      }
      // The download manager is already bound to the current account. Verify
      // it still has a real file for each candidate, and preserve tile order.
      final downloads = offline
          ? {
              for (final item in ref.watch(downloadsProvider).items.values)
                if (item.kind == MediaKind.music) _dialTrackId(item.trackId): item,
            }
          : null;
      final excluded = offline
          ? ref.watch(excludedRecommendationsProvider).map(_dialTrackId).toSet()
          : const <String>{};
      for (final tile in response.tiles) {
        if (tile.id.isEmpty || tile.title.isEmpty) continue;
        if (mood == 'kids' && tile.lane != 'kids') continue;
        if (tile.isMix && (tile.mixId == null || tile.mixId!.isEmpty)) continue;
        if (!tile.isMix && (tile.tileType != 'song' || tile.trackIds.isEmpty)) continue;
        if (!tile.isMix && pinnedSongIds.contains(_dialTrackId(tile.trackIds.first))) continue;

        List<AudioTrack> offlineTracks() => [
          for (final id in tile.trackIds.map(_dialTrackId).toSet())
            if (downloads?[id] case final item?)
              if (!excluded.contains(id) &&
                  !excluded.contains(_dialTrackId(item.albumId ?? '')) &&
                  !excluded.contains(_dialTrackId(item.artistId ?? '')) &&
                  item.localPath.isNotEmpty && File(item.localPath).existsSync())
                item.toAudioTrack(),
        ];
        final minimum = tile.isMix ? 5 : 1;
        final downloadedCount = offline ? offlineTracks().length : 0;
        if (offline && downloadedCount < minimum) continue;

        tiles.add(_ForYouTileData(
          key: ValueKey('speed-dial-${tile.id}'),
          title: tile.title,
          artworkUrl: artwork?.call(tile.artworkItemId),
          previewUrls: artwork == null
              ? const []
              : tile.previewArtworkIds.map((id) => artwork(id)).whereType<String>().toList(),
          icon: tile.isMix ? Icons.graphic_eq_rounded : null,
          badge: tile.isMix ? tile.badge?.trim() : null,
          // A cached preview can feature artists not present in the download subset.
          subtitle: !tile.isMix
              ? null
              : offline
                  ? '$downloadedCount downloaded'
                  : tile.subtitle
                      .trim()
                      .replaceFirst(
                        RegExp(r'^featuring\s+', caseSensitive: false),
                        '',
                      ),
          onLongPress: tile.isMix
              ? () => showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.autoMix(
                      route: (id: tile.mixId!, recommendation: true),
                      title: tile.title,
                      subtitle: tile.subtitle,
                      artworkUrl: artwork?.call(tile.artworkItemId),
                    ),
                  )
              : () {
                  final rawId = _dialTrackId(tile.trackIds.first);
                  final dlTrack = downloads?[rawId]?.toAudioTrack();
                  final songs =
                      ref.read(songsProvider).value ?? const <AudioTrack>[];
                  final libTrack = songs.cast<AudioTrack?>().firstWhere(
                        (s) => s!.id == rawId,
                        orElse: () => null,
                      );
                  final track = dlTrack ??
                      libTrack ??
                      AudioTrack(
                        id: rawId,
                        title: tile.title,
                        artist: tile.subtitle
                            .trim()
                            .replaceFirst(
                              RegExp(r'^featuring\s+', caseSensitive: false),
                              '',
                            ),
                        artworkUrl: artwork?.call(tile.artworkItemId),
                        kind: MediaKind.music,
                      );
                  showTrackOptionsSheet(context, ref, track);
                },
          onTap: () async {
            if (offline) {
              final tracks = offlineTracks();
              if (tracks.length < minimum) {
                showAppToast(context, ref, 'Not enough downloaded tracks.');
                return;
              }
              await ref.read(audioHandlerProvider).playQueue(
                tracks,
                suppressAutoplayPrefetch: true,
              );
            } else if (tile.isMix) {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => SmartMixScreen(
                  mixType: tile.mixId!,
                  recommendation: true,
                  title: tile.title,
                  subtitle: tile.subtitle,
                  accentColor: scheme.primary,
                )),
              );
            } else {
              await _playRecommendationSong(context, ref, tile);
            }
          },
        ));
      }
    }

    // Legacy Smart Mixes (My Mix, On Repeat, etc.)
    final season = ref.watch(recommendationSeasonProvider);
    for (final card in mixCards) {
      if (isChristmasMix(card.id) && !season.active) continue;
      final displayTitle = (card.id == 'supermix' &&
              card.title.toLowerCase().contains('supermix'))
          ? 'My Mix'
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
          onLongPress: () => showMediaContextMenu(
            context,
            ref,
            MediaMenuTarget.autoMix(
              route: (id: card.endpoint, recommendation: false),
              title: displayTitle,
              subtitle: card.subtitle,
              artworkUrl: card.artworkUrl,
            ),
          ),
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
        ),
      );
    }

    // 3. Quick Picks music tracks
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

    final label = moodLabel ?? 'For You';
    if (speedDial.isLoading && response == null && tiles.isEmpty) {
      const gap = 8.0;
      const hPad = 16.0;
      final layout = AdaptiveLayout.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showHeading) const _SectionTitle('For You'),
          LayoutBuilder(
            builder: (context, constraints) {
              final spec = AdaptiveLayout.speedDialLayout(
                constraints.maxWidth,
                layout,
                gap: gap,
              );
              if (spec.singleRowScroll) {
                return SizedBox(
                  height: spec.tileSize,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: hPad),
                    itemCount: 8,
                    separatorBuilder: (_, _) => const SizedBox(width: gap),
                    itemBuilder: (_, _) => Container(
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
        ? 'Loading recommendations…'
        : offline && tiles.isEmpty
            ? 'No downloaded recommendations for $label.'
            : !offline && mood != null && response == null
                ? 'Recommendations unavailable for $label.'
                : tiles.isEmpty
                    ? 'No recommendations for $label.'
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
          _SectionTitle(legacy ? 'Legacy picks' : 'For You')
        else if (legacy)
          const _SectionTitle('Legacy picks'),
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
    BuildContext context, WidgetRef ref, SpeedDialTile tile,
  ) async {
    final id = tile.trackIds.first;
    final tracks = await ref.read(jellyfinClientProvider).getTracksByIds([id]);
    if (!context.mounted || ref.read(settingsProvider).offlineMode) return;
    final track = tracks.where((track) =>
        _dialTrackId(track.id) == _dialTrackId(id) &&
        track.kind == MediaKind.music).firstOrNull;
    if (track == null) {
      showAppToast(context, ref, 'Could not load "${tile.title}"');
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
  }

  Future<void> _openPinnedMenu(
    BuildContext context,
    WidgetRef ref,
    PinnedItem item,
  ) async {
    switch (item.kind) {
      case PinnedItemKind.song:
        final songs = ref.read(songsProvider).value ?? const <AudioTrack>[];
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
        final show = shows.cast<PodcastShow?>().firstWhere(
              (s) => s!.feedUrl == (item.feedUrl ?? item.id),
              orElse: () => null,
            );
        if (show != null) {
          await showMediaContextMenu(
            context,
            ref,
            MediaMenuTarget.podcastShow(show),
          );
        } else {
          await ref.read(pinnedItemsProvider.notifier).togglePin(item);
          if (context.mounted) {
            showAppToast(context, ref, 'Unpinned "${item.title}"');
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
    final layout = AdaptiveLayout.of(context);
    const gap = 8.0;
    const hPad = 16.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final spec = AdaptiveLayout.speedDialLayout(
          constraints.maxWidth,
          layout,
          gap: gap,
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
                                    key: pageTiles[row * spec.columns + col].key,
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
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < pageCount; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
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
    return InkWell(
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
                ArtworkImage(
                  url: tile.artworkUrl,
                  size: size,
                  radius: 0,
                ),
              // Dark bottom gradient scrim so overlaid title/subtitle are always readable
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(0, 0.05),
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0xD9000000),
                    ],
                  ),
                ),
              ),
              if (tile.icon != null)
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                      border: tile.accent != null
                          ? Border.all(color: tile.accent!)
                          : null,
                    ),
                    child: Icon(
                      tile.icon,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
              if (tile.badge?.isNotEmpty ?? false)
                Positioned(
                  top: 6,
                  right: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black87,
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
                          color: Colors.white,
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
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        shadows: [
                          Shadow(
                            color: Colors.black87,
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                    if (tile.subtitle?.isNotEmpty ?? false)
                      Text(
                        tile.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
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
    );
  }
}

class _NewReleasesSection extends ConsumerWidget {
  const _NewReleasesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(newReleasesProvider).when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (releases) {
            if (releases.isEmpty) return const SizedBox.shrink();
            final w = _shelfItemWidth(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionTitle('New releases'),
                SizedBox(
                  height: w + 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: releases.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final item = releases[i];
                      final album = item.album;
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => Navigator.push(
                          context,
                          buildZoomFadeRoute(AlbumDetailScreen(album: album)),
                        ),
                        onLongPress: () => showMediaContextMenu(
                          context,
                          ref,
                          MediaMenuTarget.album(album),
                        ),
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
    return SizedBox(
      height: w + 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final album = albums[i];
          final heroTag = 'home_sq_${album.id}';
          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => Navigator.push(
              context,
              buildZoomFadeRoute(
                AlbumDetailScreen(album: album, heroTag: heroTag),
              ),
            ),
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.album(album),
            ),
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
          );
        },
      ),
    );
  }
}

class _BookRectCarousel extends ConsumerWidget {
  const _BookRectCarousel({
    required this.books,
    this.showProgress = false,
  });

  final List<AlbumItem> books;
  final bool showProgress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final w = _shelfItemWidth(context, isBook: true);
    final h = w * 1.48;
    return SizedBox(
      height: h + 54,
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
          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => Navigator.push(
              context,
              buildZoomFadeRoute(
                AlbumDetailScreen(album: book, heroTag: heroTag),
              ),
            ),
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.album(book),
            ),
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
                            if (book.artworkUrl != null &&
                                book.artworkUrl!.isNotEmpty)
                              CachedNetworkImage(
                                imageUrl: book.artworkUrl!,
                                fit: BoxFit.cover,
                                memCacheWidth: (w * 2.5).round(),
                                errorWidget: (_, _, _) => Container(
                                  color: scheme.surfaceContainerHigh,
                                  child: const Icon(
                                    Icons.menu_book_rounded,
                                    size: 32,
                                  ),
                                ),
                              )
                            else
                              Container(
                                color: scheme.surfaceContainerHigh,
                                child: const Icon(
                                  Icons.menu_book_rounded,
                                  size: 32,
                                ),
                              ),
                            if (showProgress && prog > 0)
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: LinearProgressIndicator(
                                  value: prog,
                                  minHeight: 3.5,
                                  backgroundColor:
                                      Colors.black.withValues(alpha: 0.65),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    ThemeData.estimateBrightnessForColor(
                                                scheme.primary) ==
                                            Brightness.dark
                                        ? Colors.white
                                        : scheme.primary,
                                  ),
                                ),
                              ),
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
    final w = _shelfItemWidth(context);
    final counts = <String, int>{};
    for (final ep in inboxEpisodes) {
      final k = ep.artist.trim().toLowerCase();
      if (k.isNotEmpty) counts[k] = (counts[k] ?? 0) + 1;
    }

    return SizedBox(
      height: w + 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: shows.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final show = shows[i];
          final unread = counts[show.title.trim().toLowerCase()] ?? 0;
          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PodcastDetailScreen(show: show),
              ),
            ),
            onLongPress: () => showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.podcastShow(show),
            ),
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
                          child: Container(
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
          );
        },
      ),
    );
  }
}

class _TrackPagerGrid extends ConsumerStatefulWidget {
  const _TrackPagerGrid({
    required this.tracks,
    this.isPodcastInbox = false,
  });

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
    final pageCount = (tracks.length / rowsPerPage).ceil();
    final controller = _ensureController(
      _targetFraction(AdaptiveLayout.of(context)),
    );
    return SizedBox(
      height: rowsPerPage * 69.0,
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
                          !ref.read(settingsProvider).offlineMode) {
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
