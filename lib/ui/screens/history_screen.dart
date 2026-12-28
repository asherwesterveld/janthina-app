import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/media_context_menu.dart';

enum _HistoryFilter { all, music, books, podcasts }

final _historyTracksProvider = FutureProvider<List<AudioTrack>>((ref) async {
  final db = ref.read(libraryDbProvider);
  final offlineMode = ref.watch(settingsProvider.select((s) => s.offlineMode));
  final resumeEntries = await db.getResumeHistoryEntries();
  final downloads = ref.read(downloadsProvider).items.values;
  final podcastEps =
      ref.read(allPodcastEpisodesProvider).value ?? const <AudioTrack>[];
  final songs = ref.read(songsProvider).value ?? const <AudioTrack>[];
  final books = ref.read(audiobooksProvider).value ?? const <AlbumItem>[];

  final byId = <String, AudioTrack>{};
  for (final d in downloads) {
    byId[d.trackId] = d.toAudioTrack();
  }
  for (final s in songs) {
    byId.putIfAbsent(s.id, () => s);
  }
  for (final ep in podcastEps) {
    byId.putIfAbsent(ep.id, () => ep);
  }
  for (final b in books) {
    byId.putIfAbsent(
      b.id,
      () => AudioTrack(
        id: b.id,
        title: b.title,
        artist: b.artist,
        album: b.title,
        albumId: b.id,
        artistId: b.artistId,
        artworkUrl: b.artworkUrl,
        duration: b.duration,
        kind: MediaKind.audiobook,
        resumePosition: b.resumePosition,
      ),
    );
  }

  final out = <AudioTrack>[];
  final seen = <String>{};
  for (final entry in resumeEntries) {
    final track = byId[entry.trackId];
    if (track != null && seen.add(track.id)) {
      out.add(
        track.resumePosition == entry.position
            ? track
            : track.copyWith(resumePosition: entry.position),
      );
    }
  }

  if (!offlineMode && ref.read(authProvider) != null) {
    try {
      final recentMusic = await ref
          .read(jellyfinClientProvider)
          .getRecentlyPlayed(limit: 40);
      for (final track in recentMusic) {
        if (seen.add(track.id)) {
          out.add(track);
        }
      }
    } catch (e) {
      AppLogger.instance.log('Recently played fetch failed: $e', level: 'D');
    }
  }

  return out;
});

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  _HistoryFilter _filter = _HistoryFilter.all;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final historyAsync = ref.watch(_historyTracksProvider);
    final scheme = Theme.of(context).colorScheme;
    final hasTrack = ref.watch(
      playbackProvider.select((s) => s.currentTrack != null),
    );

    return Scaffold(
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.accountHistory),
        actions: [
          LiquidGlassIconButton(
            enabled: liquidGlass,
            tooltip: l10n.historyRefreshTooltip,
            icon: Icons.refresh_rounded,
            onPressed: () => ref.invalidate(_historyTracksProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                for (final entry in [
                  (_HistoryFilter.all, l10n.commonAll),
                  (_HistoryFilter.music, l10n.commonMusic),
                  (_HistoryFilter.books, l10n.commonBooks),
                  (_HistoryFilter.podcasts, l10n.commonPodcasts),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: liquidGlass
                        ? LiquidGlassPill(
                            label: entry.$2,
                            selected: _filter == entry.$1,
                            onTap: () => setState(() => _filter = entry.$1),
                          )
                        : ChoiceChip(
                            label: Text(entry.$2),
                            selected: _filter == entry.$1,
                            onSelected: (_) =>
                                setState(() => _filter = entry.$1),
                          ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: historyAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(l10n.historyLoadError('$e'))),
              data: (allTracks) {
                final filtered = allTracks.where((t) {
                  return switch (_filter) {
                    _HistoryFilter.all => true,
                    _HistoryFilter.music => t.kind == MediaKind.music,
                    _HistoryFilter.books => t.kind == MediaKind.audiobook,
                    _HistoryFilter.podcasts => t.kind == MediaKind.podcast,
                  };
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.historyEmpty,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(_historyTracksProvider);
                  },
                  child: ListView.builder(
                    padding: EdgeInsets.only(
                      bottom:
                          (hasTrack ? 120 : 32) +
                          MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final track = filtered[index];
                      final resume = track.resumePosition;
                      final target = resume > Duration.zero
                          ? resume
                          : track.duration;
                      final timeText = target > Duration.zero
                          ? formatDuration(target)
                          : '';
                      return ListTile(
                        leading: ArtworkImage(
                          url: track.artworkUrl,
                          size: 48,
                          kind: track.kind,
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (timeText.isNotEmpty)
                              Text(
                                timeText,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            IconButton(
                              tooltip: l10n.commonMoreOptions,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              icon: const Icon(
                                Icons.more_vert_rounded,
                                size: 20,
                              ),
                              onPressed: () {
                                unawaited(
                                  showMediaContextMenu(
                                    context,
                                    ref,
                                    MediaMenuTarget.track(track),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          unawaited(
                            ref.read(audioHandlerProvider).playSingle(track),
                          );
                        },
                        onLongPress: () {
                          unawaited(
                            showMediaContextMenu(
                              context,
                              ref,
                              MediaMenuTarget.track(track),
                            ),
                          );
                        },
                      );
                    },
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
