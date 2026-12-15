import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_providers.dart';
import '../../widgets/media_track_tile.dart';

class SmartMixScreen extends ConsumerWidget {
  const SmartMixScreen({
    super.key,
    required this.mixType,
    required this.title,
    required this.subtitle,
    required this.accentColor,
  });

  final String mixType;
  final String title;
  final String subtitle;
  final Color accentColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mixAsync = ref.watch(smartMixProvider(mixType));
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh mix',
            onPressed: () => ref.invalidate(smartMixProvider(mixType)),
          ),
        ],
      ),
      body: mixAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Could not load mix: $e'),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(smartMixProvider(mixType)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (mix) {
          final disliked = ref.watch(dislikedTracksProvider);
          final tracks = (mix?.tracks ?? const [])
              .where((t) => !disliked.contains(t.id))
              .toList();
          if (tracks.isEmpty) {
            return const Center(
              child: Text('No tracks available for this mix yet.'),
            );
          }
          final sourceLabel = switch (mix?.source) {
            'audiomuse' => 'Powered by AudioMuse-AI',
            'hybrid' => 'AudioMuse-AI + Jellyfin',
            _ => 'Jellyfin Smart Mix',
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
                          accentColor.withValues(alpha: 0.38),
                          scheme.surfaceContainerHigh,
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Chip(
                              label: Text(
                                '$sourceLabel • ${tracks.length} tracks',
                                style: const TextStyle(fontSize: 11),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => ref
                                    .read(audioHandlerProvider)
                                    .playQueue(tracks),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Play'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () {
                                  final shuffled = List.of(tracks)..shuffle();
                                  ref
                                      .read(audioHandlerProvider)
                                      .playQueue(shuffled);
                                },
                                icon: const Icon(Icons.shuffle_rounded),
                                label: const Text('Shuffle'),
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
                onTap: () => ref
                    .read(audioHandlerProvider)
                    .playQueue(tracks, initialIndex: index - 1),
              );
            },
          );
        },
      ),
    );
  }
}
