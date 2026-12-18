import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import 'artwork_image.dart';
import 'external_links.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final tile = ListTile(
      leading: Stack(
        alignment: Alignment.center,
        children: [
          ArtworkImage(
            url: track.artworkUrl,
            size: 48,
            kind: track.kind,
          ),
          if (isCurrent)
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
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
        style: titleStyle ??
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
        icon: const Icon(Icons.more_vert_rounded, size: 20),
        onPressed: () => showTrackOptionsSheet(
          context,
          ref,
          track,
          isPodcastInbox: isPodcastInbox,
          onOpenAlbum: onOpenAlbum,
          onOpenArtist: onOpenArtist,
        ),
      ),
      onTap: onTap,
    );

    final wrapped = GrayscaleIf(enabled: track.isUnowned, child: tile);
    if (!enableSwipeActions || track.isUnowned) return wrapped;

    return Dismissible(
      key: ValueKey('mtt_${track.id}_${isPodcastInbox ? 'inbox' : 'std'}'),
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
              'Play next',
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
        color: (isPodcastInbox ? Colors.redAccent : scheme.secondary)
            .withValues(alpha: 0.25),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isPodcastInbox ? 'Remove' : 'Add to queue',
              style: TextStyle(
                color: isPodcastInbox ? Colors.redAccent : scheme.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isPodcastInbox
                  ? Icons.inbox_outlined
                  : Icons.add_to_queue_rounded,
              color: isPodcastInbox ? Colors.redAccent : scheme.secondary,
            ),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await ref.read(audioHandlerProvider).enqueueNext(track);
          if (context.mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text('Playing "${track.title}" next'),
                  duration: const Duration(seconds: 2),
                ),
              );
          }
          return false;
        }
        if (isPodcastInbox) {
          await ref.read(libraryDbProvider).setEpisodeInInbox(track.id, false);
          ref.invalidate(podcastInboxProvider);
          if (context.mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text('Removed "${track.title}" from Inbox'),
                  duration: const Duration(seconds: 2),
                ),
              );
          }
        } else {
          await ref.read(audioHandlerProvider).enqueueLast(track);
          if (context.mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text('Added "${track.title}" to queue'),
                  duration: const Duration(seconds: 2),
                ),
              );
          }
        }
        return false;
      },
      child: wrapped,
    );
  }
}
