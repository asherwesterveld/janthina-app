import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/audio/radio_service.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import 'artwork_image.dart';
import 'media_context_menu.dart';

class ExternalLinks {
  static Future<void> launch(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
    color: const Color(0xFF9933CC),
    icon: Icons.podcasts_rounded,
    buildUrl: (q, _) => 'https://podcasts.apple.com/search?term=$q',
  ),
  _ExternalService(
    name: 'Castbox',
    color: const Color(0xFFF55B23),
    icon: Icons.podcasts_rounded,
    badgeText: 'CB',
    buildUrl: (q, _) => 'https://castbox.fm/search/$q',
  ),
  _ExternalService(
    name: 'Fountain',
    color: const Color(0xFF21242D),
    icon: Icons.bolt_rounded,
    badgeText: 'F',
    buildUrl: (q, _) => 'https://fountain.fm/search?q=$q',
  ),
  _ExternalService(
    name: 'Google Search',
    color: const Color(0xFF4285F4),
    icon: Icons.travel_explore_rounded,
    badgeText: 'G',
    buildUrl: (q, _) => 'https://www.google.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Overcast',
    color: const Color(0xFFFC7E0F),
    icon: Icons.radio_rounded,
    buildUrl: (q, _) => 'https://www.google.com/search?q=site:overcast.fm+$q',
  ),
  _ExternalService(
    name: 'Pocket Casts',
    color: const Color(0xFFF43E37),
    icon: Icons.podcasts_rounded,
    badgeText: 'PC',
    buildUrl: (q, _) => 'https://pocketcasts.com/search/?q=$q',
  ),
  _ExternalService(
    name: 'Podcast Addict',
    color: const Color(0xFFF48225),
    icon: Icons.podcasts_rounded,
    badgeText: 'PA',
    buildUrl: (q, _) => 'https://podcastaddict.com/?q=$q',
  ),
  _ExternalService(
    name: 'Podcast Index',
    color: const Color(0xFF1F2937),
    icon: Icons.rss_feed_rounded,
    buildUrl: (q, _) => 'https://podcastindex.org/search?q=$q',
  ),
  _ExternalService(
    name: 'Spotify',
    color: const Color(0xFF1DB954),
    icon: Icons.graphic_eq_rounded,
    buildUrl: (_, raw) =>
        'https://open.spotify.com/search/${Uri.encodeComponent(raw)}/shows',
  ),
  _ExternalService(
    name: 'YouTube',
    color: const Color(0xFFFF0000),
    icon: Icons.smart_display_rounded,
    buildUrl: (q, _) => 'https://www.youtube.com/results?search_query=$q',
  ),
  _ExternalService(
    name: 'YouTube Music',
    color: const Color(0xFFFF0000),
    icon: Icons.play_circle_filled_rounded,
    buildUrl: (q, _) => 'https://music.youtube.com/search?q=$q',
  ),
];

final List<_ExternalService> _audiobookExternalServices = [
  _ExternalService(
    name: 'Amazon',
    color: const Color(0xFFFF9900),
    icon: Icons.shopping_bag_rounded,
    badgeText: 'a',
    buildUrl: (q, _) => 'https://www.amazon.com/s?k=$q&i=stripbooks',
  ),
  _ExternalService(
    name: 'Audible',
    color: const Color(0xFFF7991C),
    icon: Icons.headphones_rounded,
    badgeText: 'Au',
    buildUrl: (q, _) => 'https://www.audible.com/search?keywords=$q',
  ),
  _ExternalService(
    name: 'Goodreads',
    color: const Color(0xFF553B08),
    icon: Icons.menu_book_rounded,
    badgeText: 'g',
    buildUrl: (q, _) => 'https://www.goodreads.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Google Books',
    color: const Color(0xFF4285F4),
    icon: Icons.menu_book_rounded,
    badgeText: 'GB',
    buildUrl: (q, _) => 'https://www.google.com/search?tbm=bks&q=$q',
  ),
  _ExternalService(
    name: 'Google Search',
    color: const Color(0xFF4285F4),
    icon: Icons.travel_explore_rounded,
    badgeText: 'G',
    buildUrl: (q, _) => 'https://www.google.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Libby',
    color: const Color(0xFF00829B),
    icon: Icons.local_library_rounded,
    badgeText: 'L',
    buildUrl: (q, _) => 'https://libbyapp.com/search/query-$q/page-1',
  ),
  _ExternalService(
    name: 'Libro.fm',
    color: const Color(0xFF1A1A1A),
    icon: Icons.headphones_rounded,
    badgeText: 'Lf',
    buildUrl: (q, _) => 'https://libro.fm/search?q=$q',
  ),
  _ExternalService(
    name: 'StoryGraph',
    color: const Color(0xFF1E3A5F),
    icon: Icons.auto_stories_rounded,
    badgeText: 'SG',
    buildUrl: (q, _) => 'https://app.thestorygraph.com/browse?search_term=$q',
  ),
  _ExternalService(
    name: 'YouTube',
    color: const Color(0xFFFF0000),
    icon: Icons.smart_display_rounded,
    buildUrl: (q, _) => 'https://www.youtube.com/results?search_query=$q',
  ),
];

