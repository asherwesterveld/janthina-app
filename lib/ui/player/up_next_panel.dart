import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/audio/app_audio_handler.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/artwork_image.dart';
import '../widgets/playing_indicator.dart';
import '../widgets/simple_input_dialog.dart';

class UpNextPanel extends ConsumerStatefulWidget {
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

  @override
  ConsumerState<UpNextPanel> createState() => _UpNextPanelState();
}

class _UpNextPanelState extends ConsumerState<UpNextPanel> {
  final ScrollController _scrollCtrl = ScrollController();
  bool _autoScroll = true;
  int _lastScrolledIdx = -1;

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _syncToCurrent(int currentIndex) {
    if (currentIndex < 0) return;
    _lastScrolledIdx = currentIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final max = _scrollCtrl.position.maxScrollExtent;
      final target = (currentIndex * 58.0 - 80.0).clamp(0.0, max);
      _scrollCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _saveQueueAsPlaylist(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const SimpleInputDialog(
        title: 'Save Queue as Playlist',
        hintText: 'Playlist name',
        actionLabel: 'Save',
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final ids = widget.playback.queue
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

  Future<void> _recreateRadioFromCurrent(BuildContext context) async {
    final current = widget.playback.currentTrack;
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
  Widget build(BuildContext context) {
    final playback = widget.playback;
    final accent = widget.accent;
    final fg = widget.fg;
    final fgMuted = widget.fgMuted;
    final handler = ref.read(audioHandlerProvider);
    if (playback.queue.isEmpty) {
      return Center(child: Text('Queue is empty', style: TextStyle(color: fgMuted)));
    }
    if (_autoScroll &&
        playback.currentIndex >= 0 &&
        playback.currentIndex != _lastScrolledIdx) {
      _syncToCurrent(playback.currentIndex);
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
                onPressed: () => _recreateRadioFromCurrent(context),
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
                onPressed: () => _saveQueueAsPlaylist(context),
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
          child: Stack(
            children: [
              NotificationListener<UserScrollNotification>(
                onNotification: (n) {
                  if (n.direction.name != 'idle' && _autoScroll) {
                    setState(() => _autoScroll = false);
                  }
                  return false;
                },
                child: ReorderableListView.builder(
                  scrollController: _scrollCtrl,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 56),
                  itemCount: playback.queue.length,
                  onReorderItem: handler.reorderQueue,
                  itemBuilder: (context, index) {
                    final item = playback.queue[index];
                    final isCurrent = index == playback.currentIndex;
                    return Dismissible(
                      key: ValueKey('q_${item.id}_$index'),
                      direction: playback.queue.length > 1
                          ? DismissDirection.horizontal
                          : DismissDirection.none,
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 16),
                        color: accent.withValues(alpha: 0.28),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.queue_play_next_rounded, color: accent),
                            const SizedBox(width: 8),
                            Text(
                              'Play next',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      secondaryBackground: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        color: Colors.redAccent.withValues(alpha: 0.35),
                        child: const Icon(Icons.delete_outline_rounded),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          if (index != playback.currentIndex &&
                              index != playback.currentIndex + 1) {
                            final target = index < playback.currentIndex
                                ? playback.currentIndex
                                : playback.currentIndex + 1;
                            await handler.reorderQueue(index, target);
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text('Playing "${item.title}" next'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                          }
                          return false;
                        }
                        return true;
                      },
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
                            fontWeight:
                                isCurrent ? FontWeight.w700 : FontWeight.w500,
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
              if (!_autoScroll)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: Center(
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        setState(() {
                          _autoScroll = true;
                          _lastScrolledIdx = -1;
                        });
                        _syncToCurrent(playback.currentIndex);
                      },
                      icon: const Icon(Icons.my_location_rounded, size: 16),
                      label: const Text('Sync'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
