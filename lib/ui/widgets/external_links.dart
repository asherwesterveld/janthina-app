import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/radio_service.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/url_utils.dart';
import '../../l10n/l10n.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import 'artwork_image.dart';
import 'liquid_glass.dart';
import 'media_context_menu.dart';
import 'simple_input_dialog.dart';

class ExternalLinks {
  static Future<void> launch(String url, {BuildContext? context}) async {
    final ok = await safeLaunchUrl(url);
    if (!ok && context != null && context.mounted) {
      final liquidGlass = readLiquidGlassUiFromContext(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          buildLiquidGlassSnackBar(
            context,
            liquidGlass: liquidGlass,
            message: l10nOf(context).actionOpenAppError,
          ),
        );
    }
  }
}

class _ExternalService {
  const _ExternalService({
    required this.name,
    required this.color,
    required this.icon,
    this.badgeText,
    required this.buildUrl,
  });

  final String name;
  final Color color;
  final IconData icon;
  final String? badgeText;
  final String Function(String encodedQuery, String rawQuery) buildUrl;
}

final List<_ExternalService> _podcastExternalServices = [
  _ExternalService(
    name: 'Apple Podcasts',
    color: AppTheme.externalServiceColor('apple_podcasts'),
    icon: Icons.podcasts_rounded,
    buildUrl: (q, _) => 'https://podcasts.apple.com/search?term=$q',
  ),
  _ExternalService(
    name: 'Castbox',
    color: AppTheme.externalServiceColor('castbox'),
    icon: Icons.podcasts_rounded,
    badgeText: 'CB',
    buildUrl: (q, _) => 'https://castbox.fm/search/$q',
  ),
  _ExternalService(
    name: 'Fountain',
    color: AppTheme.externalServiceColor('fountain'),
    icon: Icons.bolt_rounded,
    badgeText: 'F',
    buildUrl: (q, _) => 'https://fountain.fm/search?q=$q',
  ),
  _ExternalService(
    name: 'Google Search',
    color: AppTheme.externalServiceColor('google'),
    icon: Icons.travel_explore_rounded,
    badgeText: 'G',
    buildUrl: (q, _) => 'https://www.google.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Overcast',
    color: AppTheme.externalServiceColor('overcast'),
    icon: Icons.radio_rounded,
    buildUrl: (q, _) => 'https://www.google.com/search?q=site:overcast.fm+$q',
  ),
  _ExternalService(
    name: 'Pocket Casts',
    color: AppTheme.externalServiceColor('pocket_casts'),
    icon: Icons.podcasts_rounded,
    badgeText: 'PC',
    buildUrl: (q, _) => 'https://pocketcasts.com/search/?q=$q',
  ),
  _ExternalService(
    name: 'Podcast Addict',
    color: AppTheme.externalServiceColor('podcast_addict'),
    icon: Icons.podcasts_rounded,
    badgeText: 'PA',
    buildUrl: (q, _) => 'https://podcastaddict.com/?q=$q',
  ),
  _ExternalService(
    name: 'Podcast Index',
    color: AppTheme.externalServiceColor('podcast_index'),
    icon: Icons.rss_feed_rounded,
    buildUrl: (q, _) => 'https://podcastindex.org/search?q=$q',
  ),
  _ExternalService(
    name: 'Spotify',
    color: AppTheme.externalServiceColor('spotify'),
    icon: Icons.graphic_eq_rounded,
    buildUrl: (_, raw) =>
        'https://open.spotify.com/search/${Uri.encodeComponent(raw)}/shows',
  ),
  _ExternalService(
    name: 'YouTube',
    color: AppTheme.externalServiceColor('youtube'),
    icon: Icons.smart_display_rounded,
    buildUrl: (q, _) => 'https://www.youtube.com/results?search_query=$q',
  ),
  _ExternalService(
    name: 'YouTube Music',
    color: AppTheme.externalServiceColor('youtube'),
    icon: Icons.play_circle_filled_rounded,
    buildUrl: (q, _) => 'https://music.youtube.com/search?q=$q',
  ),
];

