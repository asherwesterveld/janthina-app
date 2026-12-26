import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'external_links.dart';

/// Consistent icon for download state across tracks, episodes, and sheets.
/// - Not downloaded: `Icons.download_for_offline_outlined`
/// - Smart downloaded: `Icons.offline_bolt_rounded` (distinct lightning badge)
/// - Manual downloaded: `Icons.download_done_rounded` (or `Icons.shield_rounded`
///   for ad-analyzed podcast episodes when [isAdAnalyzed] is true)
IconData downloadIconFor({
  required bool isDownloaded,
  required bool isSmart,
  bool isAdAnalyzed = false,
}) {
  if (!isDownloaded) return Icons.download_for_offline_outlined;
  if (isAdAnalyzed) return Icons.shield_rounded;
  if (isSmart) return Icons.offline_bolt_rounded;
  return Icons.download_done_rounded;
}

/// Color tint for a download icon based on smart vs manual vs ad-analyzed state.
Color? downloadIconColorFor(
  BuildContext context, {
  required bool isDownloaded,
  required bool isSmart,
  bool isAdAnalyzed = false,
}) {
  if (!isDownloaded) return null;
  final scheme = Theme.of(context).colorScheme;
  if (isAdAnalyzed) return AppTheme.statusWarning;
  if (isSmart) return scheme.secondary;
  return scheme.primary;
}

/// Shared tooltip text for the 3-state download cycle.
String downloadTooltipFor({
  required bool isDownloaded,
  required bool isSmart,
  required bool isDownloading,
  AppLocalizations? l10n,
}) {
  final strings = l10n ?? AppLocalizationsEn();
  if (isDownloading) return strings.downloadCancelTooltip;
  if (isDownloaded && isSmart) {
    return strings.downloadSmartKeepTooltip;
  }
  if (isDownloaded) return strings.downloadRemoveTooltip;
  return strings.downloadAction;
}

/// Shared 3-state tap action:
/// - Downloading → cancel download
/// - Smart downloaded → promote to permanent manual download
/// - Manual downloaded → delete download
/// - Not downloaded → start manual download
Future<void> handleTrackDownloadTap(
  BuildContext context,
  WidgetRef ref,
  AudioTrack track,
) async {
  final mgr = ref.read(downloadManagerProvider);
  final dlState = ref.read(downloadsProvider);
  final isDownloading = ref
      .read(downloadProgressProvider)
      .containsKey(track.id);
  final item = dlState.items[track.id];

  if (isDownloading) {
    unawaited(mgr.cancelDownload(track.id));
    showAppToast(context, ref, l10nOf(context).downloadCancelledToast);
    return;
  }
  if (item != null && item.isSmart) {
    await mgr.promoteToManual(track.id);
    if (context.mounted) {
      showAppToast(context, ref, l10nOf(context).downloadKeptPermanentToast);
    }
    return;
  }
  if (item != null) {
    await mgr.deleteDownload(track.id);
    return;
  }
  unawaited(
    mgr.downloadTrack(
      track,
      maxCapMb: ref.read(settingsProvider).smartDownloadCapMb,
    ),
  );
}

/// Reusable 3-state download/progress/cancel icon button for a single track.
class DownloadActionButton extends ConsumerWidget {
  const DownloadActionButton({
    super.key,
    required this.track,
    this.accentColor,
    this.idleColor,
    this.constraints,
    this.padding,
    this.showAdBadge = false,
    this.showActivePill = true,
  });

  final AudioTrack track;
  final Color? accentColor;
  final Color? idleColor;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry? padding;
  final bool showAdBadge;
  final bool showActivePill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final item = ref.watch(downloadsProvider.select((s) => s.items[track.id]));
    final dlProgress = ref.watch(
      downloadProgressProvider.select((m) => m[track.id]),
    );
    final adCount = showAdBadge
        ? ref.watch(
            adAnalyzedEpisodesProvider.select((a) => a.value?[track.id]),
          )
        : null;

