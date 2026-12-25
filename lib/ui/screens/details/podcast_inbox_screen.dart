import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../widgets/media_track_tile.dart';

class PodcastInboxScreen extends ConsumerWidget {
  const PodcastInboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final inboxAsync = ref.watch(podcastInboxProvider);
    final episodeStates = ref.watch(episodeStatesProvider).value ?? const {};

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.inboxTitle),
        actions: [
          IconButton(
            tooltip: l10n.inboxRefreshTooltip,
            icon: const Icon(Icons.refresh_rounded),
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
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 160),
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
          );
        },
      ),
    );
  }
}
