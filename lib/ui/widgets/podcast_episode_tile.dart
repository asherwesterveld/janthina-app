import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'artwork_image.dart';
import 'detail_shared_widgets.dart';
import 'download_helpers.dart';
import 'inline_undo_row.dart';
import 'media_context_menu.dart';

/// Unified podcast episode row used by both Home's Podcast Inbox and
/// Library → Episodes so both surfaces look and behave identically.
class PodcastEpisodeTile extends ConsumerWidget {
  const PodcastEpisodeTile({
    super.key,
    required this.episode,
    required this.isPlayed,
    this.isDownloaded,
    this.keyPrefix = 'pod_ep',
  });

  final AudioTrack episode;
  final bool isPlayed;
  final bool? isDownloaded;
  final String keyPrefix;

  static String _formatHm(Duration d) {
    final totalMin = d.inMinutes.clamp(0, 99999);
    final h = totalMin ~/ 60;
    final m = (totalMin % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final bool downloaded =
        isDownloaded ??
        ref.watch(downloadsProvider.select((s) => s.isDownloaded(episode.id)));
    final bool isSmartDl = ref.watch(
      downloadsProvider.select((s) => s.items[episode.id]?.isSmart ?? false),
    );
    final adCount = ref.watch(
      adAnalyzedEpisodesProvider.select((a) => a.value?[episode.id]),
    );
    final dlProg = ref.watch(
      downloadProgressProvider.select((m) => m[episode.id]),
    );
    final livePos = ref.watch(
      resumePositionsProvider.select((a) => a.value?[episode.id]?.position),
    );
    final effectivePos = livePos ?? episode.resumePosition;
    final progress = isPlayed
        ? 1.0
        : (episode.duration.inMilliseconds > 0
              ? (effectivePos.inMilliseconds / episode.duration.inMilliseconds)
                    .clamp(0.0, 1.0)
              : 0.0);

    return SwipeWithInlineUndo(
      key: ValueKey('${keyPrefix}_${episode.id}'),
      undoLabel: l10n.tileRemovedFromInbox,
      swipeLeftIcon: Icons.inbox_outlined,
      rightBackground: SwipeActionBackground(
        icon: Icons.check_circle_outline_rounded,
        label: isPlayed ? l10n.tileUnplayed : l10n.tilePlayed,
        color: AppTheme.statusSuccess,
        alignment: Alignment.centerLeft,
      ),
      onSwipeRight: () {
        unawaited(
          ref.read(libraryDbProvider).setEpisodePlayed(episode.id, !isPlayed),
        );
      },
      onCommit: () {
        unawaited(setPodcastEpisodeInInbox(ref, episode.id, false));
      },
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ArtworkImage(
                  url: episode.artworkUrl,
                  size: 48,
                  radius: 0,
                  kind: MediaKind.podcast,
                ),
                ArtworkProgressOverlay(progress: progress),
              ],
            ),
          ),
        ),
        title: Text(
          episode.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: isPlayed ? scheme.onSurfaceVariant : null),
        ),
        subtitle: Row(
          children: [
            if (dlProg != null) ...[
              SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(
                  value: dlProg > 0 ? dlProg : null,
                  strokeWidth: 2,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 4),
            ] else if (downloaded && adCount != null) ...[
              Tooltip(
                message: adCount > 0
                    ? l10n.tileAdsBlocked(adCount)
                    : l10n.tileCheckedForAds,
                child: Icon(
                  Icons.shield_rounded,
                  size: 13,
                  color: adCount > 0 ? AppTheme.statusAdSkip : scheme.primary,
                ),
              ),
              const SizedBox(width: 4),
            ] else if (downloaded) ...[
              Icon(
                downloadIconFor(isDownloaded: true, isSmart: isSmartDl),
                size: 13,
                color: isSmartDl ? scheme.secondary : scheme.primary,
              ),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                episode.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (episode.duration > Duration.zero) ...[
              const SizedBox(width: 8),
              Text(
                '${_formatHm(isPlayed ? episode.duration : effectivePos)}/${_formatHm(episode.duration)}',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
        trailing: IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          tooltip: l10n.commonMoreOptions,
          icon: const Icon(Icons.more_vert_rounded, size: 20),
          onPressed: () {
            unawaited(
              showMediaContextMenu(
                context,
                ref,
                MediaMenuTarget.track(episode),
              ),
            );
          },
        ),
        onTap: () {
          unawaited(ref.read(audioHandlerProvider).playSingle(episode));
        },
        onLongPress: () {
          unawaited(
            showMediaContextMenu(context, ref, MediaMenuTarget.track(episode)),
          );
        },
      ),
    );
  }
}
