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
    required this.topTracks,
    required this.topArtists,
    required this.topAlbums,
  });

  final int totalPlays;
  final int estimatedMinutes;
  final int completedPodcasts;
  final bool isPartialPeriod;
  final bool fromFallback;
  final List<({String name, String? artist, int plays, AudioTrack? track})>
  topTracks;
  final List<({String name, int plays})> topArtists;
  final List<({String name, String artist, String? artworkUrl, int plays})>
  topAlbums;

  bool get isEmpty => totalPlays == 0 && completedPodcasts == 0;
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
      return _WrappedSnapshot(
        totalPlays: pluginStats.totalPlays,
        estimatedMinutes: pluginStats.estimatedMinutes,
        completedPodcasts: completedPodcasts,
        isPartialPeriod: pluginStats.isPartialPeriod,
        fromFallback: false,
        topTracks: [
          for (final t in pluginStats.topTracks.take(10))
            (
              name: t.name,
              artist: trackLookup[t.id]?.artist,
              plays: t.plays,
              track: trackLookup[t.id],
            ),
        ],
        topArtists: [
          for (final a in pluginStats.topArtists.take(10))
            (name: a.name, plays: a.plays),
        ],
        topAlbums: topAlbums,
      );
    }

    // Fallback: aggregate directly from Jellyfin UserData.PlayCount so the
    // screen is meaningful even without plugin telemetry history.
    final artistCounts = <String, int>{};
    var totalPlays = 0;
    var totalSeconds = 0;
    for (final entry in jellyfinMostPlayed) {
      totalPlays += entry.playCount;
      final secs = entry.track.duration.inSeconds;
      totalSeconds += (secs > 0 ? secs : 210) * entry.playCount;
      final artist = entry.track.artist.trim();
      if (artist.isNotEmpty) {
        artistCounts[artist] = (artistCounts[artist] ?? 0) + entry.playCount;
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
                      if (topArtist != null || topTrack != null) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            if (topArtist != null)
                              Expanded(
                                child: LiquidGlassCard(
                                  enabled: liquidGlass,
                                  enableBlur: false,
                                  fallbackColor: Theme.of(
                                    context,
                                  ).cardTheme.color,
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '#1 ARTIST',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                          color: scheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        topArtist.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${topArtist.plays} plays',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (topArtist != null && topTrack != null)
                              const SizedBox(width: 12),
                            if (topTrack != null)
                              Expanded(
                                child: LiquidGlassCard(
                                  enabled: liquidGlass,
                                  enableBlur: false,
                                  fallbackColor: Theme.of(
                                    context,
                                  ).cardTheme.color,
                                  padding: const EdgeInsets.all(14),
                                  onTap: topTrack.track == null
                                      ? null
                                      : () => unawaited(
                                          ref
                                              .read(audioHandlerProvider)
                                              .playQueue([topTrack.track!]),
                                        ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '#1 TRACK',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                          color: scheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        topTrack.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${topTrack.plays} plays',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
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
