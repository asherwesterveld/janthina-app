import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/artwork_image.dart';

class DislikesScreen extends ConsumerWidget {
  const DislikesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dislikedIds = ref.watch(dislikedTracksProvider).toList();
    final jf = ref.read(jellyfinClientProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My dislikes')),
      body: dislikedIds.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No disliked songs yet.\nTap thumbs down on any song in the player to exclude it from auto-generated mixes.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : FutureBuilder<List<AudioTrack>>(
              future: jf.getTracksByIds(dislikedIds),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final resolved = snap.data ?? const <AudioTrack>[];
                final byId = {for (final t in resolved) t.id: t};
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 120),
                  itemCount: dislikedIds.length,
                  itemBuilder: (context, i) {
                    final id = dislikedIds[i];
                    final track = byId[id];
                    return ListTile(
                      leading: ArtworkImage(
                        url: track?.artworkUrl,
                        size: 46,
                      ),
                      title: Text(
                        track?.title ?? 'Track ($id)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: track != null
                          ? Text(
                              '${track.artist}${track.album != null ? ' • ${track.album}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                      trailing: IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Remove dislike',
                        onPressed: () => ref
                            .read(dislikedTracksProvider.notifier)
                            .toggle(id),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
