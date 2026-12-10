import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_providers.dart';
import '../../widgets/media_track_tile.dart';

class FavoritesDetailScreen extends ConsumerWidget {
  const FavoritesDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(favoritesProvider);
    final currentTrackId =
        ref.watch(playbackProvider.select((s) => s.currentTrack?.id));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));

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
                return MediaTrackTile(
                  track: track,
                  isCurrent: currentTrackId == track.id,
                  isPlaying: isPlaying,
                  onTap: () => ref
                      .read(audioHandlerProvider)
                      .playQueue(tracks, initialIndex: i),
                );
              },
            ),
    );
  }
}