    final isDownloaded = item != null;
    final isSmart = item?.isSmart ?? false;
    final isAdAnalyzed = showAdBadge && adCount != null;
    final effectiveAccent = accentColor ?? scheme.primary;
    final hasAds = showAdBadge && (adCount ?? 0) > 0;

    final Color? iconColor;
    if (!isDownloaded) {
      iconColor = idleColor;
    } else if (hasAds) {
      iconColor = AppTheme.statusAdSkip;
    } else if (accentColor != null) {
      iconColor = isSmart ? accentColor!.withValues(alpha: 0.78) : accentColor;
    } else {
      iconColor = downloadIconColorFor(
        context,
        isDownloaded: true,
        isSmart: isSmart,
        isAdAnalyzed: isAdAnalyzed,
      );
    }

    final pillColor = hasAds ? AppTheme.statusAdSkip : effectiveAccent;

    return IconButton(
      constraints: constraints,
      padding: padding,
      icon: dlProgress != null
          ? Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    value: dlProgress,
                    strokeWidth: 2,
                    color: accentColor,
                  ),
                ),
                Icon(Icons.close_rounded, size: 12, color: accentColor),
              ],
            )
          : Icon(
              downloadIconFor(
                isDownloaded: isDownloaded,
                isSmart: isSmart,
                isAdAnalyzed: isAdAnalyzed,
              ),
              color: iconColor,
            ),
      style: (showActivePill && isDownloaded)
          ? IconButton.styleFrom(
              backgroundColor: pillColor.withValues(alpha: 0.18),
            )
          : null,
      tooltip: downloadTooltipFor(
        isDownloaded: isDownloaded,
        isSmart: isSmart,
        isDownloading: dlProgress != null,
        l10n: l10n,
      ),
      onPressed: () {
        unawaited(handleTrackDownloadTap(context, ref, track));
      },
    );
  }
}

/// Reusable collection download/progress/cancel icon button for albums,
/// playlists, and multi-file audiobooks.
class CollectionDownloadButton extends ConsumerWidget {
  const CollectionDownloadButton({
    super.key,
    required this.tracks,
    required this.downloadTooltip,
    required this.downloadingToastMessage,
    this.downloadedTooltip,
  });

  final List<AudioTrack> tracks;
  final String downloadTooltip;
  final String downloadingToastMessage;
  final String? downloadedTooltip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tracks.isEmpty) return const SizedBox.shrink();
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final allDownloaded = ref.watch(
      downloadsProvider.select(
        (s) => tracks.every((t) => s.isDownloaded(t.id)),
      ),
    );
    final anyDownloading = ref.watch(
      downloadProgressProvider.select(
        (m) => tracks.any((t) => m.containsKey(t.id)),
      ),
    );

    return IconButton(
      icon: anyDownloading
          ? const Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                Icon(Icons.close_rounded, size: 12),
              ],
            )
          : Icon(
              allDownloaded
                  ? Icons.download_done_rounded
                  : Icons.download_for_offline_outlined,
              color: allDownloaded ? scheme.primary : null,
            ),
      style: allDownloaded
          ? IconButton.styleFrom(
              backgroundColor: scheme.primary.withValues(alpha: 0.18),
            )
          : null,
      tooltip: anyDownloading
          ? l10n.downloadCancelTooltip
          : (allDownloaded
                ? (downloadedTooltip ?? l10n.downloadedLabel)
                : downloadTooltip),
      onPressed: allDownloaded
          ? null
          : anyDownloading
          ? () {
              unawaited(
                ref
                    .read(downloadManagerProvider)
                    .cancelDownloads(tracks.map((t) => t.id)),
              );
              showAppToast(context, ref, l10n.downloadCancelledToast);
            }
          : () {
              final cap = ref.read(settingsProvider).smartDownloadCapMb;
              unawaited(
                ref
                    .read(downloadManagerProvider)
                    .downloadTracks(tracks, maxCapMb: cap),
              );
              showAppToast(context, ref, downloadingToastMessage);
            },
    );
  }
}
