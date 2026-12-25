import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/media_models.dart';
import '../../../core/plugin/janthina_plugin_client.dart';
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../widgets/media_track_tile.dart';
import '../debug/mix_inspector_sheet.dart';

class SmartMixScreen extends ConsumerStatefulWidget {
  const SmartMixScreen({
    super.key,
    required this.mixType,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    this.recommendation = false,
    this.refreshOnOpen = false,
    this.offlineTracks,
  });

  final String mixType;
  final String title;
  final String subtitle;
  final Color accentColor;
  final bool recommendation;
  final bool refreshOnOpen;

  /// Ordered tracks resolved to verified downloads for the active account.
  /// A non-null list opts out of the engine request, even when empty.
  final List<AudioTrack>? offlineTracks;

  @override
  ConsumerState<SmartMixScreen> createState() => _SmartMixScreenState();
}

class _SmartMixScreenState extends ConsumerState<SmartMixScreen> {
  late bool _refresh = widget.recommendation && widget.refreshOnOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final route = (id: widget.mixType, recommendation: widget.recommendation);
    if (route.recommendation &&
        isChristmasMix(route.id) &&
        !ref.watch(recommendationSeasonProvider).active) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(child: Text(l10n.smartMixOutsideChristmas)),
      );
    }
    final provider = smartMixProvider((route: route, refresh: _refresh));
    final offlineTracks = widget.offlineTracks;
    final mixAsync = offlineTracks == null
        ? ref.watch(provider)
        : const AsyncData<SmartMixResult?>(null);
    final selection = mixAsync.isLoading || mixAsync.hasError
        ? null
        : mixAsync.value;
    final disliked = ref.watch(dislikedTracksProvider);
    void play(List<AudioTrack> tracks, {int initialIndex = 0}) {
      unawaited(
        ref
            .read(audioHandlerProvider)
            .playQueue(
              tracks,
              initialIndex: initialIndex,
              suppressAutoplayPrefetch: offlineTracks != null,
            ),
      );
    }

    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.recommendation &&
              selection != null &&
              selection.tracks.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.query_stats_rounded),
              tooltip: l10n.menuWhyThisMix,
              onPressed: () => unawaited(
                showMixInspectorSheet(
                  context,
                  route: route,
                  mixTitle: widget.title,
                  selection: selection,
                  locallyFiltered: selection.tracks.any(
                    (t) => disliked.contains(t.id),
                  ),
                ),
              ),
            ),
          if (offlineTracks == null)
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: l10n.menuRefreshMix,
              onPressed: mixAsync.isLoading
                  ? null
                  : () {
                      if (widget.recommendation && !_refresh) {
                        ref.invalidate(
                          smartMixProvider((route: route, refresh: true)),
                        );
                        setState(() => _refresh = true);
                      } else {
                        ref.invalidate(provider);
                      }
                    },
            ),
        ],
      ),
      body: mixAsync.when(
        skipLoadingOnRefresh: false,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.smartMixLoadError('$e')),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(provider),
                  child: Text(l10n.commonRetry),
                ),
              ],
            ),
          ),
        ),
        data: (mix) {
          final tracks = (offlineTracks ?? mix?.tracks ?? const <AudioTrack>[])
              .where((t) => !disliked.contains(t.id))
              .toList();
          if (tracks.isEmpty) {
            return Center(child: Text(l10n.smartMixNoTracks));
          }
          final sourceLabel = switch (mix?.source) {
            'audiomuse' => l10n.smartMixSourceAudioMuse,
            'hybrid' || 'audiomuse+jellyfin' => l10n.smartMixSourceHybrid,
            _ when offlineTracks != null => l10n.smartMixSourceDownloaded,
            _ when widget.recommendation => l10n.smartMixSourceJanthina,
            _ => l10n.smartMixSourceJellyfin,
          };

          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 160),
            itemCount: tracks.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          widget.accentColor.withValues(alpha: 0.38),
                          scheme.surfaceContainerHigh,
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          mixGuideFor(widget.mixType).summary,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 13,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          (mix?.subtitle ?? widget.subtitle).replaceFirst(
                            RegExp(r'^featuring\s+', caseSensitive: false),
                            '',
                          ),
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Flexible(
                              child: Chip(
                                label: Text(
                                  l10n.smartMixChipLabel(
                                    sourceLabel,
                                    tracks.length,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => play(tracks),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: Text(l10n.commonPlay),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () {
                                  final shuffled = List.of(tracks)..shuffle();
                                  play(shuffled);
                                },
                                icon: const Icon(Icons.shuffle_rounded),
                                label: Text(l10n.commonShuffle),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }

              final track = tracks[index - 1];
              return MediaTrackTile(
                track: track,
                onTap: () => play(tracks, initialIndex: index - 1),
              );
            },
          );
        },
      ),
    );
  }
}
