import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/app_audio_handler.dart';
import '../../core/audio/radio_service.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'now_playing_sheet.dart' show showSleepTimerSheet;
import '../widgets/artwork_image.dart';
import '../widgets/edge_safe_dismissible.dart';
import '../widgets/media_context_menu.dart';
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
      if (!mounted ||
          !_scrollCtrl.hasClients ||
          !_scrollCtrl.position.hasContentDimensions) {
        return;
      }
      final max = _scrollCtrl.position.maxScrollExtent;
      final target = (currentIndex * 58.0 - 80.0).clamp(0.0, max);
      unawaited(
        _scrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  Future<void> _saveQueueAsPlaylist(BuildContext context) async {
    final l10n = l10nOf(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => SimpleInputDialog(
        title: l10n.queueSaveAsPlaylistTitle,
        hintText: l10n.playlistNameHint,
        actionLabel: l10n.commonSave,
      ),
    );
    if (name == null || name.isEmpty || !mounted || !context.mounted) return;
    final ids = widget.playback.queue
        .where((t) => t.kind != MediaKind.podcast)
        .map((t) => t.id)
        .toList();
    if (ids.isEmpty) return;
    try {
      final synced = await ref
          .read(offlineMutationServiceProvider)
          .createPlaylist(name: name, itemIds: ids);
      if (!mounted) return;
      ref.invalidate(playlistsProvider);
      if (context.mounted) {
        final cL10n = l10nOf(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              synced
                  ? cL10n.queueSavedPlaylist(name)
                  : cL10n.queueSavedPlaylistOffline(name),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10nOf(context).queueCouldNotSavePlaylist('$e')),
          ),
        );
      }
    }
  }

  Future<void> _recreateRadioFromCurrent(BuildContext context) async {
    final current = widget.playback.currentTrack;
    if (current == null ||
        current.isUnowned ||
        current.kind != MediaKind.music) {
      return;
    }
    final handler = ref.read(audioHandlerProvider);
    final result = await ref.read(radioServiceProvider).fetchRadio(current);
    if (!mounted || handler.snapshot.currentTrack?.id != current.id) return;
    if (result == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10nOf(context).queueNoRadioTracks)),
        );
      }
      return;
    }

    await handler.replaceUpcomingQueue(result.tracks);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10nOf(context).queueRecreatedRadio)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final playback = widget.playback;
    final accent = widget.accent;
    final fg = widget.fg;
    final fgMuted = widget.fgMuted;
    final handler = ref.read(audioHandlerProvider);
    if (playback.queue.isEmpty) {
      return Center(
        child: Text(l10n.queueEmpty, style: TextStyle(color: fgMuted)),
      );
    }
    if (_autoScroll &&
        playback.currentIndex >= 0 &&
        playback.currentIndex != _lastScrolledIdx) {
      _syncToCurrent(playback.currentIndex);
    }
    final current = playback.currentTrack;
    final canRadio =
        current != null &&
        current.kind == MediaKind.music &&
        !current.isUnowned &&
        ref.read(jellyfinClientProvider).isAuthenticated;

    final scheme = Theme.of(context).colorScheme;
    final pillStyle = FilledButton.styleFrom(
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      minimumSize: const Size(48, 48),
      tapTargetSize: MaterialTapTargetSize.padded,
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      backgroundColor: AppTheme.mediaOverlaySurface,
      foregroundColor: fg,
    );
    final activePillStyle = pillStyle.copyWith(
      backgroundColor: WidgetStatePropertyAll(
        scheme.primary.withValues(alpha: 0.22),
      ),
      foregroundColor: WidgetStatePropertyAll(scheme.primary),
    );

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (canRadio) ...[
                FilledButton.tonalIcon(
                  onPressed: () {
                    unawaited(_recreateRadioFromCurrent(context));
                  },
                  icon: const Icon(Icons.radio_rounded, size: 16),
                  label: Text(l10n.queueRecreateButton),
                  style: pillStyle,
                ),
                const SizedBox(width: 8),
              ],
              FilledButton.tonalIcon(
                onPressed: () =>
                    showSleepTimerSheet(context, handler, playback),
                icon: Icon(
                  playback.hasSleepTimer
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                  size: 16,
                ),
                label: Text(
                  playback.hasSleepTimer
                      ? (playback.sleepAtEndOfTrack
                            ? l10n.playerSleepEndShort
                            : l10n.playerSleepMinutesShort(
                                (playback.sleepTimerEndsAt!
                                            .difference(DateTime.now())
                                            .inMinutes +
                                        1)
                                    .clamp(1, 999),
                              ))
                      : l10n.playerSleepShort,
                ),
                style: playback.hasSleepTimer ? activePillStyle : pillStyle,
              ),
              if (playback.sleepTimerEndsAt != null) ...[
                const SizedBox(width: 6),
                FilledButton.tonal(
                  onPressed: () {
                    unawaited(HapticFeedback.mediumImpact());
                    handler.extendSleepTimer();
                  },
                  style: pillStyle,
                  child: Text(l10n.playerSleepExtend),
                ),
              ],
              if (playback.queue.length > 1) ...[
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () {
                    unawaited(handler.clearQueueKeepCurrent());
                  },
                  icon: const Icon(Icons.clear_all_rounded, size: 16),
                  label: Text(l10n.commonClear),
                  style: pillStyle,
                ),
              ],
              if (ref
                      .watch(pluginCapabilitiesProvider)
                      .value
                      ?.features
                      .mixBias ==
                  true) ...[
                const SizedBox(width: 8),
                _RadioBiasPill(pillStyle: pillStyle),
              ],
              if (ref.read(jellyfinClientProvider).isAuthenticated) ...[
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () {
                    unawaited(_saveQueueAsPlaylist(context));
                  },
                  icon: const Icon(Icons.playlist_add_rounded, size: 16),
                  label: Text(l10n.commonSave),
                  style: pillStyle,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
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
                  onReorderItem: (from, to) async {
                    if (from == to) return;
                    final moved = await handler.reorderQueue(from, to);
                    if (!moved && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.queueCouldNotReorder)),
                      );
                    }
                  },
                  itemBuilder: (context, index) {
                    final item = playback.queue[index];
                    final isCurrent = index == playback.currentIndex;
                    return EdgeSafeDismissible(
                      key: ValueKey('q_${item.id}_$index'),
                      direction: playback.queue.length > 1
                          ? DismissDirection.horizontal
                          : DismissDirection.none,
                      background: SwipeActionBackground(
                        icon: Icons.queue_play_next_rounded,
                        label: l10n.playNextLabel,
                        color: accent,
                        alignment: Alignment.centerLeft,
                      ),
                      secondaryBackground: SwipeActionBackground(
                        icon: Icons.delete_outline_rounded,
                        label: l10n.commonRemove,
                        color: AppTheme.statusDanger,
                        alignment: Alignment.centerRight,
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          if (index == playback.currentIndex) return false;
                          var moved = index == playback.currentIndex + 1;
                          if (!moved) {
                            final target = index < playback.currentIndex
                                ? playback.currentIndex
                                : playback.currentIndex + 1;
                            moved = await handler.reorderQueue(index, target);
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    moved
                                        ? l10n.playingTrackNext(item.title)
                                        : l10n.queueCouldNotReorder,
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                          }
                          return false;
                        }
                        return true;
                      },
                      onDismissed: (_) =>
                          unawaited(handler.removeFromQueue(index)),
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
                            fontWeight: isCurrent
                                ? FontWeight.w700
                                : FontWeight.w500,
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
                        onTap: () => unawaited(handler.jumpToQueueIndex(index)),
                        onLongPress: () => unawaited(
                          showMediaContextMenu(
                            context,
                            ref,
                            MediaMenuTarget.track(item),
                          ),
                        ),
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
                      label: Text(l10n.commonSync),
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

class _RadioBiasPill extends ConsumerStatefulWidget {
  const _RadioBiasPill({required this.pillStyle});

  final ButtonStyle pillStyle;

  @override
  ConsumerState<_RadioBiasPill> createState() => _RadioBiasPillState();
}

class _RadioBiasPillState extends ConsumerState<_RadioBiasPill> {
  static const _order = ['balanced', 'familiar', 'explore'];

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final client = ref.read(janthinaPluginClientProvider);
    final current = client.sessionMixBias;
    final label = switch (current) {
      'familiar' => l10n.radioBiasFamiliar,
      'explore' => l10n.radioBiasExplore,
      _ => l10n.radioBiasBalanced,
    };
    return FilledButton.tonalIcon(
      onPressed: () {
        final nextIdx = (_order.indexOf(current) + 1) % _order.length;
        setState(() {
          client.sessionMixBias = _order[nextIdx];
        });
      },
      icon: const Icon(Icons.tune_rounded, size: 16),
      label: Text(label),
      style: widget.pillStyle,
    );
  }
}
