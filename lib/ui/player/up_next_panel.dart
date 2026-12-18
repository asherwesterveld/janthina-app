import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/audio/app_audio_handler.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/artwork_image.dart';
import '../widgets/playing_indicator.dart';
import '../widgets/simple_input_dialog.dart';

class UpNextPanel extends ConsumerWidget {
  const UpNextPanel({
    super.key,
    required this.playback,
    required this.accent,
    required this.fg,
    required this.fgMuted,
  });

  final PlaybackSnapshot playback;
  final Color accent;
  final Color fg;
  final Color fgMuted;

  Future<void> _saveQueueAsPlaylist(BuildContext context, WidgetRef ref) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const SimpleInputDialog(
        title: 'Save Queue as Playlist',
        hintText: 'Playlist name',
        actionLabel: 'Save',
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final ids = playback.queue
        .where((t) => t.kind != MediaKind.podcast)
        .map((t) => t.id)
        .toList();
    if (ids.isEmpty) return;
    try {
      await ref
          .read(jellyfinClientProvider)
          .createPlaylist(name: name, itemIds: ids);
      ref.invalidate(playlistsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved playlist "$name"')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save playlist: $e')),
        );
      }
    }
  }

  Future<void> _recreateRadioFromCurrent(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final current = playback.currentTrack;
    if (current == null || current.isUnowned || current.kind != MediaKind.music) {
      return;
    }
    final handler = ref.read(audioHandlerProvider);
    final caps = ref.read(pluginCapabilitiesProvider).value;
    List<AudioTrack> mixTracks = const [];

    if (caps?.features.smartMixes == true) {
      try {
        final res = await ref
            .read(janthinaPluginClientProvider)
            .getInstantMix(current.id);
        if (res != null && res.tracks.isNotEmpty) {
          mixTracks = res.tracks;
        }
      } catch (_) {}
    }
    if (mixTracks.isEmpty) {
      try {
        mixTracks =
            await ref.read(jellyfinClientProvider).getInstantMix(current.id);
      } catch (_) {}
    }

    final disliked = ref.read(dislikedTracksProvider);
    final seenIds = <String>{current.id};
    final radioQueue = [
      for (final t in mixTracks)
        if (!disliked.contains(t.id) && seenIds.add(t.id)) t,
    ];
    if (radioQueue.isEmpty) return;

    await handler.replaceUpcomingQueue(radioQueue);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Recreated queue from radio')),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.read(audioHandlerProvider);
    if (playback.queue.isEmpty) {
      return Center(child: Text('Queue is empty', style: TextStyle(color: fgMuted)));
    }
    final current = playback.currentTrack;
    final canRadio = current != null &&
        current.kind == MediaKind.music &&
        !current.isUnowned &&
        ref.read(jellyfinClientProvider).isAuthenticated;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Up Next (${playback.queue.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: fg,
                ),
              ),
            ),
            if (canRadio)
              TextButton.icon(
                onPressed: () => _recreateRadioFromCurrent(context, ref),
                icon: const Icon(Icons.radio_rounded, size: 17),
                label: const Text('Recreate'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            if (playback.queue.length > 1)
              TextButton.icon(
                onPressed: handler.clearQueueKeepCurrent,
                icon: const Icon(Icons.clear_all_rounded, size: 17),
                label: const Text('Clear'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            if (ref.read(jellyfinClientProvider).isAuthenticated)
              TextButton.icon(
                onPressed: () => _saveQueueAsPlaylist(context, ref),
                icon: const Icon(Icons.playlist_add_rounded, size: 17),
                label: const Text('Save'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: playback.queue.length,
            onReorderItem: handler.reorderQueue,
            itemBuilder: (context, index) {
              final item = playback.queue[index];
              final isCurrent = index == playback.currentIndex;
              return Dismissible(
                key: ValueKey('q_${item.id}_$index'),
                direction: playback.queue.length > 1
                    ? DismissDirection.endToStart
                    : DismissDirection.none,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  color: Colors.redAccent.withValues(alpha: 0.35),
                  child: const Icon(Icons.delete_outline_rounded),
                ),
                onDismissed: (_) => handler.removeFromQueue(index),
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: ArtworkImage(
                    url: item.artworkUrl,
                    size: 42,
                    kind: item.kind,
                  ),
                  title: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent ? accent : fg,
                    ),
                  ),
                  subtitle: Text(
                    item.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fgMuted),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isCurrent)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: PlayingBarsIndicator(
                            isPlaying: playback.isPlaying,
                            color: accent,
                            size: 16,
                          ),
                        ),
                      ReorderableDragStartListener(
                        index: index,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.drag_handle_rounded,
                            size: 22,
                            color: fgMuted.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                  onTap: () => handler.jumpToQueueIndex(index),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
