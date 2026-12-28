import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import '../../core/models/media_models.dart';
import '../../core/plugin/janthina_plugin_client.dart'
    show MixCardItem, SpeedDialResponse, SpeedDialTile;
import '../../core/providers/app_providers.dart';
import '../../core/storage/library_db.dart'
    show EpisodeStateRecord, ResumePositionRecord;
import '../../l10n/l10n.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/account_sheet.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/detail_shared_widgets.dart';
import '../widgets/external_links.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/media_context_menu.dart';
import '../widgets/podcast_episode_tile.dart';
import 'debug/mix_inspector_sheet.dart';
import 'detail_screens.dart';
import 'details/smart_mix_screen.dart';

part 'home/home_for_you_section.dart';
part 'home/home_carousels.dart';
part 'home/home_track_pager.dart';

enum _HomeFilter { all, music, books, podcasts }

double _shelfItemWidth(
  BuildContext context, {
  bool isBook = false,
  double? availableWidth,
}) {
  final layout = AdaptiveLayout.of(context);
  final rawWidth =
      availableWidth ??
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
  bool _welcomeDismissed = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _welcomeDismissed = ref.read(appStorageProvider).loadWelcomeBannerDismissed();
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
      unawaited(
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Future<void> _shuffleAllMusic(HomeFeedData data) async {
    var songs = ref.read(songsProvider).value ?? const <AudioTrack>[];
    if (songs.isEmpty) {
      songs = data.quickPicks;
    }
    if (songs.isEmpty) {
      if (mounted) showAppToast(context, ref, l10nOf(context).homeNoMusicYet);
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
      if (mounted) showAppToast(context, ref, l10nOf(context).homeNoAlbumsYet);
      return;
    }
    final picked = albums[math.Random().nextInt(albums.length)];
    final tracks = await ref
        .read(libraryRepositoryProvider)
        .getAlbumTracks(picked.id);
    if (tracks.isEmpty) {
      if (mounted) {
        showAppToast(
          context,
          ref,
          l10nOf(context).homeCouldNotLoadAlbumTracks(picked.title),
        );
      }
      return;
    }
    await ref.read(audioHandlerProvider).playQueue(tracks);
    if (mounted) {
      showAppToast(
        context,
        ref,
        l10nOf(context).homePlayingAlbum(picked.title),
      );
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
    return _HomeFilter.all;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);
    final offlineMode = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final liquidGlass = watchLiquidGlassUi(ref);
    final visibility = ref.watch(effectiveMediaVisibilityProvider);
    final showMusic = visibility.showMusic;
    final showAudiobooks = visibility.showAudiobooks;
    final showPodcasts = visibility.showPodcasts;
    final activeFilter = _effectiveFilter(
      showMusic: showMusic,
      showAudiobooks: showAudiobooks,
      showPodcasts: showPodcasts,
    );
    final l10n = l10nOf(context);
    final filterChips = <(_HomeFilter, String)>[
      if ((showMusic ? 1 : 0) +
              (showAudiobooks ? 1 : 0) +
              (showPodcasts ? 1 : 0) >=
          2)
        (_HomeFilter.all, l10n.commonAll),
      if (showMusic) (_HomeFilter.music, l10n.commonMusic),
      if (showAudiobooks) (_HomeFilter.books, l10n.commonBooks),
      if (showPodcasts) (_HomeFilter.podcasts, l10n.commonPodcasts),
    ];

    final homeAsync = offlineMode
        ? const AsyncData(HomeFeedData.empty)
        : ref.watch(homeFeedProvider);

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.0);
    final barHeight = math.max(56.0, 38.0 + 18.0 * textScale);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(homeFeedProvider);
        ref.invalidate(pluginCapabilitiesProvider);
        ref.invalidate(mixCatalogProvider);
        ref.invalidate(newReleasesProvider);
        if (!offlineMode && session != null) {
          unawaited(
            ref.read(janthinaPluginClientProvider).syncPodcasts().then((ok) {
              if (ok && mounted) {
                ref.invalidate(podcastInboxProvider);
              }
            }),
          );
        }
        if (_filter == _HomeFilter.all || _filter == _HomeFilter.music) {
          final mood = _filter == _HomeFilter.all
              ? null
              : _effectiveMood(
                  ref.read(settingsProvider).isChristmasWindowActive(),
                );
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
                toolbarHeight: barHeight,
                surfaceTintColor: AppTheme.transparent,
                backgroundColor: liquidGlass
                    ? AppTheme.transparent
                    : Theme.of(context).colorScheme.surface,
                flexibleSpace: liquidGlass
                    ? const LiquidGlassTopEdgeFade()
                    : null,
                automaticallyImplyLeading: false,
                titleSpacing: 0,
                title: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: barHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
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
                                      child: liquidGlass
                                          ? LiquidGlassPill(
                                              label: entry.$2,
                                              selected:
                                                  activeFilter == entry.$1,
                                              onTap: () => setState(
                                                () => _filter = entry.$1,
                                              ),
                                            )
                                          : Semantics(
                                              button: true,
                                              selected:
                                                  activeFilter == entry.$1,
                                              label: entry.$2,
                                              child: GestureDetector(
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                onTap: () => setState(
                                                  () => _filter = entry.$1,
                                                ),
                                                child: ConstrainedBox(
                                                  constraints:
                                                      const BoxConstraints(
                                                        minHeight: 48,
                                                      ),
                                                  child: Center(
                                                    child: AnimatedContainer(
                                                      duration: const Duration(
                                                        milliseconds: 180,
                                                      ),
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 14,
                                                            vertical: 7,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color:
                                                            activeFilter ==
                                                                entry.$1
                                                            ? Theme.of(context)
                                                                  .colorScheme
                                                                  .primary
                                                            : Theme.of(context)
                                                                  .colorScheme
                                                                  .surfaceContainerHigh
                                                                  .withValues(
                                                                    alpha: 0.9,
                                                                  ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              999,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        entry.$2,
                                                        style: TextStyle(
                                                          fontSize: 13,
                                                          fontWeight:
                                                              activeFilter ==
                                                                  entry.$1
                                                              ? FontWeight.w700
                                                              : FontWeight.w500,
                                                          color:
                                                              activeFilter ==
                                                                  entry.$1
                                                              ? Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .onPrimary
                                                              : Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .onSurface,
                                                        ),
                                                      ),
                                                    ),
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
                _buildOnlineMusic(
                  context,
                  homeAsync.value ?? HomeFeedData.empty,
                )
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
                          Text(l10n.homeCouldNotLoadFeed('$err')),
                          const SizedBox(height: 12),
                          LiquidGlassButton(
                            enabled: liquidGlass,
                            style: LiquidGlassButtonStyle.tonal,
                            onPressed: () => ref.invalidate(homeFeedProvider),
                            label: Text(l10n.commonRetry),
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
    final l10n = l10nOf(context);
    final xmasActive = ref.watch(recommendationSeasonProvider).active;
    final mood = _effectiveMood(xmasActive);
    final moodPills = <(String, String)>[
      ('energize', l10n.homeMoodEnergize),
      ('chill', l10n.homeMoodChill),
      ('focus', l10n.homeMoodFocus),
      ('workout', l10n.homeMoodWorkout),
      ('sad', l10n.homeMoodSad),
      ('kids', l10n.homeMoodKids),
      if (xmasActive) ('christmas', l10n.homeMoodChristmas),
    ];
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = watchLiquidGlassUi(ref);

    return [
      if (online != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: _QuickLaunchCard(
                  icon: Icons.shuffle_rounded,
                  label: l10n.homeShuffleAll,
                  onTap: () => unawaited(_shuffleAllMusic(online)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickLaunchCard(
                  icon: Icons.album_rounded,
                  label: l10n.homeRandomAlbum,
                  onTap: () => unawaited(_playRandomAlbum(online)),
                ),
              ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 2),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.fromLTRB(16, 2, mood != null ? 2 : 16, 4),
                  child: Row(
                    children: [
                      for (final (i, entry) in moodPills.indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        if (liquidGlass)
                          LiquidGlassPill(
                            label: entry.$2,
                            selected: mood == entry.$1,
                            onTap: () => setState(() {
                              _activeMood =
                                  mood == entry.$1 ? null : entry.$1;
                            }),
                          )
                        else
                          FilterChip(
                            label: Text(entry.$2),
                            selected: mood == entry.$1,
                            showCheckmark: false,
                            selectedColor: scheme.primary,
                            labelStyle: TextStyle(
                              color: mood == entry.$1
                                  ? scheme.onPrimary
                                  : scheme.onSurface,
                              fontWeight: mood == entry.$1
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => setState(() {
                              _activeMood =
                                  mood == entry.$1 ? null : entry.$1;
                            }),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              if (mood != null)
                LiquidGlassIconButton(
                  enabled: liquidGlass,
                  tooltip: l10n.homeClearMoodTooltip,
                  onPressed: () => setState(() => _activeMood = null),
                  icon: Icons.close_rounded,
                ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.homeForYou,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (!offline)
              if (liquidGlass)
                LiquidGlassButton(
                  enabled: true,
                  style: LiquidGlassButtonStyle.tonal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  onPressed: () {
                    unawaited(
                      showForYouInspectorSheet(
                        context,
                        mood: mood,
                        moodLabel: moodPills
                            .where((entry) => entry.$1 == mood)
                            .firstOrNull
                            ?.$2,
                      ),
                    );
                  },
                  icon: const Icon(Icons.query_stats_rounded, size: 17),
                  label: Text(
                    l10n.homeWhyThese,
                    style: const TextStyle(fontSize: 13),
                  ),
                )
              else
                TextButton.icon(
                  onPressed: () {
                    unawaited(
                      showForYouInspectorSheet(
                        context,
                        mood: mood,
                        moodLabel: moodPills
                            .where((entry) => entry.$1 == mood)
                            .firstOrNull
                            ?.$2,
                      ),
                    );
                  },
                  icon: const Icon(Icons.query_stats_rounded, size: 17),
                  label: Text(l10n.homeWhyThese),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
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
    final l10n = l10nOf(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SliverList(
      delegate: SliverChildListDelegate([
        ..._musicControls(context, offline: false, online: data),
        const _NewReleasesSection(),
        if (data.latestAlbums.isNotEmpty) ...[
          _SectionTitle(l10n.homeRecentMusicAdditions),
          _SquareAlbumCarousel(albums: data.latestAlbums),
        ],
        SizedBox(height: AppSpacing.playerBottomClearance + bottomInset),
      ]),
    );
  }

  Widget _buildOnlineContent(
    BuildContext context,
    HomeFeedData data,
    JellyfinSession? session,
  ) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final podcasts = ref.watch(podcastsProvider);
    final inboxEpisodes =
        ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[];
    final visibility = ref.watch(effectiveMediaVisibilityProvider);
    final showMusic = visibility.showMusic;
    final showAudiobooks = visibility.showAudiobooks;
    final showPodcasts = visibility.showPodcasts;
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
            _SectionTitle(l10n.homeContinueListening),
            _BookRectCarousel(books: inProgressBooks, showProgress: true),
          ],
          if (otherBooks.isNotEmpty) ...[
            _SectionTitle(l10n.homeBrowseAudiobooks),
            _BookRectCarousel(books: otherBooks),
          ],
          SizedBox(height: AppSpacing.playerBottomClearance + bottomInset),
        ]),
      );
    }

    if (activeFilter == _HomeFilter.podcasts) {
      final sortedShows = _sortShowsByRecentEpisode(podcasts, inboxEpisodes);
      final epStates = inboxEpisodes.isEmpty
          ? const <String, EpisodeStateRecord>{}
          : (ref.watch(episodeStatesProvider).value ??
                const <String, EpisodeStateRecord>{});
      return SliverMainAxisGroup(
        slivers: [
          if (sortedShows.isNotEmpty)
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionTitle(l10n.homeYourShows),
                  _PodcastShowsCarousel(
                    shows: sortedShows,
                    inboxEpisodes: inboxEpisodes,
                  ),
                ],
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 12, 10),
              child: Builder(
                builder: (context) {
                  final adSkip = inboxEpisodes.isNotEmpty
                      ? ref.read(adSkipServiceProvider)
                      : null;
                  return SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l10n.homePodcastInbox,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        if (adSkip != null)
                          ValueListenableBuilder<bool>(
                            valueListenable: adSkip.sweepRunningNotifier,
                            builder: (context, running, _) {
                              return LiquidGlassButton(
                                enabled: liquidGlass,
                                style: LiquidGlassButtonStyle.tonal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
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
                                          l10n.homeDownloadingAnalyzingInbox,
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
                                  running
                                      ? l10n.homeAnalyzingButton
                                      : l10n.homeDownloadAnalyzeButton,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (inboxEpisodes.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Text(
                  podcasts.isEmpty
                      ? l10n.homeSubscribeInSearchHint
                      : l10n.homeInboxEmpty,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: inboxEpisodes.length,
              itemBuilder: (context, i) {
                final ep = inboxEpisodes[i];
                return PodcastEpisodeTile(
                  keyPrefix: 'home_pod_$i',
                  episode: ep,
                  isPlayed: epStates[ep.id]?.played ?? false,
                );
              },
            ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: AppSpacing.playerBottomClearance + bottomInset,
            ),
          ),
        ],
      );
    }

    return SliverList(
      delegate: SliverChildListDelegate([
        if (session == null && podcasts.isEmpty && !_welcomeDismissed)
          _buildEmptyBanner(context),
        _continueListening(),
        if (showMusic)
          _ForYouGridSection(quickPicks: data.quickPicks, showHeading: true),
        if (showPodcasts &&
            podcasts.isNotEmpty &&
            inboxEpisodes.isNotEmpty) ...[
          _SectionTitle(
            l10n.homePodcastInbox,
            onTap: () => setState(() => _filter = _HomeFilter.podcasts),
          ),
          _TrackPagerGrid(tracks: inboxEpisodes, isPodcastInbox: true),
        ],
        if (showMusic) const _NewReleasesSection(),
        if (showMusic && data.latestAlbums.isNotEmpty) ...[
          _SectionTitle(l10n.homeRecentMusicAdditions),
          _SquareAlbumCarousel(albums: data.latestAlbums),
        ],
        if (showAudiobooks && data.audiobooks.isNotEmpty) ...[
          _SectionTitle(l10n.commonAudiobooks),
          _BookRectCarousel(books: data.audiobooks),
        ],
        SizedBox(height: AppSpacing.playerBottomClearance + bottomInset),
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionTitle(l10nOf(context).homeContinueListening),
            _ContinueListeningRow(items: items),
          ],
        );
      },
    );
  }

  bool _canContinue(AudioTrack track) {
    if (!ref.read(settingsProvider).offlineMode) return true;
    final item = ref.read(downloadsProvider).items[track.id];
    return item != null && item.kind == track.kind && item.trackId == track.id;
  }

  Future<bool> _canPlayOffline(AudioTrack track) async {
    if (!ref.read(settingsProvider).offlineMode) return true;
    final item = ref.read(downloadsProvider).items[track.id];
    if (item == null || item.kind != track.kind || item.trackId != track.id) {
      return false;
    }
    final stat = await FileStat.stat(item.localPath);
    return stat.type == FileSystemEntityType.file && stat.size > 0;
  }

  List<_ContinueItem> _buildAllContinueItems() {
    final storage = ref.read(appStorageProvider);
    final resumeMap =
        ref.watch(resumePositionsProvider).value ??
        const <String, ResumePositionRecord>{};
    final epStates =
        ref.watch(episodeStatesProvider).value ??
        const <String, EpisodeStateRecord>{};
    final allEpisodes =
        ref.watch(allPodcastEpisodesProvider).value ?? const <AudioTrack>[];
    final inboxEpisodes =
        ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[];
    final books = ref.watch(audiobooksProvider).value ?? const <AlbumItem>[];

    final entries = <({_ContinueItem item, int updatedAt})>[];

    final recentQueues = storage.loadRecentMusicQueues();
    if (recentQueues.isNotEmpty) {
      for (final q in recentQueues.take(3)) {
        final saved = q.playback;
        final track = saved.queue[saved.currentIndex];
        if (!_canContinue(track)) continue;
        if (track.duration > Duration.zero &&
            saved.position >= track.duration) {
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
            progress: duration > 0
                ? (saved.position.inMilliseconds / duration).clamp(0.0, 1.0)
                : null,
            onTap: () {
              unawaited(() async {
                if (!await _canPlayOffline(track)) {
                  if (mounted) setState(() {});
                  return;
                }
                if (!mounted) return;
                await ref
                    .read(audioHandlerProvider)
                    .playQueue(
                      saved.queue,
                      initialIndex: saved.currentIndex,
                      startPosition: saved.position,
                    );
              }());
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
              progress: duration > 0
                  ? (saved.position.inMilliseconds / duration).clamp(0.0, 1.0)
                  : null,
              onTap: () {
                unawaited(() async {
                  if (!await _canPlayOffline(track)) {
                    if (mounted) setState(() {});
                    return;
                  }
                  if (!mounted) return;
                  await ref
                      .read(audioHandlerProvider)
                      .playQueue(
                        saved.queue,
                        initialIndex: saved.currentIndex,
                        startPosition: saved.position,
                      );
                }());
              },
              onLongPress: () => showTrackOptionsSheet(context, ref, track),
            ),
          ));
        }
      }
    }

    final inProgressPods = <({AudioTrack ep, Duration pos, int updatedAt})>[];
    for (final ep in allEpisodes) {
      if (epStates[ep.id]?.played == true) continue;
      final rec = resumeMap[ep.id];
      final pos = rec?.position ?? ep.resumePosition;
      if (pos <= Duration.zero) continue;
      if (ep.duration > Duration.zero && pos >= ep.duration) continue;
      if (!_canContinue(ep)) continue;
      inProgressPods.add((ep: ep, pos: pos, updatedAt: rec?.updatedAt ?? 0));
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
            progress: dur > 0
                ? (p.pos.inMilliseconds / dur).clamp(0.0, 1.0)
                : null,
            onTap: () => unawaited(
              ref.read(audioHandlerProvider).playQueue([
                p.ep.copyWith(resumePosition: p.pos),
              ]),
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
              ref.read(audioHandlerProvider).playQueue([
                track.copyWith(resumePosition: savedPod.position),
              ]),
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

    final inProgressBooks = <({AlbumItem book, Duration pos, int updatedAt})>[];
    for (final b in books) {
      final rec = resumeMap[b.id];
      final pos = rec?.position ?? b.resumePosition;
      if (pos <= Duration.zero) continue;
      if (b.duration > Duration.zero && pos >= b.duration) continue;
      inProgressBooks.add((book: b, pos: pos, updatedAt: rec?.updatedAt ?? 0));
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
            progress: dur > 0
                ? (bk.pos.inMilliseconds / dur).clamp(0.0, 1.0)
                : null,
            onTap: () {
              unawaited(
                Navigator.push(
                  context,
                  buildZoomFadeRoute(AlbumDetailScreen(album: bk.book)),
                ),
              );
            },
            onLongPress: () {
              unawaited(
                showMediaContextMenu(
                  context,
                  ref,
                  MediaMenuTarget.album(bk.book),
                ),
              );
            },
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
              ref.read(audioHandlerProvider).playQueue([
                track.copyWith(resumePosition: savedBook.position),
              ]),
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
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final dlState = ref.watch(downloadsProvider);
    final allPodcasts = ref.watch(podcastsProvider);
    final podcasts = allPodcasts
        .where(
          (s) => dlState.items.values.any(
            (d) =>
                d.kind == MediaKind.podcast &&
                (d.artist.toLowerCase() == s.title.toLowerCase() ||
                    (d.album?.toLowerCase() == s.title.toLowerCase())),
          ),
        )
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
      final title = (d.album != null && d.album!.isNotEmpty)
          ? d.album!
          : d.title;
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
      final title = (d.album != null && d.album!.isNotEmpty)
          ? d.album!
          : d.title;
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
    final showMusic =
        settings.showMusic &&
        (activeFilter == _HomeFilter.all ||
            (musicTab && activeOfflineMood == null));
    final showBooks =
        settings.showAudiobooks &&
        (activeFilter == _HomeFilter.all || activeFilter == _HomeFilter.books);
    final showPodcasts =
        settings.showPodcasts &&
        (activeFilter == _HomeFilter.all ||
            activeFilter == _HomeFilter.podcasts);

    final hasVisible =
        musicTab ||
        (showMusic &&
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
                Text(
                  l10n.homeNoDownloadedItems,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.homeOfflineEmptyHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                LiquidGlassButton(
                  enabled: liquidGlass,
                  style: LiquidGlassButtonStyle.tonal,
                  icon: const Icon(Icons.cloud_off_rounded),
                  label: Text(l10n.homeTurnOffOfflineMode),
                  onPressed: () {
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .update(settings.copyWith(offlineMode: false)),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    final showDownloadedEpisodes =
        showPodcasts && downloadedEpisodes.isNotEmpty;
    final epStates = showDownloadedEpisodes
        ? (ref.watch(episodeStatesProvider).value ??
              const <String, EpisodeStateRecord>{})
        : const <String, EpisodeStateRecord>{};

    return SliverMainAxisGroup(
      slivers: [
        SliverList(
          delegate: SliverChildListDelegate([
            if (_filter == _HomeFilter.all) _continueListening(),
            if (musicTab) ..._musicControls(context, offline: true),
            if (showMusic && musicTracks.isNotEmpty) ...[
              _SectionTitle(l10n.homeDownloadedMusic),
              _TrackPagerGrid(tracks: musicTracks),
            ],
            if (showMusic && downloadedAlbums.isNotEmpty) ...[
              _SectionTitle(l10n.homeDownloadedAlbums),
              _SquareAlbumCarousel(albums: downloadedAlbums),
            ],
            if (showBooks && downloadedBooks.isNotEmpty) ...[
              _SectionTitle(l10n.homeDownloadedBooks),
              _BookRectCarousel(books: downloadedBooks),
            ],
            if (showPodcasts && podcasts.isNotEmpty) ...[
              _SectionTitle(l10n.homeYourShows),
              _PodcastShowsCarousel(
                shows: podcasts,
                inboxEpisodes: downloadedEpisodes,
              ),
            ],
            if (showDownloadedEpisodes)
              _SectionTitle(l10n.homeDownloadedEpisodes),
          ]),
        ),
        if (showDownloadedEpisodes)
          SliverList.builder(
            itemCount: downloadedEpisodes.length,
            itemBuilder: (context, i) {
              final ep = downloadedEpisodes[i];
              return PodcastEpisodeTile(
                keyPrefix: 'home_dl_pod_$i',
                episode: ep,
                isPlayed: epStates[ep.id]?.played ?? false,
                isDownloaded: true,
              );
            },
          ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: AppSpacing.playerBottomClearance + bottomInset,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyBanner(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = watchLiquidGlassUi(ref);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: LiquidGlassCard(
        enabled: liquidGlass,
        fallbackColor: scheme.surfaceContainerHigh,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    l10n.homeWelcomeTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                LiquidGlassIconButton(
                  enabled: liquidGlass,
                  visualSize: 34,
                  iconSize: 18,
                  tooltip: l10n.commonClose,
                  icon: Icons.close_rounded,
                  onPressed: () {
                    setState(() => _welcomeDismissed = true);
                    unawaited(
                      ref
                          .read(appStorageProvider)
                          .saveWelcomeBannerDismissed(true),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.homeWelcomeBody,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            LiquidGlassButton(
              enabled: liquidGlass,
              onPressed: widget.onOpenLogin,
              icon: const Icon(Icons.dns_rounded),
              label: Text(l10n.homeConnectJellyfin),
            ),
          ],
        ),
      ),
    );
  }
}
