import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/media_models.dart';
import '../../core/plugin/janthina_plugin_client.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';

class _WrappedSnapshot {
  const _WrappedSnapshot({
    required this.totalPlays,
    required this.estimatedMinutes,
    required this.completedPodcasts,
    required this.isPartialPeriod,
    required this.fromFallback,
    required this.topArtistArtwork,
    required this.topTracks,
    required this.topArtists,
    required this.topAlbums,
    required this.topPodcasts,
    required this.audiobooksInProgress,
  });

  final int totalPlays;
  final int estimatedMinutes;
  final int completedPodcasts;
  final bool isPartialPeriod;
  final bool fromFallback;
  final String? topArtistArtwork;
  final List<({String name, String? artist, int plays, AudioTrack? track})>
  topTracks;
  final List<({String name, int plays})> topArtists;
  final List<({String name, String artist, String? artworkUrl, int plays})>
  topAlbums;
  final List<
    ({
      String title,
      String? artworkUrl,
      int episodesFinished,
      int estimatedMinutes,
    })
  >
  topPodcasts;
  final List<({String title, String author, String? artworkUrl, double progress})>
  audiobooksInProgress;

  bool get isEmpty =>
      totalPlays == 0 &&
      completedPodcasts == 0 &&
      topPodcasts.isEmpty &&
      audiobooksInProgress.isEmpty;
}

class ListeningStatsScreen extends ConsumerStatefulWidget {
  const ListeningStatsScreen({super.key});

  @override
  ConsumerState<ListeningStatsScreen> createState() =>
      _ListeningStatsScreenState();
}

