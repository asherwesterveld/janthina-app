import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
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

    return GrayscaleIf(enabled: track.isUnowned, child: tile);
  }
}