final List<_ExternalService> _audiobookExternalServices = [
  _ExternalService(
    name: 'Amazon',
    color: AppTheme.externalServiceColor('amazon'),
    icon: Icons.shopping_bag_rounded,
    badgeText: 'a',
    buildUrl: (q, _) => 'https://www.amazon.com/s?k=$q&i=stripbooks',
  ),
  _ExternalService(
    name: 'Audible',
    color: AppTheme.externalServiceColor('audible'),
    icon: Icons.headphones_rounded,
    badgeText: 'Au',
    buildUrl: (q, _) => 'https://www.audible.com/search?keywords=$q',
  ),
  _ExternalService(
    name: 'Goodreads',
    color: AppTheme.externalServiceColor('goodreads'),
    icon: Icons.menu_book_rounded,
    badgeText: 'g',
    buildUrl: (q, _) => 'https://www.goodreads.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Google Books',
    color: AppTheme.externalServiceColor('google'),
    icon: Icons.menu_book_rounded,
    badgeText: 'GB',
    buildUrl: (q, _) => 'https://www.google.com/search?tbm=bks&q=$q',
  ),
  _ExternalService(
    name: 'Google Search',
    color: AppTheme.externalServiceColor('google'),
    icon: Icons.travel_explore_rounded,
    badgeText: 'G',
    buildUrl: (q, _) => 'https://www.google.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Libby',
    color: AppTheme.externalServiceColor('libby'),
    icon: Icons.local_library_rounded,
    badgeText: 'L',
    buildUrl: (q, _) => 'https://libbyapp.com/search/query-$q/page-1',
  ),
  _ExternalService(
    name: 'Libro.fm',
    color: AppTheme.externalServiceColor('libro_fm'),
    icon: Icons.headphones_rounded,
    badgeText: 'Lf',
    buildUrl: (q, _) => 'https://libro.fm/search?q=$q',
  ),
  _ExternalService(
    name: 'StoryGraph',
    color: AppTheme.externalServiceColor('storygraph'),
    icon: Icons.auto_stories_rounded,
    badgeText: 'SG',
    buildUrl: (q, _) => 'https://app.thestorygraph.com/browse?search_term=$q',
  ),
  _ExternalService(
    name: 'YouTube',
    color: AppTheme.externalServiceColor('youtube'),
    icon: Icons.smart_display_rounded,
    buildUrl: (q, _) => 'https://www.youtube.com/results?search_query=$q',
  ),
];

final List<_ExternalService> _externalServices = [
  _ExternalService(
    name: 'Amazon Music',
    color: AppTheme.externalServiceColor('amazon_music'),
    icon: Icons.music_note_rounded,
    badgeText: 'a',
    buildUrl: (q, _) => 'https://music.amazon.com/search/$q',
  ),
  _ExternalService(
    name: 'Apple Music',
    color: AppTheme.externalServiceColor('apple_music'),
    icon: Icons.music_note_rounded,
    buildUrl: (q, _) => 'https://music.apple.com/us/search?term=$q',
  ),
  _ExternalService(
    name: 'Bandcamp',
    color: AppTheme.externalServiceColor('bandcamp'),
    icon: Icons.change_history_rounded,
    badgeText: 'bc',
    buildUrl: (q, _) => 'https://bandcamp.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Deezer',
    color: AppTheme.externalServiceColor('deezer'),
    icon: Icons.favorite_rounded,
    buildUrl: (q, _) => 'https://www.deezer.com/search/$q',
  ),
  _ExternalService(
    name: 'Google Search',
    color: AppTheme.externalServiceColor('google'),
    icon: Icons.travel_explore_rounded,
    badgeText: 'G',
    buildUrl: (q, _) => 'https://www.google.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Qobuz',
    color: AppTheme.externalServiceColor('qobuz'),
    icon: Icons.album_rounded,
    badgeText: 'Q',
    buildUrl: (q, _) => 'https://www.qobuz.com/us-en/search?q=$q',
  ),
  _ExternalService(
    name: 'SoundCloud',
    color: AppTheme.externalServiceColor('soundcloud'),
    icon: Icons.cloud_rounded,
    buildUrl: (q, _) => 'https://soundcloud.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Spotify',
    color: AppTheme.externalServiceColor('spotify'),
    icon: Icons.graphic_eq_rounded,
    buildUrl: (_, raw) =>
        'https://open.spotify.com/search/${Uri.encodeComponent(raw)}',
  ),
  _ExternalService(
    name: 'Tidal',
    color: AppTheme.externalServiceColor('tidal'),
    icon: Icons.diamond_rounded,
    badgeText: 'T',
    buildUrl: (q, _) => 'https://listen.tidal.com/search?q=$q',
  ),
  _ExternalService(
    name: 'YouTube',
    color: AppTheme.externalServiceColor('youtube'),
    icon: Icons.smart_display_rounded,
    buildUrl: (q, _) => 'https://www.youtube.com/results?search_query=$q',
  ),
  _ExternalService(
    name: 'YouTube Music',
    color: AppTheme.externalServiceColor('youtube'),
    icon: Icons.play_circle_filled_rounded,
    buildUrl: (q, _) => 'https://music.youtube.com/search?q=$q',
  ),
];

