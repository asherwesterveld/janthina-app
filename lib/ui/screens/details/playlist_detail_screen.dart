import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../widgets/media_track_tile.dart';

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
    final currentTrackId =
        ref.watch(playbackProvider.select((s) => s.currentTrack?.id));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));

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
              return MediaTrackTile(
                track: track,
                isCurrent: currentTrackId == track.id,
                isPlaying: isPlaying,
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