final List<_ExternalService> _externalServices = [
  _ExternalService(
    name: 'Amazon Music',
    color: const Color(0xFF00A8E1),
    icon: Icons.music_note_rounded,
    badgeText: 'a',
    buildUrl: (q, _) => 'https://music.amazon.com/search/$q',
  ),
  _ExternalService(
    name: 'Apple Music',
    color: const Color(0xFFFA243C),
    icon: Icons.music_note_rounded,
    buildUrl: (q, _) => 'https://music.apple.com/us/search?term=$q',
  ),
  _ExternalService(
    name: 'Bandcamp',
    color: const Color(0xFF1DA0C3),
    icon: Icons.change_history_rounded,
    badgeText: 'bc',
    buildUrl: (q, _) => 'https://bandcamp.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Deezer',
    color: const Color(0xFFA238FF),
    icon: Icons.favorite_rounded,
    buildUrl: (q, _) => 'https://www.deezer.com/search/$q',
  ),
  _ExternalService(
    name: 'Google Search',
    color: const Color(0xFF4285F4),
    icon: Icons.travel_explore_rounded,
    badgeText: 'G',
    buildUrl: (q, _) => 'https://www.google.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Qobuz',
    color: const Color(0xFF1F242D),
    icon: Icons.album_rounded,
    badgeText: 'Q',
    buildUrl: (q, _) => 'https://www.qobuz.com/us-en/search?q=$q',
  ),
  _ExternalService(
    name: 'SoundCloud',
    color: const Color(0xFFFF5500),
    icon: Icons.cloud_rounded,
    buildUrl: (q, _) => 'https://soundcloud.com/search?q=$q',
  ),
  _ExternalService(
    name: 'Spotify',
    color: const Color(0xFF1DB954),
    icon: Icons.graphic_eq_rounded,
    buildUrl: (_, raw) =>
        'https://open.spotify.com/search/${Uri.encodeComponent(raw)}',
  ),
  _ExternalService(
    name: 'Tidal',
    color: const Color(0xFF111111),
    icon: Icons.diamond_rounded,
    badgeText: 'T',
    buildUrl: (q, _) => 'https://listen.tidal.com/search?q=$q',
  ),
  _ExternalService(
    name: 'YouTube',
    color: const Color(0xFFFF0000),
    icon: Icons.smart_display_rounded,
    buildUrl: (q, _) => 'https://www.youtube.com/results?search_query=$q',
  ),
  _ExternalService(
    name: 'YouTube Music',
    color: const Color(0xFFFF0000),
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

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    constraints: modalSheetConstraints(context),
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => MediaQuery.removePadding(
      context: ctx,
      removeLeft: true,
      removeRight: true,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Consumer(
        builder: (ctx, sheetRef, _) {
          final playlistsAsync = sheetRef.watch(playlistsProvider);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Add to playlist',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('New playlist'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ctrl = TextEditingController(text: track.title);
                  final name = await showDialog<String>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('New playlist'),
                      content: TextField(
                        controller: ctrl,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Playlist name',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () =>
                              Navigator.pop(dCtx, ctrl.text.trim()),
                          child: const Text('Create'),
                        ),
                      ],
                    ),
                  );
                  if (name == null || name.isEmpty) return;
                  try {
                    final synced = await ref
                        .read(offlineMutationServiceProvider)
                        .createPlaylist(name: name, itemIds: [track.id]);
                    ref.invalidate(playlistsProvider);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              synced
                                  ? 'Added to "$name"'
                                  : 'Saved offline — will sync "$name" when connected',
                            ),
                          ),
                        );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text('Could not create playlist: $e')),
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
                      Text('Could not load playlists: $err'),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => sheetRef.invalidate(playlistsProvider),
                        child: const Text('Retry'),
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
                                    ? Text('${pl.trackCount} tracks')
                                    : null,
                                onTap: () async {
                                  Navigator.pop(ctx);
                                  try {
                                    final synced = await ref
                                        .read(offlineMutationServiceProvider)
                                        .addItemsToPlaylist(
                                          pl.id,
                                          [track.id],
                                        );
                                    ref.invalidate(playlistsProvider);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              synced
                                                  ? 'Added to "${pl.name}"'
                                                  : 'Saved offline — will add to "${pl.name}" when connected',
                                            ),
                                          ),
                                        );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Could not add to playlist: $e',
                                            ),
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
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    constraints: modalSheetConstraints(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => MediaQuery.removePadding(
      context: ctx,
      removeLeft: true,
      removeRight: true,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: ListTile(
                title: Text(
                  'Open in another app',
                  style: TextStyle(fontWeight: FontWeight.w700),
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
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            )
                          : Icon(svc.icon, color: Colors.white, size: 18),
                    ),
                    title: Text(svc.name),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                    onTap: () {
                      Navigator.pop(ctx);
                      ExternalLinks.launch(svc.buildUrl(encodedQuery, query));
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
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, hasTrack ? 136 : 72),
        duration: duration,
        content: Text(message),
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(label: actionLabel, onPressed: onAction)
            : null,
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
  final existing = ref.read(mediaRequestsProvider.notifier).findMatch(
        externalId: externalId,
        title: title,
        artist: artist,
      );

  String? note;
  if (existing == null) {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text('Request "$title"'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(
            hintText: 'Optional note (edition, narrator, format...)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Request'),
          ),
        ],
      ),
    );
    final rawNote = ctrl.text.trim();
    ctrl.dispose();
    if (confirmed != true || !context.mounted) return;
    note = rawNote.isEmpty ? null : rawNote;
  }

  try {
    final added = await ref.read(mediaRequestsProvider.notifier).toggleRequest(
          title: title,
          artist: artist,
          album: album,
          kind: kind,
          externalId: externalId,
          sourceUrl: sourceUrl,
          notes: note,
        );
    if (!context.mounted) return;
    showAppToast(
      context,
      ref,
      added ? 'Requested "$title"' : 'Removed request for "$title"',
      duration: const Duration(seconds: 2),
    );
  } catch (e) {
    if (!context.mounted) return;
    showAppToast(context, ref, 'Request failed: $e');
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
}) =>
    toggleMediaRequest(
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
  final messenger =
      (showSnackbar && context != null) ? ScaffoldMessenger.of(context) : null;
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
      final label = result.source.split('+').contains('audiomuse')
          ? 'Started radio • AudioMuse-AI'
          : 'Started radio';
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(label)));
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
  showMediaContextMenu(
    context,
    ref,
    MediaMenuTarget.track(track),
    onOpenAlbum: onOpenAlbum,
    onOpenArtist: onOpenArtist,
    onRemoveFromPlaylist: onRemoveFromPlaylist,
  );
}

void showAlbumOptionsSheet(
  BuildContext context,
  WidgetRef ref,
  AlbumItem album,
) {
  showMediaContextMenu(
    context,
    ref,
    MediaMenuTarget.album(album),
  );
}

void showArtistOptionsSheet(
  BuildContext context,
  WidgetRef ref,
  ArtistItem artist,
) {
  showMediaContextMenu(
    context,
    ref,
    MediaMenuTarget.artist(artist),
  );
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
      : 'No show notes available for this episode.';
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    constraints: modalSheetConstraints(context),
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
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
          child: ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(ctx)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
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
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                ref.read(audioHandlerProvider).playSingle(episode);
              },
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Play Episode'),
            ),
            const SizedBox(height: 18),
            Text(
              'Show Notes',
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
  );
}