class _ListeningStatsScreenState extends ConsumerState<ListeningStatsScreen> {
  String _period = 'year';
  Future<_WrappedSnapshot>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _fetchWrapped();
  }

  Future<_WrappedSnapshot> _fetchWrapped() async {
    final offline = ref.read(settingsProvider).offlineMode;
    final db = ref.read(libraryDbProvider);
    final epStates = await db.getEpisodeStates();
    final completedPodcasts = epStates.values.where((s) => s.played).length;
    final podcasts = await db.getPodcasts();
    final allEps = await db.getAllCachedPodcastEpisodes();
    final resumeMap = await db.getAllResumePositions();
    final books = ref.read(audiobooksProvider).value ?? const <AlbumItem>[];

    // Aggregate podcast stats from finished and in-progress cached episodes.
    final showByTitle = {for (final s in podcasts) s.title.toLowerCase(): s};
    final podcastStats =
        <
          String,
          ({
            String title,
            String? artworkUrl,
            int episodesFinished,
            int minutes,
          })
        >{};
    for (final ep in allEps) {
      final played = epStates[ep.id]?.played ?? false;
      final resumePos = resumeMap[ep.id] ?? Duration.zero;
      if (!played && resumePos <= Duration.zero) continue;
      final show = showByTitle[ep.artist.toLowerCase()];
      final title = show?.title ?? ep.artist.trim();
      if (title.isEmpty) continue;
      final key = (show?.feedUrl ?? title).toLowerCase();
      final prev = podcastStats[key];
      final addedMins = played
          ? (ep.duration.inMinutes > 0 ? ep.duration.inMinutes : 30)
          : resumePos.inMinutes;
      podcastStats[key] = (
        title: prev?.title ?? title,
        artworkUrl: prev?.artworkUrl ?? show?.artworkUrl ?? ep.artworkUrl,
        episodesFinished: (prev?.episodesFinished ?? 0) + (played ? 1 : 0),
        minutes: (prev?.minutes ?? 0) + addedMins,
      );
    }
    final topPodcasts =
        podcastStats.values
            .map(
              (p) => (
                title: p.title,
                artworkUrl: p.artworkUrl,
                episodesFinished: p.episodesFinished,
                estimatedMinutes: p.minutes,
              ),
            )
            .toList()
          ..sort((a, b) {
            final cmp = b.episodesFinished.compareTo(a.episodesFinished);
            return cmp != 0
                ? cmp
                : b.estimatedMinutes.compareTo(a.estimatedMinutes);
          });

    // Aggregate audiobook progress from local resume positions.
    final audiobooksInProgress =
        <({String title, String author, String? artworkUrl, double progress})>[];
    for (final book in books) {
      final pos = resumeMap[book.id] ?? Duration.zero;
      if (pos <= Duration.zero) continue;
      final dur = book.duration;
      final progress = dur > Duration.zero
          ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
          : 0.0;
      audiobooksInProgress.add((
        title: book.title,
        author: book.artist,
        artworkUrl: book.artworkUrl,
        progress: progress,
      ));
    }
    audiobooksInProgress.sort((a, b) => b.progress.compareTo(a.progress));

    ListeningStatsResult? pluginStats;
    List<({AudioTrack track, int playCount})> jellyfinMostPlayed = const [];

    if (!offline && ref.read(authProvider) != null) {
      final results = await Future.wait<Object?>([
        ref
            .read(janthinaPluginClientProvider)
            .getListeningStats(period: _period)
            .catchError((_) => null),
        ref
            .read(jellyfinClientProvider)
            .getMostPlayedTracks()
            .catchError((_) => const <({AudioTrack track, int playCount})>[]),
      ]);
      pluginStats = results[0] as ListeningStatsResult?;
      jellyfinMostPlayed =
          results[1] as List<({AudioTrack track, int playCount})>;
    }

    List<({String name, String artist, String? artworkUrl, int plays})>
    aggregateAlbums(Iterable<({AudioTrack track, int playCount})> entries) {
      final albums =
          <String, ({String name, String artist, String? artworkUrl, int plays})>{};
      for (final entry in entries) {
        final albumName = entry.track.album?.trim() ?? '';
        if (albumName.isEmpty) continue;
        final key = (entry.track.albumId?.isNotEmpty == true)
            ? entry.track.albumId!
            : albumName.toLowerCase();
        final prev = albums[key];
        albums[key] = (
          name: prev?.name ?? albumName,
          artist: prev?.artist.isNotEmpty == true
              ? prev!.artist
              : entry.track.artist,
          artworkUrl: prev?.artworkUrl ?? entry.track.artworkUrl,
          plays: (prev?.plays ?? 0) + entry.playCount,
        );
      }
      final list = albums.values.toList()
        ..sort((a, b) => b.plays.compareTo(a.plays));
      return list.take(10).toList();
    }

    if (pluginStats != null && pluginStats.totalPlays > 0) {
      final trackLookup = {
        for (final entry in jellyfinMostPlayed) entry.track.id: entry.track,
      };
      final matchedEntries = [
        for (final t in pluginStats.topTracks)
          if (trackLookup[t.id] case final track?)
            (track: track, playCount: t.plays),
      ];
      final topAlbums = aggregateAlbums(
        matchedEntries.isNotEmpty ? matchedEntries : jellyfinMostPlayed,
      );
      final topArtistsList = [
        for (final a in pluginStats.topArtists.take(10))
          (name: a.name, plays: a.plays),
      ];
      final topArtistName = topArtistsList.isNotEmpty
          ? topArtistsList.first.name.toLowerCase()
          : '';
      String? topArtistArtwork;
      if (topArtistName.isNotEmpty) {
        for (final e in jellyfinMostPlayed) {
          if (e.track.artist.toLowerCase().contains(topArtistName) &&
              (e.track.artworkUrl?.isNotEmpty ?? false)) {
            topArtistArtwork = e.track.artworkUrl;
            break;
          }
        }
      }
      return _WrappedSnapshot(
        totalPlays: pluginStats.totalPlays,
        estimatedMinutes: pluginStats.estimatedMinutes,
        completedPodcasts: completedPodcasts,
        isPartialPeriod: pluginStats.isPartialPeriod,
        fromFallback: false,
        topArtistArtwork: topArtistArtwork,
        topTracks: [
          for (final t in pluginStats.topTracks.take(10))
            (
              name: t.name,
              artist: trackLookup[t.id]?.artist,
              plays: t.plays,
              track: trackLookup[t.id],
            ),
        ],
        topArtists: topArtistsList,
        topAlbums: topAlbums,
        topPodcasts: topPodcasts.take(10).toList(),
        audiobooksInProgress: audiobooksInProgress.take(10).toList(),
      );
    }

    // Fallback: aggregate directly from Jellyfin UserData.PlayCount so the
    // screen is meaningful even without plugin telemetry history.
    final artistCounts = <String, int>{};
    final artistArt = <String, String?>{};
    var totalPlays = 0;
    var totalSeconds = 0;
    for (final entry in jellyfinMostPlayed) {
      totalPlays += entry.playCount;
      final secs = entry.track.duration.inSeconds;
      totalSeconds += (secs > 0 ? secs : 210) * entry.playCount;
      final artist = entry.track.artist.trim();
      if (artist.isNotEmpty) {
        artistCounts[artist] = (artistCounts[artist] ?? 0) + entry.playCount;
        artistArt[artist] ??= entry.track.artworkUrl;
      }
    }
    final topArtists =
        artistCounts.entries
            .map((e) => (name: e.key, plays: e.value))
            .toList()
          ..sort((a, b) => b.plays.compareTo(a.plays));

    return _WrappedSnapshot(
      totalPlays: totalPlays,
      estimatedMinutes: (totalSeconds / 60).round(),
      completedPodcasts: completedPodcasts,
      isPartialPeriod: false,
      fromFallback: true,
      topArtistArtwork: topArtists.isNotEmpty
          ? artistArt[topArtists.first.name]
          : null,
      topTracks: [
        for (final entry in jellyfinMostPlayed.take(10))
          (
            name: entry.track.title,
            artist: entry.track.artist,
            plays: entry.playCount,
            track: entry.track,
          ),
      ],
      topArtists: topArtists.take(10).toList(),
      topAlbums: aggregateAlbums(jellyfinMostPlayed),
      topPodcasts: topPodcasts.take(10).toList(),
      audiobooksInProgress: audiobooksInProgress.take(10).toList(),
    );
  }

  String _formatMinutes(int minutes) {
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m > 0 ? '${h}h ${m}m' : '${h}h';
    }
    return '${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final scheme = Theme.of(context).colorScheme;
    final year = DateTime.now().year;

    final periodTitle = switch (_period) {
      'month' => 'Last 30 Days',
      'all' => 'All Time',
      _ => '$year Wrapped',
    };

    return Scaffold(
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.statsTitle),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: LiquidGlassSegmentedControl<String>(
              enabled: liquidGlass,
              segments: [
                LiquidGlassSegment(
                  value: 'month',
                  label: l10n.statsPeriodMonth,
                ),
                LiquidGlassSegment(value: 'year', label: l10n.statsPeriodYear),
                LiquidGlassSegment(value: 'all', label: l10n.statsPeriodAll),
              ],
              selected: _period,
              onChanged: (next) {
                setState(() {
                  _period = next;
                  _load();
                });
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<_WrappedSnapshot>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final stats = snap.data;
                if (stats == null || stats.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.statsEmpty,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  );
                }

                final topTrack = stats.topTracks.isNotEmpty
                    ? stats.topTracks.first
                    : null;
                final topArtist = stats.topArtists.isNotEmpty
                    ? stats.topArtists.first
                    : null;
                final maxArtistPlays = stats.topArtists.isNotEmpty
                    ? stats.topArtists.first.plays
                    : 1;

                return RefreshIndicator(
                  onRefresh: () async {
                    setState(_load);
                    await _future;
                  },
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      120 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      // Hero Wrapped card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              scheme.primary,
                              Color.lerp(
                                scheme.primary,
                                scheme.secondary,
                                0.65,
                              )!,
                            ],
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              periodTitle.toUpperCase(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                color: scheme.onPrimary.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _formatMinutes(stats.estimatedMinutes),
                              style: Theme.of(context).textTheme.displaySmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onPrimary,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'of listening across ${stats.totalPlays} plays'
                              '${stats.completedPodcasts > 0 ? ' • ${stats.completedPodcasts} podcast episodes finished' : ''}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: scheme.onPrimary.withValues(alpha: 0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (stats.isPartialPeriod)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            l10n.statsPartialNote,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      else if (stats.fromFallback && stats.totalPlays > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'Showing all-time play counts from your Jellyfin library. Detailed period tracking builds over time with the companion plugin.',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (topArtist != null ||
                          topTrack != null ||
                          stats.topAlbums.isNotEmpty ||
                          stats.topPodcasts.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Builder(
                          builder: (context) {
                            final featuredCards = <Widget>[
                              if (topArtist != null)
                                _FeaturedStatCard(
                                  liquidGlass: liquidGlass,
                                  label: '#1 ARTIST',
                                  title: topArtist.name,
                                  subtitle: '${topArtist.plays} plays',
                                  artworkUrl: stats.topArtistArtwork,
                                ),
                              if (stats.topAlbums.isNotEmpty)
                                _FeaturedStatCard(
                                  liquidGlass: liquidGlass,
                                  label: '#1 ALBUM',
                                  title: stats.topAlbums.first.name,
                                  subtitle:
                                      '${stats.topAlbums.first.plays} plays',
                                  artworkUrl: stats.topAlbums.first.artworkUrl,
                                ),
                              if (topTrack != null)
                                _FeaturedStatCard(
                                  liquidGlass: liquidGlass,
                                  label: '#1 TRACK',
                                  title: topTrack.name,
                                  subtitle: '${topTrack.plays} plays',
                                  artworkUrl: topTrack.track?.artworkUrl,
                                  onTap: topTrack.track == null
                                      ? null
                                      : () => unawaited(
                                          ref
                                              .read(audioHandlerProvider)
                                              .playQueue([topTrack.track!]),
                                        ),
                                ),
                              if (stats.topPodcasts.isNotEmpty)
                                _FeaturedStatCard(
                                  liquidGlass: liquidGlass,
                                  label: '#1 PODCAST',
                                  title: stats.topPodcasts.first.title,
                                  subtitle: stats
                                              .topPodcasts
                                              .first
                                              .episodesFinished >
                                          0
                                      ? '${stats.topPodcasts.first.episodesFinished} ep finished'
                                      : '${stats.topPodcasts.first.estimatedMinutes}m listened',
                                  artworkUrl:
                                      stats.topPodcasts.first.artworkUrl,
                                  kind: MediaKind.podcast,
                                ),
                            ];
                            return Column(
                              children: [
                                for (var i = 0; i < featuredCards.length; i += 2)
                                  Padding(
                                    padding: EdgeInsets.only(
                                      top: i == 0 ? 0 : 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(child: featuredCards[i]),
                                        if (i + 1 < featuredCards.length) ...[
                                          const SizedBox(width: 12),
                                          Expanded(child: featuredCards[i + 1]),
                                        ] else
                                          const Spacer(),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                      if (stats.topArtists.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          l10n.statsTopArtists,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < stats.topArtists.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      child: Text(
                                        '${i + 1}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: scheme.primary,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        stats.topArtists[i].name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${stats.topArtists[i].plays}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value:
                                        (stats.topArtists[i].plays /
                                                maxArtistPlays)
                                            .clamp(0.05, 1.0),
                                    minHeight: 6,
                                    backgroundColor:
                                        scheme.surfaceContainerHighest,
                                    color: scheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      if (stats.topAlbums.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Top Albums',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        for (final album in stats.topAlbums)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: ArtworkImage(
                              url: album.artworkUrl,
                              size: 42,
                            ),
                            title: Text(
                              album.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: album.artist.isNotEmpty
                                ? Text(
                                    album.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                : null,
                            trailing: Text(
                              '${album.plays}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                      ],
                      if (stats.topTracks.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          l10n.statsTopTracks,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        for (var i = 0; i < stats.topTracks.length; i++)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: stats.topTracks[i].track != null
                                ? ArtworkImage(
                                    url: stats.topTracks[i].track!.artworkUrl,
                                    size: 42,
                                  )
                                : SizedBox(
                                    width: 28,
                                    child: Center(
                                      child: Text(
                                        '${i + 1}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: scheme.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                            title: Text(
                              stats.topTracks[i].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle:
                                (stats.topTracks[i].artist ?? '').isNotEmpty
                                ? Text(
                                    stats.topTracks[i].artist!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                : null,
                            trailing: Text(
                              '${stats.topTracks[i].plays}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                            onTap: stats.topTracks[i].track == null
                                ? null
                                : () => unawaited(
                                    ref
                                        .read(audioHandlerProvider)
                                        .playQueue([stats.topTracks[i].track!]),
                                  ),
                          ),
                      ],
                      if (stats.topPodcasts.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Top Podcasts',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        for (final pod in stats.topPodcasts)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: ArtworkImage(
                              url: pod.artworkUrl,
                              size: 42,
                              kind: MediaKind.podcast,
                            ),
                            title: Text(
                              pod.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              pod.episodesFinished > 0
                                  ? '${pod.episodesFinished} finished • ${pod.estimatedMinutes}m'
                                  : '${pod.estimatedMinutes}m listened',
                            ),
                          ),
                      ],
                      if (stats.audiobooksInProgress.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Audiobooks',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        for (final book in stats.audiobooksInProgress)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: ArtworkImage(
                              url: book.artworkUrl,
                              size: 42,
                              kind: MediaKind.audiobook,
                            ),
                            title: Text(
                              book.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              book.author.isNotEmpty
                                  ? book.author
                                  : '${(book.progress * 100).round()}% complete',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(
                              '${(book.progress * 100).round()}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedStatCard extends StatelessWidget {
  const _FeaturedStatCard({
    required this.liquidGlass,
    required this.label,
    required this.title,
    required this.subtitle,
    required this.artworkUrl,
    this.kind = MediaKind.music,
    this.onTap,
  });

  final bool liquidGlass;
  final String label;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final MediaKind kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LiquidGlassCard(
      enabled: liquidGlass,
      enableBlur: false,
      fallbackColor: Theme.of(context).cardTheme.color,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          ArtworkImage(url: artworkUrl, size: 46, kind: kind),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
