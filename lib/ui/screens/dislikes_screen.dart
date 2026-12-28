import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';

class DislikesScreen extends ConsumerWidget {
  const DislikesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final dislikedIds = ref.watch(dislikedTracksProvider).toList();
    final jf = ref.read(jellyfinClientProvider);

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.dislikesScreenTitle),
      ),
      body: dislikedIds.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.dislikesEmptyScreen,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : FutureBuilder<List<AudioTrack>>(
              future: jf.getTracksByIds(dislikedIds),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final resolved = snap.data ?? const <AudioTrack>[];
                final byId = {for (final t in resolved) t.id: t};
                return Builder(
                  builder: (bodyContext) => ListView.builder(
                    padding: EdgeInsets.only(
                      top: liquidGlass
                          ? MediaQuery.paddingOf(bodyContext).top
                          : 0,
                      bottom: 120 + MediaQuery.paddingOf(bodyContext).bottom,
                    ),
                    itemCount: dislikedIds.length,
                    itemBuilder: (context, i) {
                      final id = dislikedIds[i];
                      final track = byId[id];
                      return ListTile(
                        leading: ArtworkImage(url: track?.artworkUrl, size: 46),
                        title: Text(
                          track?.title ?? l10n.trackFallbackTitle(id),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: track != null
                            ? Text(
                                '${track.artist}${track.album != null ? ' • ${track.album}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        trailing: IconButton(
                          icon: const Icon(Icons.close_rounded),
                          tooltip: l10n.menuRemoveDislike,
                          onPressed: () {
                            unawaited(
                              ref
                                  .read(dislikedTracksProvider.notifier)
                                  .toggle(id),
                            );
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}
