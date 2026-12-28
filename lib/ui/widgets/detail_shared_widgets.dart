import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'external_links.dart';
import 'liquid_glass.dart';

export 'download_helpers.dart'
    show CollectionDownloadButton, DownloadActionButton;
export 'edge_safe_dismissible.dart'
    show QueueSwipeDismissible, SwipeActionBackground;

/// Shared Request / Requested toggle button for unowned media items.
class MediaRequestButton extends ConsumerWidget {
  const MediaRequestButton({
    super.key,
    required this.title,
    this.artist = '',
    this.album,
    this.kind = 'music',
    this.externalId,
    this.sourceUrl,
    this.compact = false,
  });

  final String title;
  final String artist;
  final String? album;
  final String kind;
  final String? externalId;
  final String? sourceUrl;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    ref.watch(mediaRequestsProvider);
    final isRequested =
        ref
            .read(mediaRequestsProvider.notifier)
            .findMatch(externalId: externalId, title: title, artist: artist) !=
        null;

    final iconSize = compact ? 17.0 : null;
    final labelStyle = compact
        ? const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)
        : null;

    void onTap() => unawaited(
      toggleMediaRequest(
        context,
        ref,
        title: title,
        artist: artist,
        album: album,
        kind: kind,
        externalId: externalId,
        sourceUrl: sourceUrl,
      ),
    );

    return LiquidGlassButton(
      enabled: liquidGlass,
      style: isRequested
          ? LiquidGlassButtonStyle.tonal
          : LiquidGlassButtonStyle.primary,
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 6)
          : null,
      onPressed: onTap,
      icon: Icon(
        isRequested
            ? Icons.check_circle_rounded
            : Icons.add_circle_outline_rounded,
        size: iconSize,
      ),
      label: Text(
        isRequested ? l10n.commonRequested : l10n.commonRequest,
        style: labelStyle,
      ),
    );
  }
}

/// Shared numeric pill badge for expandable Chapters / Bookmarks sections.
class SectionCountChip extends StatelessWidget {
  const SectionCountChip({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = readLiquidGlassUiFromContext(context);
    final text = Text(
      '$count',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: scheme.onSurfaceVariant,
      ),
    );
    if (liquidGlass) {
      return LiquidGlassSurface(
        radius: AppSpacing.radiusMd,
        variant: LiquidGlassVariant.clear,
        enableBlur: false,
        enableShadow: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: text,
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: text,
    );
  }
}

/// Shared bottom-edge playback progress bar overlaid on artwork thumbnails.
class ArtworkProgressOverlay extends StatelessWidget {
  const ArtworkProgressOverlay({
    super.key,
    required this.progress,
    this.minHeight = 3.5,
  });

  final double progress;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.bottomCenter,
      child: LinearProgressIndicator(
        value: progress.clamp(0.0, 1.0),
        minHeight: minHeight,
        backgroundColor: AppTheme.scrimBlack.withValues(alpha: 0.65),
        valueColor: AlwaysStoppedAnimation<Color>(
          AppTheme.progressOverlayColor(scheme),
        ),
      ),
    );
  }
}
