import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/podcasts/podcast_service.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/external_links.dart';
import '../widgets/playing_indicator.dart';

class AlbumDetailScreen extends ConsumerStatefulWidget {
  const AlbumDetailScreen({super.key, required this.album, this.heroTag});

  final AlbumItem album;
  final String? heroTag;

  @override
  ConsumerState<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends ConsumerState<AlbumDetailScreen> {
  List<AudioTrack>? _tracks;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTracks();
  }

  Future<void> _loadTracks() async {
    final db = ref.read(libraryDbProvider);
    final jf = ref.read(jellyfinClientProvider);
    final cached =
        await db.getAlbumTracks(widget.album.id, headers: jf.streamHeaders);
    if (cached.isNotEmpty && mounted) {
      setState(() {
        _tracks = cached;
        _loading = false;
      });
    }
    try {
      final fresh = await jf.getAlbumTracks(
        widget.album.id,
        kind: widget.album.kind,
      );
      unawaited(db.upsertTracks(fresh));
      if (mounted) {
        setState(() {
          _tracks = fresh;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final artScheme =
        ref.watch(albumArtSchemeProvider(widget.album.artworkUrl)).value;
    final playback = ref.watch(playbackProvider);
    final headerTint = artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35);
    final tracks = _tracks ?? const <AudioTrack>[];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            actions: [
              if (tracks.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.download_for_offline_outlined),
                  tooltip: 'Download all',
                  onPressed: () {
                    final cap = ref.read(settingsProvider).smartDownloadCapMb;
                    ref
                        .read(downloadManagerProvider)
                        .downloadTracks(tracks, maxCapMb: cap);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Downloading ${tracks.length} tracks...'),
                      ),
                    );
                  },
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      headerTint,
                      Theme.of(context).colorScheme.surface,
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 44, 20, 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Hero(
                          tag: widget.heroTag ?? 'album_art_${widget.album.id}',
                          child: ArtworkImage(
                            url: highResArtworkUrl(widget.album.artworkUrl),
                            size: 164,
                            radius: 12,
                            kind: widget.album.kind,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.album.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: widget.album.artistId != null
                              ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => ArtistDetailScreen(
                                        artist: ArtistItem(
                                          id: widget.album.artistId!,
                                          name: widget.album.artist,
                                        ),
                                      ),
                                    ),
                                  )
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            child: Text(
                              '${widget.album.artist}${widget.album.year != null ? ' • ${widget.album.year}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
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
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: tracks.isEmpty
                          ? null
                          : () => ref
                              .read(audioHandlerProvider)
                              .playQueue(tracks, initialIndex: 0),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        widget.album.kind == MediaKind.audiobook
                            ? 'Listen'
                            : 'Play',
                      ),
                    ),
                  ),
                  if (widget.album.kind == MediaKind.music) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: tracks.isEmpty
                            ? null
                            : () {
                                final shuffled = List<AudioTrack>.from(tracks)
                                  ..shuffle();
                                ref
                                    .read(audioHandlerProvider)
                                    .playQueue(shuffled, initialIndex: 0);
                              },
                        icon: const Icon(Icons.shuffle_rounded),
                        label: const Text('Shuffle'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_loading && tracks.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else
            SliverList.builder(
              itemCount: tracks.length,
              itemBuilder: (context, index) {
                final track = tracks[index];
                final isCurrent = playback.currentTrack?.id == track.id;
                return ListTile(
                  leading: SizedBox(
                    width: 32,
                    child: Center(
                      child: isCurrent
                          ? PlayingBarsIndicator(
                              isPlaying: playback.isPlaying,
                              size: 16,
                            )
                          : Text(
                              '${track.trackNumber ?? index + 1}',
                              style: const TextStyle(color: Colors.white54),
                            ),
                    ),
                  ),
                  title: Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent
                          ? Theme.of(context).colorScheme.primary
                          : null,
                      fontWeight: isCurrent ? FontWeight.w700 : null,
                    ),
                  ),
                  subtitle: Text(
                    formatDuration(track.duration),
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onPressed: () => showTrackOptionsSheet(context, ref, track),
                  ),
                  onTap: () => ref
                      .read(audioHandlerProvider)
                      .playQueue(tracks, initialIndex: index),
                );
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 150)),
        ],
      ),
    );
  }
}

