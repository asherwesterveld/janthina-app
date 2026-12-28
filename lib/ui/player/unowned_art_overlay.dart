import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/media_models.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/external_links.dart';
import '../widgets/liquid_glass.dart';

class UnownedArtOverlay extends ConsumerWidget {
  const UnownedArtOverlay({super.key, required this.track});

  final AudioTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liquidGlass = watchLiquidGlassUi(ref);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(14),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.transparent,
              AppTheme.scrimBlack.withValues(alpha: 0.78),
            ],
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: LiquidGlassButton(
                enabled: liquidGlass,
                expand: true,
                onPressed: () {
                  unawaited(
                    submitOrStubMediaRequest(
                      context,
                      ref,
                      title: track.title,
                      artist: track.artist,
                      album: track.album,
                      kind: track.kind.name,
                      externalId: track.id,
                      sourceUrl: track.externalUrl,
                    ),
                  );
                },
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: Text(
                  l10nOf(context).commonRequest,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LiquidGlassButton(
                enabled: liquidGlass,
                expand: true,
                style: LiquidGlassButtonStyle.tonal,
                onPressed: () => showOpenInAnotherAppSheet(
                  context,
                  '${track.title} ${track.artist}',
                  kind: track.kind,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(
                  l10nOf(context).commonOpenInApp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
