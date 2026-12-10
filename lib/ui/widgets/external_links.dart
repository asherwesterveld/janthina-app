import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import 'artwork_image.dart';

class ExternalLinks {
  static Future<void> openYouTubeMusic(String query) => _launch(
        'https://music.youtube.com/search?q=${Uri.encodeQueryComponent(query)}',
      );

  static Future<void> openYouTube(String query) => _launch(
        'https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent(query)}',
      );

  static Future<void> openSpotify(String query) => _launch(
        'https://open.spotify.com/search/${Uri.encodeComponent(query)}',
      );

  static Future<void> openGoogle(String query) => _launch(
        'https://www.google.com/search?q=${Uri.encodeQueryComponent(query)}',
      );

  static Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

void showOpenInAnotherAppSheet(BuildContext context, String query) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Open in another app',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.play_circle_outline_rounded),
              title: const Text('YouTube Music'),
              onTap: () {
                Navigator.pop(ctx);
                ExternalLinks.openYouTubeMusic(query);
              },
            ),
            ListTile(
              leading: const Icon(Icons.smart_display_outlined),
              title: const Text('YouTube'),
              onTap: () {
                Navigator.pop(ctx);
                ExternalLinks.openYouTube(query);
              },
            ),
            ListTile(
              leading: const Icon(Icons.graphic_eq_rounded),
              title: const Text('Spotify'),
              onTap: () {
                Navigator.pop(ctx);
                ExternalLinks.openSpotify(query);
              },
            ),
            ListTile(
              leading: const Icon(Icons.travel_explore_rounded),
              title: const Text('Google Search'),
              onTap: () {
                Navigator.pop(ctx);
                ExternalLinks.openGoogle(query);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

void showRequestStubSnackbar(BuildContext context, String title) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Requested "$title" (connect Janthina server plugin to fulfill)'),
      ),
    );
}

void showTrackOptionsSheet(
  BuildContext context,
  WidgetRef ref,
  AudioTrack track, {
  VoidCallback? onOpenAlbum,
  VoidCallback? onOpenArtist,
  bool isPodcastInbox = false,
}) {
  final handler = ref.read(audioHandlerProvider);
  final query = '${track.title.replaceAll(' (Preview)', '')} ${track.artist}';
  final isUnowned = track.id.startsWith('preview:');

  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: ArtworkImage(
                  url: track.artworkUrl,
                  size: 48,
                  kind: track.kind,
                ),
                title: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(height: 16),
              if (isUnowned) ...[
                ListTile(
                  leading: const Icon(Icons.add_circle_outline_rounded),
                  title: const Text('Request'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showRequestStubSnackbar(context, track.title);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.open_in_new_rounded),
                  title: const Text('Open in another app'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showOpenInAnotherAppSheet(context, query);
                  },
                ),
              ] else ...[
                ListTile(
                  leading: const Icon(Icons.playlist_play_rounded),
                  title: const Text('Play next'),
                  onTap: () {
                    handler.enqueueNext(track);
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.queue_music_rounded),
                  title: const Text('Add to queue'),
                  onTap: () {
                    handler.enqueueLast(track);
                    Navigator.pop(ctx);
                  },
                ),
                Builder(
                  builder: (_) {
                    final dlMgr = ref.read(downloadManagerProvider);
                    final isDownloaded = dlMgr.state.isDownloaded(track.id);
                    return ListTile(
                      leading: Icon(
                        isDownloaded
                            ? Icons.download_done_rounded
                            : Icons.download_outlined,
                      ),
                      title: Text(
                        isDownloaded ? 'Remove download' : 'Download',
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        if (isDownloaded) {
                          dlMgr.deleteDownload(track.id);
                        } else {
                          final cap =
                              ref.read(settingsProvider).smartDownloadCapMb;
                          dlMgr.downloadTrack(track, maxCapMb: cap);
                        }
                      },
                    );
                  },
                ),
                if (isPodcastInbox)
                  ListTile(
                    leading: const Icon(Icons.inbox_outlined),
                    title: const Text('Remove from Inbox'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await ref
                          .read(appStorageProvider)
                          .setEpisodeInInbox(track.id, false);
                      ref.invalidate(podcastInboxProvider);
                    },
                  ),
                if (onOpenAlbum != null && track.albumId != null)
                  ListTile(
                    leading: const Icon(Icons.album_outlined),
                    title: const Text('Go to album'),
                    onTap: () {
                      Navigator.pop(ctx);
                      onOpenAlbum();
                    },
                  ),
                if (onOpenArtist != null && track.artistId != null)
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded),
                    title: const Text('Go to artist'),
                    onTap: () {
                      Navigator.pop(ctx);
                      onOpenArtist();
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.open_in_new_rounded),
                  title: const Text('Open in another app'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showOpenInAnotherAppSheet(context, query);
                  },
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
