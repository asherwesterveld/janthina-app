import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_providers.dart';
import '../../widgets/media_track_tile.dart';

class PodcastInboxScreen extends ConsumerWidget {
  const PodcastInboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inboxAsync = ref.watch(podcastInboxProvider);
    final storage = ref.watch(appStorageProvider);
    final playedIds = storage.loadPlayedIds();

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Episodes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(podcastInboxProvider),
          ),
        ],
      ),
      body: inboxAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading inbox: $e')),
        data: (episodes) {
          if (episodes.isEmpty) {
            return const Center(
              child: Text('Subscribe to podcasts to see new episodes here.'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 160),
            itemCount: episodes.length,
            itemBuilder: (context, i) {
              final ep = episodes[i];
              final isPlayed = playedIds.contains(ep.id);
              return MediaTrackTile(
                track: ep,
                maxTitleLines: 2,
                isPodcastInbox: true,
                titleStyle: TextStyle(
                  fontWeight: isPlayed ? FontWeight.w400 : FontWeight.w600,
                ),
                onTap: () => ref
                    .read(audioHandlerProvider)
                    .playQueue(episodes, initialIndex: i),
              );
            },
          );
        },
      ),
    );
  }
}