Future<void> showAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref,
  AudioTrack track,
) async {
  if (track.isUnowned) return;
  if (!context.mounted) return;
  final liquidGlass = readLiquidGlassUi(ref);

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    constraints: modalSheetConstraints(context),
    backgroundColor: liquidGlass
        ? AppTheme.transparent
        : Theme.of(context).colorScheme.surfaceContainerLow,
    elevation: liquidGlass ? 0 : null,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => LiquidGlassSheetContainer(
      enabled: liquidGlass,
      child: MediaQuery.removePadding(
        context: ctx,
        removeLeft: true,
        removeRight: true,
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          bottom: !liquidGlass,
          child: Consumer(
            builder: (ctx, sheetRef, _) {
              final l10n = l10nOf(ctx);
              final isGlass = watchLiquidGlassUi(sheetRef);
              final playlistsAsync = sheetRef.watch(playlistsProvider);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(
                      l10n.playerAddToPlaylist,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.playlist_add_rounded),
                    title: Text(l10n.playlistNew),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final name = await showDialog<String>(
                        context: context,
                        builder: (dCtx) {
                          final dL10n = l10nOf(dCtx);
                          return SimpleInputDialog(
                            title: dL10n.playlistNew,
                            hintText: dL10n.playlistNameHint,
                            labelText: dL10n.playlistNameHint,
                            actionLabel: dL10n.commonCreate,
                            initialText: track.title,
                          );
                        },
                      );
                      if (name == null || name.isEmpty || !context.mounted) {
                        return;
                      }
                      try {
                        final synced = await ref
                            .read(offlineMutationServiceProvider)
                            .createPlaylist(name: name, itemIds: [track.id]);
                        if (!context.mounted) return;
                        ref.invalidate(playlistsProvider);
                        final cL10n = l10nOf(context);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            buildLiquidGlassSnackBar(
                              context,
                              liquidGlass: isGlass,
                              message: synced
                                  ? cL10n.playlistAddedTo(name)
                                  : cL10n.playlistSavedOfflineSync(name),
                            ),
                          );
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              buildLiquidGlassSnackBar(
                                context,
                                liquidGlass: isGlass,
                                message: l10nOf(
                                  context,
                                ).playlistCouldNotCreate('$e'),
                              ),
                            );
                        }
                      }
                    },
                  ),
                  playlistsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(l10n.playlistCouldNotLoad('$err')),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () =>
                                sheetRef.invalidate(playlistsProvider),
                            child: Text(l10n.commonRetry),
                          ),
                        ],
                      ),
                    ),
                    data: (playlists) {
                      if (playlists.isEmpty) return const SizedBox(height: 8);
                      return Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Divider(height: 8),
                            Flexible(
                              child: ListView.builder(
                                shrinkWrap: true,
                                itemCount: playlists.length,
                                itemBuilder: (_, i) {
                                  final pl = playlists[i];
                                  return ListTile(
                                    leading: ArtworkImage(
                                      url: pl.artworkUrl,
                                      size: 40,
                                    ),
                                    title: Text(
                                      pl.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: pl.trackCount != null
                                        ? Text(
                                            l10n.playlistTrackCount(
                                              pl.trackCount!,
                                            ),
                                          )
                                        : null,
                                    onTap: () async {
                                      Navigator.pop(ctx);
                                      if (!context.mounted) return;
                                      try {
                                        final synced = await ref
                                            .read(
                                              offlineMutationServiceProvider,
                                            )
                                            .addItemsToPlaylist(pl.id, [
                                              track.id,
                                            ]);
                                        if (!context.mounted) return;
                                        ref.invalidate(playlistsProvider);
                                        final cL10n = l10nOf(context);
                                        ScaffoldMessenger.of(context)
                                          ..hideCurrentSnackBar()
                                          ..showSnackBar(
                                            buildLiquidGlassSnackBar(
                                              context,
                                              liquidGlass: isGlass,
                                              message: synced
                                                  ? cL10n.playlistAddedTo(
                                                      pl.name,
                                                    )
                                                  : cL10n
                                                        .playlistSavedOfflineAdd(
                                                          pl.name,
                                                        ),
                                            ),
                                          );
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              buildLiquidGlassSnackBar(
                                                context,
                                                liquidGlass: isGlass,
                                                message: l10nOf(
                                                  context,
                                                ).playlistCouldNotAdd('$e'),
                                              ),
                                            );
                                        }
                                      }
                                    },
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

void showOpenInAnotherAppSheet(
  BuildContext context,
  String query, {
  MediaKind kind = MediaKind.music,
}) {
  final services = switch (kind) {
    MediaKind.podcast => _podcastExternalServices,
    MediaKind.audiobook => _audiobookExternalServices,
    MediaKind.music => _externalServices,
  };
  final encodedQuery = Uri.encodeQueryComponent(query);
  final liquidGlass = readLiquidGlassUiFromContext(context);
  unawaited(
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      constraints: modalSheetConstraints(context),
      backgroundColor: liquidGlass ? AppTheme.transparent : null,
      elevation: liquidGlass ? 0 : null,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => LiquidGlassSheetContainer(
        enabled: liquidGlass,
        child: MediaQuery.removePadding(
          context: ctx,
          removeLeft: true,
          removeRight: true,
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            bottom: !liquidGlass,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: liquidGlass ? 4 : 12),
                    child: ListTile(
                      title: Text(
                        l10nOf(ctx).commonOpenInAnotherApp,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 12),
                      itemCount: services.length,
                      itemBuilder: (_, i) {
                        final svc = services[i];
                        return ListTile(
                          leading: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: svc.color,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.center,
                            child: svc.badgeText != null
                                ? Text(
                                    svc.badgeText!,
                                    style: const TextStyle(
                                      color: AppTheme.mediaOverlayFg,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  )
                                : Icon(
                                    svc.icon,
                                    color: AppTheme.mediaOverlayFg,
                                    size: 18,
                                  ),
                          ),
                          title: Text(svc.name),
                          trailing: const Icon(
                            Icons.open_in_new_rounded,
                            size: 18,
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            unawaited(
                              ExternalLinks.launch(
                                svc.buildUrl(encodedQuery, query),
                                context: context,
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void showAppToast(
  BuildContext context,
  WidgetRef ref,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 3),
}) {
  final hasTrack = ref.read(playbackProvider).currentTrack != null;
  final liquidGlass = readLiquidGlassUi(ref);
  final bottomInset = MediaQuery.paddingOf(context).bottom;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      buildLiquidGlassSnackBar(
        context,
        liquidGlass: liquidGlass,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
        margin: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          (hasTrack ? 142 : 80) + bottomInset,
        ),
      ),
    );
}

Future<void> toggleMediaRequest(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  String artist = '',
  String? album,
  String kind = 'music',
  String? externalId,
  String? sourceUrl,
}) async {
  final existing = ref
      .read(mediaRequestsProvider.notifier)
      .findMatch(externalId: externalId, title: title, artist: artist);

  String? note;
  if (existing == null) {
    final rawNote = await showDialog<String>(
      context: context,
      builder: (dCtx) {
        final dL10n = l10nOf(dCtx);
        return SimpleInputDialog(
          title: dL10n.requestDialogTitle(title),
          hintText: dL10n.requestNoteHint,
          actionLabel: dL10n.commonRequest,
          maxLines: 3,
          minLines: 1,
          outlinedBorder: true,
        );
      },
    );
    if (rawNote == null || !context.mounted) return;
    note = rawNote.isEmpty ? null : rawNote;
  }

  try {
    final added = await ref
        .read(mediaRequestsProvider.notifier)
        .toggleRequest(
          title: title,
          artist: artist,
          album: album,
          kind: kind,
          externalId: externalId,
          sourceUrl: sourceUrl,
          notes: note,
        );
    if (!context.mounted) return;
    final l10n = l10nOf(context);
    showAppToast(
      context,
      ref,
      added ? l10n.requestAddedToast(title) : l10n.requestRemovedToast(title),
      duration: const Duration(seconds: 2),
    );
  } catch (e) {
    if (!context.mounted) return;
    showAppToast(context, ref, l10nOf(context).requestFailedToast('$e'));
  }
}

Future<void> submitOrStubMediaRequest(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  String artist = '',
  String? album,
  String kind = 'music',
  String? externalId,
  String? sourceUrl,
}) => toggleMediaRequest(
  context,
  ref,
  title: title,
  artist: artist,
  album: album,
  kind: kind,
  externalId: externalId,
  sourceUrl: sourceUrl,
);

Future<void> playTrackWithRadio(
  WidgetRef ref,
  AudioTrack seed, {
  BuildContext? context,
  bool showSnackbar = false,
}) async {
  if (seed.kind != MediaKind.music) return;
  final messenger = (showSnackbar && context != null)
      ? ScaffoldMessenger.of(context)
      : null;
  final handler = ref.read(audioHandlerProvider);
  final radio = ref.read(radioServiceProvider);

  // Start the tapped song immediately with 0ms delay.
  await handler.playSingle(seed, suppressAutoplayPrefetch: true);

  if (handler.snapshot.currentTrack?.id != seed.id ||
      handler.snapshot.queue.length != 1) {
    return;
  }
  final result = await radio.fetchRadio(seed);
  if (result == null) return;

  // Only append if the user hasn't switched away from this standalone seed.
  final snap = handler.snapshot;
  if (snap.currentTrack?.id == seed.id && snap.queue.length == 1) {
    await handler.enqueueAllLast(result.tracks);
    if (messenger != null && context != null && context.mounted) {
      final l10n = l10nOf(context);
      final liquidGlass = readLiquidGlassUi(ref);
      final label = result.source.split('+').contains('audiomuse')
          ? l10n.radioStartedAudioMuse
          : l10n.radioStarted;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          buildLiquidGlassSnackBar(
            context,
            liquidGlass: liquidGlass,
            message: label,
          ),
        );
    }
  }
}

void showTrackOptionsSheet(
  BuildContext context,
  WidgetRef ref,
  AudioTrack track, {
  VoidCallback? onOpenAlbum,
  VoidCallback? onOpenArtist,
  VoidCallback? onRemoveFromPlaylist,
  bool isPodcastInbox = false,
}) {
  unawaited(
    showMediaContextMenu(
      context,
      ref,
      MediaMenuTarget.track(track),
      onOpenAlbum: onOpenAlbum,
      onOpenArtist: onOpenArtist,
      onRemoveFromPlaylist: onRemoveFromPlaylist,
    ),
  );
}

void showAlbumOptionsSheet(
  BuildContext context,
  WidgetRef ref,
  AlbumItem album,
) {
  unawaited(showMediaContextMenu(context, ref, MediaMenuTarget.album(album)));
}

void showArtistOptionsSheet(
  BuildContext context,
  WidgetRef ref,
  ArtistItem artist,
) {
  unawaited(showMediaContextMenu(context, ref, MediaMenuTarget.artist(artist)));
}

String _stripHtml(String input) {
  return input
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ')
      .trim();
}

void showEpisodeDetailsSheet(
  BuildContext context,
  WidgetRef ref,
  AudioTrack episode,
) {
  final notes = episode.description != null && episode.description!.isNotEmpty
      ? _stripHtml(episode.description!)
      : l10nOf(context).infoNoShowNotes;
  final liquidGlass = readLiquidGlassUi(ref);
  unawaited(
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      constraints: modalSheetConstraints(context),
      backgroundColor: liquidGlass
          ? AppTheme.transparent
          : Theme.of(context).colorScheme.surfaceContainerLow,
      elevation: liquidGlass ? 0 : null,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => LiquidGlassSheetContainer(
        enabled: liquidGlass,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          minChildSize: 0.35,
          builder: (innerCtx, scrollCtrl) => MediaQuery.removePadding(
            context: innerCtx,
            removeLeft: true,
            removeRight: true,
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              bottom: !liquidGlass,
              child: ListView(
                controller: scrollCtrl,
                padding: EdgeInsets.fromLTRB(
                  20,
                  liquidGlass ? 10 : 14,
                  20,
                  24,
                ),
                children: [
                  if (!liquidGlass) ...[
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArtworkImage(
                        url: episode.artworkUrl,
                        size: 64,
                        radius: 10,
                        kind: MediaKind.podcast,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              episode.title,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${episode.artist}${episode.duration > Duration.zero ? ' • ${formatDuration(episode.duration)}' : ''}',
                              style: TextStyle(
                                fontSize: 13,
                                color: Theme.of(ctx)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  LiquidGlassButton(
                    enabled: liquidGlass,
                    expand: true,
                    onPressed: () {
                      Navigator.pop(ctx);
                      unawaited(
                        ref.read(audioHandlerProvider).playSingle(episode),
                      );
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10nOf(ctx).episodePlay),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    l10nOf(ctx).infoShowNotesHeading,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    notes,
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
