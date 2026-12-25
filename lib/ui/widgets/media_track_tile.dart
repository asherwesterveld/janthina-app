import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/storage/library_db.dart' show EpisodeStateRecord;
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'artwork_image.dart';
import 'edge_safe_dismissible.dart';
import 'external_links.dart';
import 'inline_undo_row.dart';
import 'media_context_menu.dart';
import 'playing_indicator.dart';

class MediaTrackTile extends ConsumerWidget {
  const MediaTrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.subtitle,
    this.isCurrent = false,
    this.isPlaying = false,
    this.maxTitleLines = 1,
    this.titleStyle,
    this.isPodcastInbox = false,
    this.enableSwipeActions = true,
    this.onOpenAlbum,
    this.onOpenArtist,
    this.onRemoveFromPlaylist,
  });

  final AudioTrack track;
  final VoidCallback onTap;
  final String? subtitle;
  final bool isCurrent;
  final bool isPlaying;
  final int maxTitleLines;
  final TextStyle? titleStyle;
  final bool isPodcastInbox;
  final bool enableSwipeActions;
  final VoidCallback? onOpenAlbum;
  final VoidCallback? onOpenArtist;
  final VoidCallback? onRemoveFromPlaylist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final tile = ListTile(
      leading: Stack(
        alignment: Alignment.center,
        children: [
          ArtworkImage(url: track.artworkUrl, size: 48, kind: track.kind),
          if (isCurrent)
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.scrimBlack.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: PlayingBarsIndicator(isPlaying: isPlaying, size: 16),
              ),
            ),
        ],
      ),
      title: Text(
        track.title,
        maxLines: maxTitleLines,
        overflow: TextOverflow.ellipsis,
        style:
            titleStyle ??
            TextStyle(
              color: isCurrent ? scheme.primary : null,
              fontWeight: isCurrent ? FontWeight.w700 : null,
            ),
      ),
      subtitle: Text(
        subtitle ?? track.artist,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        tooltip: l10n.commonMoreOptions,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: const Icon(Icons.more_vert_rounded, size: 20),
        onPressed: () {
          unawaited(
            showMediaContextMenu(
              context,
              ref,
              MediaMenuTarget.track(track),
              onOpenAlbum: onOpenAlbum,
              onOpenArtist: onOpenArtist,
              onRemoveFromPlaylist: onRemoveFromPlaylist,
            ),
          );
        },
      ),
      onTap: onTap,
      onLongPress: () {
        unawaited(
          showMediaContextMenu(
            context,
            ref,
            MediaMenuTarget.track(track),
            onOpenAlbum: onOpenAlbum,
            onOpenArtist: onOpenArtist,
            onRemoveFromPlaylist: onRemoveFromPlaylist,
          ),
        );
      },
    );

    final wrapped = GrayscaleIf(enabled: track.isUnowned, child: tile);
    if (!enableSwipeActions || track.isUnowned) return wrapped;

    if (track.kind == MediaKind.podcast) {
      final epStates =
          ref.watch(episodeStatesProvider).value ??
          const <String, EpisodeStateRecord>{};
      final isPlayed = epStates[track.id]?.played ?? false;
      final rightBg = Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 16),
        color: AppTheme.statusSuccess.withValues(alpha: 0.22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              color: AppTheme.statusSuccess,
            ),
            const SizedBox(width: 8),
            Text(
              isPlayed ? l10n.tileUnplayed : l10n.tilePlayed,
              style: const TextStyle(
                color: AppTheme.statusSuccess,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
      if (isPodcastInbox) {
        return SwipeWithInlineUndo(
          key: ValueKey('mtt_pod_inbox_${track.id}'),
          undoLabel: l10n.tileRemovedFromInbox,
          swipeLeftIcon: Icons.inbox_outlined,
          rightBackground: rightBg,
          onSwipeRight: () {
            unawaited(
              ref.read(libraryDbProvider).setEpisodePlayed(track.id, !isPlayed),
            );
          },
          onCommit: () {
            unawaited(setPodcastEpisodeInInbox(ref, track.id, false));
          },
          child: wrapped,
        );
      }
      return EdgeSafeDismissible(
        key: ValueKey('mtt_pod_${track.id}'),
        direction: DismissDirection.startToEnd,
        background: rightBg,
        confirmDismiss: (_) async {
          unawaited(HapticFeedback.lightImpact());
          await ref
              .read(libraryDbProvider)
              .setEpisodePlayed(track.id, !isPlayed);
          return false;
        },
        child: wrapped,
      );
    }

    if (track.kind == MediaKind.audiobook) {
      final dur = track.duration;
      final isPlayed =
          dur > Duration.zero &&
          track.resumePosition.inMilliseconds >= (dur.inMilliseconds * 0.95);
      return EdgeSafeDismissible(
        key: ValueKey('mtt_book_${track.id}'),
        direction: DismissDirection.startToEnd,
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 16),
          color: AppTheme.statusSuccess.withValues(alpha: 0.22),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle_outline_rounded,
                color: AppTheme.statusSuccess,
              ),
              const SizedBox(width: 8),
              Text(
                isPlayed ? l10n.tileUnplayed : l10n.tilePlayed,
                style: const TextStyle(
                  color: AppTheme.statusSuccess,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        confirmDismiss: (_) async {
          unawaited(HapticFeedback.lightImpact());
          await ref
              .read(libraryDbProvider)
              .saveResumePosition(track.id, isPlayed ? Duration.zero : dur);
          ref.invalidate(audiobooksProvider);
          return false;
        },
        child: wrapped,
      );
    }

    return EdgeSafeDismissible(
      key: ValueKey('mtt_${track.id}_std'),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 16),
        color: scheme.primary.withValues(alpha: 0.22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.queue_play_next_rounded, color: scheme.primary),
            const SizedBox(width: 8),
            Text(
              l10n.playNextLabel,
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: scheme.secondary.withValues(alpha: 0.25),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.addToQueueLabel,
              style: TextStyle(
                color: scheme.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.add_to_queue_rounded, color: scheme.secondary),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        unawaited(HapticFeedback.lightImpact());
        if (direction == DismissDirection.startToEnd) {
          await ref.read(audioHandlerProvider).enqueueNext(track);
          if (context.mounted) {
            showAppToast(context, ref, l10n.playingTrackNext(track.title));
          }
          return false;
        }
        await ref.read(audioHandlerProvider).enqueueLast(track);
        if (context.mounted) {
          showAppToast(context, ref, l10n.addedTrackToQueue(track.title));
        }
        return false;
      },
      child: wrapped,
    );
  }
}
