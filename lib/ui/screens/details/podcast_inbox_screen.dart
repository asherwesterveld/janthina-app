import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/media_track_tile.dart';

class PodcastInboxScreen extends ConsumerWidget {
  const PodcastInboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final inboxAsync = ref.watch(podcastInboxProvider);
    final episodeStates = ref.watch(episodeStatesProvider).value ?? const {};

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.inboxTitle),
        actions: [
          LiquidGlassIconButton(
            enabled: liquidGlass,
            tooltip: l10n.inboxRefreshTooltip,
            icon: Icons.refresh_rounded,
            onPressed: () => ref.invalidate(podcastInboxProvider),
          ),
        ],
      ),
      body: inboxAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(l10n.inboxLoadError('$e'))),
        data: (episodes) {
          if (episodes.isEmpty) {
            return Center(child: Text(l10n.inboxEmptyPrompt));
          }
          return Builder(
            builder: (bodyContext) => ListView.builder(
              padding: EdgeInsets.only(
                top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
                bottom:
                    AppSpacing.playerBottomClearance +
                    MediaQuery.paddingOf(bodyContext).bottom,
              ),
              itemCount: episodes.length,
              itemBuilder: (context, i) {
                final ep = episodes[i];
                final isPlayed = episodeStates[ep.id]?.played ?? false;
                return MediaTrackTile(
                  track: ep,
                  maxTitleLines: 2,
                  isPodcastInbox: true,
                  titleStyle: TextStyle(
                    fontWeight: isPlayed ? FontWeight.w400 : FontWeight.w600,
                  ),
                  onTap: () =>
                      unawaited(ref.read(audioHandlerProvider).playSingle(ep)),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
