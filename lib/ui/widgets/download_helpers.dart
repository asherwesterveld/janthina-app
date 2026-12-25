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