class ArtistDetailScreen extends ConsumerStatefulWidget {
  const ArtistDetailScreen({super.key, required this.artist});

  final ArtistItem artist;

  @override
  ConsumerState<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends ConsumerState<ArtistDetailScreen> {
  late Future<List<Object>> _dataFuture;

  @override
  void initState() {
    super.initState();
    final jf = ref.read(jellyfinClientProvider);
    final disc = ref.read(discoveryServiceProvider);
    _dataFuture = Future.wait([
      jf.getArtistTopTracks(widget.artist.id),
      jf.getArtistAlbums(widget.artist.id),
      jf.getSimilarArtists(widget.artist.id),
      disc.searchAlbumsForArtist(widget.artist.name),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final ownedArtists = ref.watch(artistsProvider).value ?? const <ArtistItem>[];
    return Scaffold(
      appBar: AppBar(title: Text(widget.artist.name)),
      body: FutureBuilder<List<Object>>(
        future: _dataFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final tracks = (snap.data?[0] as List<AudioTrack>?) ?? [];
          final ownedAlbums = (snap.data?[1] as List<AlbumItem>?) ?? [];
          final similarArtists = (snap.data?[2] as List<ArtistItem>?) ?? [];
          final discoveredAlbums = (snap.data?[3] as List<AlbumItem>?) ?? [];

          final ownedTitles =
              ownedAlbums.map((a) => a.title.toLowerCase()).toSet();
          final unownedAlbums = discoveredAlbums
              .where((a) => !ownedTitles.contains(a.title.toLowerCase()))
              .toList();
          final allAlbums = [...ownedAlbums, ...unownedAlbums];

          return ListView(
            padding: const EdgeInsets.only(bottom: 150),
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    ArtworkImage(
                      url: widget.artist.artworkUrl,
                      size: 84,
                      circular: true,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.artist.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: tracks.isEmpty
                                ? null
                                : () => ref
                                    .read(audioHandlerProvider)
                                    .playQueue(tracks),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play Top Songs'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (tracks.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    'Songs',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                for (var i = 0; i < tracks.length.clamp(0, 8); i++)
                  ListTile(
                    leading: ArtworkImage(url: tracks[i].artworkUrl, size: 46),
                    title: Text(
                      tracks[i].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(tracks[i].album ?? ''),
                    trailing: IconButton(
                      icon: const Icon(Icons.more_vert_rounded, size: 20),
                      onPressed: () =>
                          showTrackOptionsSheet(context, ref, tracks[i]),
                    ),
                    onTap: () => ref
                        .read(audioHandlerProvider)
                        .playQueue(tracks, initialIndex: i),
                  ),
              ],
              if (allAlbums.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 10),
                  child: Text(
                    'Albums',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                SizedBox(
                  height: 205,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: allAlbums.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final album = allAlbums[i];
                      final isUnowned = album.id.startsWith('unowned_album:');
                      final tag = 'artist_album_${album.id}';
                      return Opacity(
                        opacity: isUnowned ? 0.45 : 1.0,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: isUnowned
                              ? () => ExternalLinks.openYouTubeMusic(
                                    '${album.title} ${album.artist}',
                                  )
                              : () => Navigator.push(
                                    context,
                                    buildZoomFadeRoute(
                                      AlbumDetailScreen(
                                        album: album,
                                        heroTag: tag,
                                      ),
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
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  album.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (album.year != null)
                                  Text(
                                    '${album.year}${isUnowned ? ' • Not in library' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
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
              if (similarArtists.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 20, 16, 10),
                  child: Text(
                    'Similar Artists',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                SizedBox(
                  height: 150,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: similarArtists.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, i) {
                      final sim = similarArtists[i];
                      final hasMusic = ownedArtists.isEmpty ||
                          ownedArtists.any((a) => a.id == sim.id);
                      return Opacity(
                        opacity: hasMusic ? 1.0 : 0.45,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: hasMusic
                              ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          ArtistDetailScreen(artist: sim),
                                    ),
                                  )
                              : () => ExternalLinks.openYouTubeMusic(sim.name),
                          child: SizedBox(
                            width: 108,
                            child: Column(
                              children: [
                                ArtworkImage(
                                  url: sim.artworkUrl,
                                  size: 98,
                                  circular: true,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  sim.name,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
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
            ],
          );
        },
      ),
    );
  }
}

class FavoritesDetailScreen extends ConsumerWidget {
  const FavoritesDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(favoritesProvider);
    final playback = ref.watch(playbackProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liked Music'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(favoritesProvider.notifier).refresh(),
          ),
        ],
      ),
      body: tracks.isEmpty
          ? const Center(
              child: Text('Tap the heart on any song to add it to Liked Music.'),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 160),
              itemCount: tracks.length,
              itemBuilder: (context, i) {
                final track = tracks[i];
                final isCurrent = playback.currentTrack?.id == track.id;
                return ListTile(
                  leading: ArtworkImage(url: track.artworkUrl, size: 48),
                  title: Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent
                          ? Theme.of(context).colorScheme.primary
                          : null,
                      fontWeight: isCurrent ? FontWeight.w700 : null,
                    ),
                  ),
                  subtitle: Text(track.artist, maxLines: 1),
                  trailing: IconButton(
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onPressed: () => showTrackOptionsSheet(context, ref, track),
                  ),
                  onTap: () => ref
                      .read(audioHandlerProvider)
                      .playQueue(tracks, initialIndex: i),
                );
              },
            ),
    );
  }
}

class PlaylistDetailScreen extends ConsumerStatefulWidget {
  const PlaylistDetailScreen({super.key, required this.playlist});

  final PlaylistItem playlist;

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  late Future<List<AudioTrack>> _tracksFuture;

  @override
  void initState() {
    super.initState();
    _tracksFuture =
        ref.read(jellyfinClientProvider).getPlaylistTracks(widget.playlist.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.playlist.name)),
      body: FutureBuilder<List<AudioTrack>>(
        future: _tracksFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final tracks = snap.data ?? [];
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 150),
            itemCount: tracks.length,
            itemBuilder: (context, i) {
              final track = tracks[i];
              return ListTile(
                leading: ArtworkImage(url: track.artworkUrl, size: 48),
                title: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(track.artist, maxLines: 1),
                trailing: IconButton(
                  icon: const Icon(Icons.more_vert_rounded, size: 20),
                  onPressed: () => showTrackOptionsSheet(context, ref, track),
                ),
                onTap: () => ref
                    .read(audioHandlerProvider)
                    .playQueue(tracks, initialIndex: i),
              );
            },
          );
        },
      ),
    );
  }
}

class PodcastDetailScreen extends ConsumerStatefulWidget {
  const PodcastDetailScreen({super.key, required this.show});

