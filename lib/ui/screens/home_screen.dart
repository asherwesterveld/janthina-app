import 'dart:async';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/plugin/janthina_plugin_client.dart' show MixCardItem;
import '../../core/providers/app_providers.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/edge_safe_dismissible.dart';
import '../widgets/external_links.dart';
import 'detail_screens.dart';
import 'details/smart_mix_screen.dart';
import 'dislikes_screen.dart';
import 'logs_screen.dart';
import 'media_requests_screen.dart';
import 'settings_screen.dart';

enum _HomeFilter { all, music, books, podcasts }

double _shelfItemWidth(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return ((w - 32 - 24) / 3.25).clamp(94.0, 132.0);
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.onOpenLogin});

  final VoidCallback onOpenLogin;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _HomeFilter _filter = _HomeFilter.all;

  void _showAccountSheet(BuildContext context) {
    final session = ref.read(authProvider);
    final caps = ref.read(pluginCapabilitiesProvider).value;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (_, cRef, _) {
          final settings = cRef.watch(settingsProvider);
          final scheme = Theme.of(ctx).colorScheme;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      child: Text(
                        session != null && session.username.isNotEmpty
                            ? session.username[0].toUpperCase()
                            : 'J',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    title: Text(
                      session != null
                          ? '${session.username} @ ${session.serverName ?? 'Jellyfin'}'
                          : 'Not connected',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      settings.offlineMode
                          ? 'Offline mode active'
                          : (session != null ? 'Connected' : 'Local podcasts only'),
                    ),
                  ),
                  const Divider(height: 12),
                  SwitchListTile(
                    secondary: Icon(
                      Icons.cloud_off_rounded,
                      color: settings.offlineMode ? scheme.primary : null,
                    ),
                    title: const Text('Offline mode'),
                    subtitle: const Text('Show downloaded items only'),
                    value: settings.offlineMode,
                    onChanged: (v) {
                      cRef
                          .read(settingsProvider.notifier)
                          .update(settings.copyWith(offlineMode: v));
                    },
                  ),
                  if (caps?.features.mediaRequests == true)
                    ListTile(
                      leading: const Icon(Icons.add_circle_outline_rounded),
                      title: const Text('My requests'),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const MediaRequestsScreen(),
                          ),
                        );
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.thumb_down_outlined),
                    title: const Text('My dislikes'),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const DislikesScreen(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('Settings'),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.article_outlined),
                    title: const Text('App logs'),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const LogsScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 12),
                  if (session != null)
                    ListTile(
                      leading: const Icon(Icons.logout_rounded),
                      title: const Text('Sign out'),
                      onTap: () {
                        Navigator.pop(ctx);
                        ref.read(authProvider.notifier).logout();
                      },
                    )
                  else
                    ListTile(
                      leading: const Icon(Icons.dns_rounded),
                      title: const Text('Connect Jellyfin server'),
                      onTap: () {
                        Navigator.pop(ctx);
                        widget.onOpenLogin();
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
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
            snap: true,
            automaticallyImplyLeading: false,
            titleSpacing: 16,
            title: Row(
              children: [
                GestureDetector(
                  onTap: () => _showAccountSheet(context),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: offlineMode
                                ? scheme.primary
                                : Colors.transparent,
                            width: 1.8,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: scheme.primaryContainer,
                          child: Text(
                            session != null && session.username.isNotEmpty
                                ? session.username[0].toUpperCase()
                                : 'J',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                      if (offlineMode)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: scheme.surface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scheme.primary,
                              ),
                            ),
                            child: Icon(
                              Icons.cloud_off_rounded,
                              size: 10,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in const [
                          (_HomeFilter.all, 'All'),
                          (_HomeFilter.music, 'Music'),
                          (_HomeFilter.books, 'Books'),
                          (_HomeFilter.podcasts, 'Podcasts'),
                        ]) ...[
                          ChoiceChip(
                            label: Text(entry.$2),
                            selected: _filter == entry.$1,
                            showCheckmark: false,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) =>
                                setState(() => _filter = entry.$1),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (offlineMode)
            _buildOfflineSliver(context)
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
    final allBooks = ref.watch(audiobooksProvider).value ?? data.audiobooks;

    if (_filter == _HomeFilter.music) {
      return SliverList(
        delegate: SliverChildListDelegate([
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: _QuickLaunchCard(
                    icon: Icons.shuffle_rounded,
                    label: 'Shuffle All',
                    onTap: () => unawaited(_shuffleAllMusic(data)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickLaunchCard(
                    icon: Icons.album_rounded,
                    label: 'Random Album',
                    onTap: () => unawaited(_playRandomAlbum(data)),
                  ),
                ),
              ],
            ),
          ),
          _ForYouGridSection(quickPicks: data.quickPicks),
          const _NewReleasesSection(),
          if (data.latestAlbums.isNotEmpty) ...[
            const _SectionTitle('Recent music additions'),
            _SquareAlbumCarousel(albums: data.latestAlbums),
          ],
          const SizedBox(height: 160),
        ]),
      );
    }

    if (_filter == _HomeFilter.books) {
      final inProgressBooks = allBooks
          .where((b) => b.resumePosition > Duration.zero)
          .toList();
      final unstartedBooks = allBooks
          .where((b) => b.resumePosition == Duration.zero)
          .toList();
      final suggestions = unstartedBooks.isNotEmpty
          ? (List<AlbumItem>.from(unstartedBooks)..shuffle(math.Random(7)))
              .take(12)
              .toList()
          : allBooks.take(12).toList();

      return SliverList(
        delegate: SliverChildListDelegate([
          if (inProgressBooks.isNotEmpty) ...[
            const _SectionTitle('Continue listening'),
            _BookRectCarousel(
              books: inProgressBooks,
              showProgress: true,
            ),
          ],
          if (suggestions.isNotEmpty) ...[
            const _SectionTitle('Book suggestions'),
            _BookRectCarousel(books: suggestions),
          ],
          if (allBooks.isNotEmpty) ...[
            const _SectionTitle('Recent book additions'),
            _BookRectCarousel(books: allBooks),
          ],
          const SizedBox(height: 160),
        ]),
      );
    }

    if (_filter == _HomeFilter.podcasts) {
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
          const _SectionTitle('Podcast inbox'),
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
              _PodcastInboxRow(
                episode: inboxEpisodes[i],
                allEpisodes: inboxEpisodes,
                index: i,
              ),
          const SizedBox(height: 160),
        ]),
      );
    }

    // Default: _HomeFilter.all
    final continueCards = _buildAllContinueItems(data, allBooks, inboxEpisodes);
    return SliverList(
      delegate: SliverChildListDelegate([
        if (session == null && podcasts.isEmpty) _buildEmptyBanner(context),
        if (continueCards.isNotEmpty) ...[
          const _SectionTitle('Continue listening'),
          _ContinueListeningRow(items: continueCards),
        ],
        _ForYouGridSection(quickPicks: data.quickPicks),
        if (podcasts.isNotEmpty && inboxEpisodes.isNotEmpty) ...[
          _SectionTitle(
            'Podcast inbox',
            onTap: () => setState(() => _filter = _HomeFilter.podcasts),
          ),
          _TrackPagerGrid(
            tracks: inboxEpisodes,
            isPodcastInbox: true,
          ),
        ],
        const _NewReleasesSection(),
        if (data.latestAlbums.isNotEmpty) ...[
          const _SectionTitle('Recent music additions'),
          _SquareAlbumCarousel(albums: data.latestAlbums),
        ],
        if (data.audiobooks.isNotEmpty) ...[
          const _SectionTitle('Recent books'),
          _BookRectCarousel(books: data.audiobooks),
        ],
        const SizedBox(height: 160),
      ]),
    );
  }

  List<_ContinueItem> _buildAllContinueItems(
    HomeFeedData data,
    List<AlbumItem> books,
    List<AudioTrack> inboxEpisodes,
  ) {
    final items = <_ContinueItem>[];
    final current = ref.watch(playbackProvider.select((s) => s.currentTrack));

    // 1. Music item
    if (current != null && current.kind == MediaKind.music) {
      items.add(
        _ContinueItem(
          title: current.title,
          subtitle: current.artist,
          artworkUrl: current.artworkUrl,
          kind: MediaKind.music,
          progress: current.duration.inMilliseconds > 0
              ? (ref.read(playbackPositionProvider).inMilliseconds /
                      current.duration.inMilliseconds)
                  .clamp(0.0, 1.0)
              : 0.35,
          onTap: () => ref.read(audioHandlerProvider).play(),
        ),
      );
    } else if (data.quickPicks.isNotEmpty) {
      final t = data.quickPicks.first;
      items.add(
        _ContinueItem(
          title: t.title,
          subtitle: t.artist,
          artworkUrl: t.artworkUrl,
          kind: MediaKind.music,
          progress: 0.0,
          onTap: () => unawaited(playTrackWithRadio(ref, t)),
        ),
      );
    }

    // 2. Book item
    final resumeBook = data.continueListening.cast<AudioTrack?>().firstWhere(
          (t) => t!.kind == MediaKind.audiobook,
          orElse: () => null,
        );
    if (resumeBook != null) {
      final prog = resumeBook.duration.inMilliseconds > 0
          ? (resumeBook.resumePosition.inMilliseconds /
                  resumeBook.duration.inMilliseconds)
              .clamp(0.0, 1.0)
          : 0.0;
      items.add(
        _ContinueItem(
          title: resumeBook.title,
          subtitle: resumeBook.artist,
          artworkUrl: resumeBook.artworkUrl,
          kind: MediaKind.audiobook,
          progress: prog,
          onTap: () => ref.read(audioHandlerProvider).playSingle(resumeBook),
        ),
      );
    } else if (books.isNotEmpty) {
      final inProg = books.cast<AlbumItem?>().firstWhere(
            (b) => b!.resumePosition > Duration.zero,
            orElse: () => books.first,
          );
      if (inProg != null) {
        final prog = inProg.duration.inMilliseconds > 0
            ? (inProg.resumePosition.inMilliseconds /
                    inProg.duration.inMilliseconds)
                .clamp(0.0, 1.0)
            : 0.0;
        items.add(
          _ContinueItem(
            title: inProg.title,
            subtitle: inProg.artist,
            artworkUrl: inProg.artworkUrl,
            kind: MediaKind.audiobook,
            progress: prog,
            onTap: () => Navigator.push(
              context,
              buildZoomFadeRoute(AlbumDetailScreen(album: inProg)),
            ),
          ),
        );
      }
    }

    // 3. Podcast item
    if (current != null && current.kind == MediaKind.podcast) {
      items.add(
        _ContinueItem(
          title: current.title,
          subtitle: current.artist,
          artworkUrl: current.artworkUrl,
          kind: MediaKind.podcast,
          progress: current.duration.inMilliseconds > 0
              ? (ref.read(playbackPositionProvider).inMilliseconds /
                      current.duration.inMilliseconds)
                  .clamp(0.0, 1.0)
              : 0.35,
          onTap: () => ref.read(audioHandlerProvider).play(),
        ),
      );
    } else if (inboxEpisodes.isNotEmpty) {
      final ep = inboxEpisodes.first;
      final saved = ref.read(audioHandlerProvider).getSavedResumePosition(ep.id);
      final prog = ep.duration.inMilliseconds > 0
          ? (saved.inMilliseconds / ep.duration.inMilliseconds).clamp(0.0, 1.0)
          : 0.0;
      items.add(
        _ContinueItem(
          title: ep.title,
          subtitle: ep.artist,
          artworkUrl: ep.artworkUrl,
          kind: MediaKind.podcast,
          progress: prog,
          onTap: () => ref.read(audioHandlerProvider).playQueue(
                inboxEpisodes,
              ),
        ),
      );
    }

    return items.take(3).toList();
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

    final showMusic =
        _filter == _HomeFilter.all || _filter == _HomeFilter.music;
    final showBooks =
        _filter == _HomeFilter.all || _filter == _HomeFilter.books;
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
            _PodcastInboxRow(
              episode: downloadedEpisodes[i],
              allEpisodes: downloadedEpisodes,
              index: i,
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
              const Text(
                'Connect your Jellyfin server for Music & Books, or head to Search to discover and subscribe to Podcasts.',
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
  });

  final String title;
  final String subtitle;
  final String? artworkUrl;
  final MediaKind kind;
  final double progress;
  final VoidCallback onTap;
}