  final PodcastShow show;

  @override
  ConsumerState<PodcastDetailScreen> createState() =>
      _PodcastDetailScreenState();
}

class _PodcastDetailScreenState extends ConsumerState<PodcastDetailScreen> {
  late Future<PodcastFeedResult> _feedFuture;

  @override
  void initState() {
    super.initState();
    _feedFuture =
        ref.read(podcastServiceProvider).fetchFeed(widget.show.feedUrl);
  }

  void _showPodcastSettings() {
    final storage = ref.read(appStorageProvider);
    var cfg = storage.loadShowSettings(widget.show.feedUrl);
    var autoDl = (cfg['autoDownload'] as bool?) ?? false;
    var autoInbox = (cfg['autoAddToInbox'] as bool?) ?? true;
    var speed = (cfg['defaultSpeed'] as num?)?.toDouble() ?? 1.0;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(
                    '${widget.show.title} Settings',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                SwitchListTile(
                  title: const Text('Auto-download new episodes'),
                  value: autoDl,
                  onChanged: (v) async {
                    setSheetState(() => autoDl = v);
                    await storage.saveShowSettings(
                      widget.show.feedUrl,
                      autoDownload: v,
                    );
                  },
                ),
                SwitchListTile(
                  title: const Text('Auto-add new episodes to Inbox'),
                  value: autoInbox,
                  onChanged: (v) async {
                    setSheetState(() => autoInbox = v);
                    await storage.saveShowSettings(
                      widget.show.feedUrl,
                      autoAddToInbox: v,
                    );
                    ref.invalidate(podcastInboxProvider);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Default playback speed',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((s) {
                          return ChoiceChip(
                            label: Text('${s}x'),
                            selected: (speed - s).abs() < 0.01,
                            onSelected: (_) async {
                              setSheetState(() => speed = s);
                              await storage.saveShowSettings(
                                widget.show.feedUrl,
                                defaultSpeed: s,
                              );
                            },
                          );
                        }).toList(),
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

  @override
  Widget build(BuildContext context) {
    final subs = ref.watch(podcastsProvider);
    final isSubscribed = subs.any((s) => s.feedUrl == widget.show.feedUrl);
    final storage = ref.watch(appStorageProvider);
    final dlState = ref.watch(downloadsProvider);
    final hiddenInbox = storage.loadInboxHidden();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.show.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Podcast settings',
            onPressed: _showPodcastSettings,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonal(
              onPressed: () {
                final notifier = ref.read(podcastsProvider.notifier);
                if (isSubscribed) {
                  notifier.unsubscribe(widget.show.feedUrl);
                } else {
                  notifier.subscribe(widget.show);
                }
              },
              child: Text(isSubscribed ? 'Subscribed' : 'Subscribe'),
            ),
          ),
        ],
      ),
      body: FutureBuilder<PodcastFeedResult>(
        future: _feedFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Could not load RSS feed:\n${snap.error}'),
              ),
            );
          }
          final feed = snap.data!;
          final episodes = feed.episodes;

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 150),
            itemCount: episodes.length + 1,
            separatorBuilder: (_, _) => const Divider(height: 20),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ArtworkImage(
                      url: feed.show.artworkUrl ?? widget.show.artworkUrl,
                      size: 96,
                      radius: 14,
                      kind: MediaKind.podcast,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            feed.show.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (feed.show.author.isNotEmpty)
                            Text(
                              feed.show.author,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          if (feed.show.description != null &&
                              feed.show.description!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              feed.show.description!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              }

              final ep = episodes[index - 1];
              final savedPos = storage.getResumePosition(ep.id);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => ref
                    .read(audioHandlerProvider)
                    .playQueue(episodes, initialIndex: index - 1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ep.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      if (ep.description != null &&
                          ep.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          ep.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white60,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.play_circle_filled_rounded,
                            size: 22,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              savedPos > const Duration(seconds: 5)
                                  ? 'Resume ${formatDuration(savedPos)} / ${formatDuration(ep.duration)}'
                                  : (ep.duration > Duration.zero
                                      ? formatDuration(ep.duration)
                                      : 'Play episode'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              dlState.isDownloaded(ep.id)
                                  ? Icons.download_done_rounded
                                  : Icons.download_outlined,
                              size: 20,
                            ),
                            tooltip: dlState.isDownloaded(ep.id)
                                ? 'Remove download'
                                : 'Download episode',
                            onPressed: () {
                              final mgr = ref.read(downloadManagerProvider);
                              if (dlState.isDownloaded(ep.id)) {
                                mgr.deleteDownload(ep.id);
                              } else {
                                mgr.downloadTrack(
                                  ep,
                                  maxCapMb: ref
                                      .read(settingsProvider)
                                      .smartDownloadCapMb,
                                );
                              }
                            },
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              hiddenInbox.contains(ep.id)
                                  ? Icons.inbox_outlined
                                  : Icons.inbox_rounded,
                              size: 20,
                              color: hiddenInbox.contains(ep.id)
                                  ? Theme.of(context).colorScheme.onSurfaceVariant
                                  : Theme.of(context).colorScheme.primary,
                            ),
                            tooltip: hiddenInbox.contains(ep.id)
                                ? 'Add to Inbox'
                                : 'Remove from Inbox',
                            onPressed: () async {
                              await storage.setEpisodeInInbox(
                                ep.id,
                                hiddenInbox.contains(ep.id),
                              );
                              ref.invalidate(podcastInboxProvider);
                              if (mounted) setState(() {});
                            },
                          ),
                        ],
                      ),
                    ],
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