class _ContinueListeningRow extends StatelessWidget {
  const _ContinueListeningRow({required this.items});

  final List<_ContinueItem> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final w = (MediaQuery.sizeOf(context).width - 32 - 20) / 3;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            SizedBox(
              width: w,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: items[i].onTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: w,
                        height: w,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ArtworkImage(
                              url: items[i].artworkUrl,
                              size: w,
                              radius: 0,
                              kind: items[i].kind,
                            ),
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: LinearProgressIndicator(
                                value: items[i].progress > 0
                                    ? items[i].progress
                                    : 0.05,
                                minHeight: 3,
                                backgroundColor: Colors.black38,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      items[i].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      items[i].subtitle,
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
          ],
        ],
      ),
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
    required this.onTap,
    this.onLongPress,
    this.artworkUrl,
    this.previewUrls = const [],
    this.accent,
    this.icon,
    this.circular = false,
  });

  final String title;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? artworkUrl;
  final List<String> previewUrls;
  final Color? accent;
  final IconData? icon;
  final bool circular;
}

class _ForYouGridSection extends ConsumerWidget {
  const _ForYouGridSection({required this.quickPicks});

  final List<AudioTrack> quickPicks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final pinned = ref.watch(pinnedItemsProvider);
    final hasSmartMixes = ref.watch(
          pluginCapabilitiesProvider.select((c) => c.value?.features.smartMixes),
        ) ==
        true;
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
          onLongPress: () async {
            await ref.read(pinnedItemsProvider.notifier).togglePin(p);
            if (context.mounted) {
              showAppToast(context, ref, 'Unpinned "${p.title}"');
            }
          },
        ),
      );
    }

    // 2. Smart Mixes (My Mix, On Repeat, etc.)
    final isDec = DateTime.now().month == 12;
    for (final card in mixCards) {
      if (card.id == 'christmas' && !isDec) continue;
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
    for (final t in quickPicks) {
      tiles.add(
        _ForYouTileData(
          title: t.title,
          artworkUrl: t.artworkUrl,
          onTap: () => unawaited(playTrackWithRadio(ref, t)),
          onLongPress: () => showTrackOptionsSheet(context, ref, t),
        ),
      );
    }

    if (tiles.isEmpty) return const SizedBox.shrink();

    final itemW = _shelfItemWidth(context);
    final cols = (tiles.length / 3).ceil();
    final rowH = itemW + 24;
    final totalH = rowH * 3 + 16;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('For You'),
        SizedBox(
          height: totalH,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: cols,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, colIdx) {
              final start = colIdx * 3;
              final end = (start + 3).clamp(0, tiles.length);
              final colTiles = tiles.sublist(start, end);
              return SizedBox(
                width: itemW,
                child: Column(
                  children: [
                    for (var r = 0; r < colTiles.length; r++) ...[
                      if (r > 0) const SizedBox(height: 8),
                      _ForYouCell(tile: colTiles[r], size: itemW),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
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
}

class _ForYouCell extends StatelessWidget {
  const _ForYouCell({required this.tile, required this.size});

  final _ForYouTileData tile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: tile.onTap,
      onLongPress: tile.onLongPress,
      child: SizedBox(
        width: size,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(tile.circular ? size / 2 : 10),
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
                        circular: tile.circular,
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
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tile.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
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
                  height: w + 46,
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

class _SquareAlbumCarousel extends StatelessWidget {
  const _SquareAlbumCarousel({required this.albums});

  final List<AlbumItem> albums;

  @override
  Widget build(BuildContext context) {
    final w = _shelfItemWidth(context);
    return SizedBox(
      height: w + 46,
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

class _BookRectCarousel extends StatelessWidget {
  const _BookRectCarousel({
    required this.books,
    this.showProgress = false,
  });

  final List<AlbumItem> books;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final w = _shelfItemWidth(context);
    final h = w * 1.48;
    return SizedBox(
      height: h + 46,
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
                                  minHeight: 3,
                                  backgroundColor: Colors.black38,
                                  color: scheme.primary,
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

class _PodcastShowsCarousel extends StatelessWidget {
  const _PodcastShowsCarousel({
    required this.shows,
    required this.inboxEpisodes,
  });

  final List<PodcastShow> shows;
  final List<AudioTrack> inboxEpisodes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final w = _shelfItemWidth(context);
    final counts = <String, int>{};
    for (final ep in inboxEpisodes) {
      final k = ep.artist.trim().toLowerCase();
      if (k.isNotEmpty) counts[k] = (counts[k] ?? 0) + 1;
    }

    return SizedBox(
      height: w + 46,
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

class _PodcastInboxRow extends ConsumerWidget {
  const _PodcastInboxRow({
    required this.episode,
    required this.allEpisodes,
    required this.index,
  });

  final AudioTrack episode;
  final List<AudioTrack> allEpisodes;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isDownloaded = ref.watch(
      downloadsProvider.select((s) => s.isDownloaded(episode.id)),
    );
    final dlProg = ref.watch(
      downloadProgressProvider.select((m) => m[episode.id]),
    );
    final shows = ref.read(podcastsProvider);
    final matchingShow = shows.cast<PodcastShow?>().firstWhere(
          (s) => s!.title.toLowerCase() == episode.artist.toLowerCase(),
          orElse: () => null,
        );
    final targetShow = matchingShow ??
        PodcastShow(
          feedUrl: episode.albumId ?? '',
          title: episode.artist.isNotEmpty ? episode.artist : 'Podcast',
          author: episode.artist,
          artworkUrl: episode.artworkUrl,
        );

    return EdgeSafeDismissible(
      key: ValueKey('home_pod_${episode.id}_$index'),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 16),
        color: scheme.primary.withValues(alpha: 0.22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.queue_play_next_rounded, color: scheme.primary),
            const SizedBox(width: 8),
            Text(
              'Play next',
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Colors.redAccent.withValues(alpha: 0.25),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Remove from Inbox',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.inbox_outlined, color: Colors.redAccent),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await ref.read(audioHandlerProvider).enqueueNext(episode);
          if (context.mounted) {
            showAppToast(context, ref, 'Playing "${episode.title}" next');
          }
          return false;
        }
        await ref.read(libraryDbProvider).setEpisodeInInbox(episode.id, false);
        ref.invalidate(podcastInboxProvider);
        if (context.mounted) {
          showAppToast(
            context,
            ref,
            'Removed "${episode.title}" from Inbox',
            actionLabel: 'Undo',
            onAction: () async {
              await ref
                  .read(libraryDbProvider)
                  .setEpisodeInInbox(episode.id, true);
              ref.invalidate(podcastInboxProvider);
            },
          );
        }
        return false;
      },
      child: ListTile(
        leading: ArtworkImage(
          url: episode.artworkUrl,
          size: 48,
          kind: MediaKind.podcast,
        ),
        title: Text(
          episode.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(episode.artist, maxLines: 1),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: dlProg != null
                  ? 'Cancel download'
                  : (isDownloaded ? 'Downloaded' : 'Download'),
              icon: dlProg != null
                  ? Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            value: dlProg,
                            strokeWidth: 2,
                          ),
                        ),
                        const Icon(Icons.close_rounded, size: 11),
                      ],
                    )
                  : Icon(
                      isDownloaded
                          ? Icons.download_done_rounded
                          : Icons.download_outlined,
                      size: 20,
                      color: isDownloaded ? scheme.primary : null,
                    ),
              onPressed: () {
                final mgr = ref.read(downloadManagerProvider);
                if (dlProg != null) {
                  unawaited(mgr.cancelDownload(episode.id));
                  showAppToast(context, ref, 'Download cancelled');
                } else if (isDownloaded) {
                  unawaited(mgr.deleteDownload(episode.id));
                } else {
                  unawaited(
                    mgr.downloadTrack(
                      episode,
                      maxCapMb: ref.read(settingsProvider).smartDownloadCapMb,
                    ),
                  );
                }
              },
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Episode info',
              icon: const Icon(Icons.info_outline_rounded, size: 20),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PodcastEpisodeDetailScreen(
                    episode: episode,
                    show: targetShow,
                  ),
                ),
              ),
            ),
          ],
        ),
        onTap: () => ref
            .read(audioHandlerProvider)
            .playQueue(allEpisodes, initialIndex: index),
      ),
    );
  }
}

class _TrackPagerGrid extends ConsumerWidget {
  const _TrackPagerGrid({
    required this.tracks,
    this.isPodcastInbox = false,
  });

  final List<AudioTrack> tracks;
  final bool isPodcastInbox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const rowsPerPage = 3;
    final pageCount = (tracks.length / rowsPerPage).ceil();
    return SizedBox(
      height: rowsPerPage * 69.0,
      child: PageView.builder(
        controller: PageController(viewportFraction: 0.88),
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
