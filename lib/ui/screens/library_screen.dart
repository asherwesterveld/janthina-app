import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/external_links.dart';
import 'detail_screens.dart';

enum _LibraryTab { albums, artists, songs, playlists, audiobooks, podcasts, downloads }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  _LibraryTab _tab = _LibraryTab.albums;

  Future<void> _showAddRssDialog() async {
    final url = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (_) => const _AddRssDialog(),
    );

    if (url != null && url.isNotEmpty && mounted) {
      try {
        await ref.read(podcastsProvider.notifier).subscribeByUrl(url);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Subscribed to podcast!')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to parse RSS: $e')),
          );
        }
      }
    }
  }

  void _openPodcastDiscover() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const _PodcastDiscoverScreen(),
      ),
    );
  }

  void _openPodcastInbox() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const _PodcastInboxScreen(),
      ),
    );
  }

  Future<void> _showOpmlMenu() async {
    final shows = ref.read(podcastsProvider);
    final svc = ref.read(podcastServiceProvider);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'OPML Import / Export',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy OPML export to clipboard'),
              subtitle: Text('${shows.length} subscribed podcasts'),
              onTap: () {
                final xml = svc.exportOpml(shows);
                Clipboard.setData(ClipboardData(text: xml));
                Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('OPML copied to clipboard!')),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.paste_rounded),
              title: const Text('Import OPML from clipboard'),
              onTap: () async {
                Navigator.pop(ctx);
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                final text = data?.text ?? '';
                if (text.isEmpty) return;
                try {
                  final urls = svc.parseOpmlFeedUrls(text);
                  for (final u in urls) {
                    await ref.read(podcastsProvider.notifier).subscribeByUrl(u);
                  }
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Imported ${urls.length} podcasts!')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('OPML import failed: $e')),
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 6),
            child: Row(
              children: [
                const Text(
                  'Library',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 22),
                ),
                const Spacer(),
                if (_tab == _LibraryTab.podcasts) ...[
                  IconButton(
                    onPressed: _openPodcastInbox,
                    icon: const Icon(Icons.inbox_rounded, size: 20),
                    tooltip: 'New Episodes Inbox',
                  ),
                  IconButton(
                    onPressed: _openPodcastDiscover,
                    icon: const Icon(Icons.search_rounded, size: 20),
                    tooltip: 'Discover Podcasts',
                  ),
                  IconButton(
                    onPressed: _showAddRssDialog,
                    icon: const Icon(Icons.rss_feed_rounded, size: 20),
                    tooltip: 'Add RSS Feed',
                  ),
                  IconButton(
                    onPressed: _showOpmlMenu,
                    icon: const Icon(Icons.import_export_rounded, size: 20),
                    tooltip: 'OPML Import/Export',
                  ),
                ],
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                for (final entry in const [
                  (_LibraryTab.albums, 'Albums'),
                  (_LibraryTab.artists, 'Artists'),
                  (_LibraryTab.songs, 'Songs'),
                  (_LibraryTab.playlists, 'Playlists'),
                  (_LibraryTab.audiobooks, 'Audiobooks'),
                  (_LibraryTab.podcasts, 'Podcasts'),
                  (_LibraryTab.downloads, 'Downloads'),
                ]) ...[
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _tab == entry.$1,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _tab = entry.$1),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: switch (_tab) {
                _LibraryTab.albums => _buildAlbums(ref),
                _LibraryTab.artists => _buildArtists(ref),
                _LibraryTab.songs => _buildSongs(ref),
                _LibraryTab.playlists => _buildPlaylists(ref),
                _LibraryTab.audiobooks => _buildAudiobooks(ref),
                _LibraryTab.podcasts => _buildPodcasts(ref),
                _LibraryTab.downloads => _buildDownloads(ref),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlbums(WidgetRef ref) {
    return ref.watch(albumsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (albums) => GridView.builder(
            key: const ValueKey('albums_grid'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 160),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.78,
            ),
            itemCount: albums.length,
            itemBuilder: (context, i) {
              final album = albums[i];
              final tag = 'lib_album_${album.id}';
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.push(
                  context,
                  buildZoomFadeRoute(
                    AlbumDetailScreen(album: album, heroTag: tag),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, c) => Hero(
                          tag: tag,
                          child: ArtworkImage(
                            url: album.artworkUrl,
                            size: c.maxWidth,
                            radius: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      album.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      album.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
  }

  Widget _buildArtists(WidgetRef ref) {
    return ref.watch(artistsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (artists) => ListView.builder(
            key: const ValueKey('artists_list'),
            padding: const EdgeInsets.only(bottom: 160),
            itemCount: artists.length,
            itemBuilder: (context, i) {
              final artist = artists[i];
              return ListTile(
                leading: ArtworkImage(
                  url: artist.artworkUrl,
                  size: 48,
                  circular: true,
                ),
                title: Text(artist.name),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ArtistDetailScreen(artist: artist),
                  ),
                ),
              );
            },
          ),
        );
  }

  Widget _buildSongs(WidgetRef ref) {
    return ref.watch(songsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (songs) => ListView.builder(
            key: const ValueKey('songs_list'),
            padding: const EdgeInsets.only(bottom: 160),
            itemCount: songs.length,
            itemBuilder: (context, i) {
              final song = songs[i];
              return ListTile(
                leading: ArtworkImage(url: song.artworkUrl, size: 48),
                title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(song.artist, maxLines: 1),
                trailing: IconButton(
                  icon: const Icon(Icons.more_vert_rounded, size: 20),
                  onPressed: () => showTrackOptionsSheet(context, ref, song),
                ),
                onTap: () => ref
                    .read(audioHandlerProvider)
                    .playQueue(songs, initialIndex: i),
              );
            },
          ),
        );
  }

  Widget _buildPlaylists(WidgetRef ref) {
    return ref.watch(playlistsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (playlists) => ListView.builder(
            key: const ValueKey('playlists_list'),
            padding: const EdgeInsets.only(bottom: 160),
            itemCount: playlists.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return ListTile(
                  leading: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.favorite_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  title: const Text(
                    'Favorites',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Liked songs from Jellyfin'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const FavoritesDetailScreen(),
                    ),
                  ),
                );
              }
              final pl = playlists[i - 1];
              return ListTile(
                leading: ArtworkImage(url: pl.artworkUrl, size: 50),
                title: Text(pl.name),
                subtitle: pl.trackCount != null
                    ? Text('${pl.trackCount} tracks')
                    : null,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlaylistDetailScreen(playlist: pl),
                  ),
                ),
              );
            },
          ),
        );
  }

  Widget _buildAudiobooks(WidgetRef ref) {
    return ref.watch(audiobooksProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (books) {
            if (books.isEmpty) {
              return const Center(
                child: Text(
                  'No Jellyfin audiobooks found',
                  style: TextStyle(color: Colors.white54),
                ),
              );
            }
            return ListView.builder(
              key: const ValueKey('audiobooks_list'),
              padding: const EdgeInsets.only(bottom: 160),
              itemCount: books.length,
              itemBuilder: (context, i) {
                final book = books[i];
                return ListTile(
                  leading: ArtworkImage(
                    url: book.artworkUrl,
                    size: 52,
                    kind: MediaKind.audiobook,
                  ),
                  title: Text(book.title, maxLines: 1),
                  subtitle: Text(book.artist, maxLines: 1),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AlbumDetailScreen(album: book),
                    ),
                  ),
                );
              },
            );
          },
        );
  }

  Widget _buildPodcasts(WidgetRef ref) {
    final podcasts = ref.watch(podcastsProvider);
    if (podcasts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.podcasts_rounded, size: 48, color: Colors.white38),
              const SizedBox(height: 12),
              const Text(
                'No podcast subscriptions yet.\nSearch for a show or add an RSS feed!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _openPodcastDiscover,
                    icon: const Icon(Icons.search_rounded),
                    label: const Text('Search Podcasts'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _showAddRssDialog,
                    icon: const Icon(Icons.rss_feed_rounded),
                    label: const Text('Add RSS Feed'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      key: const ValueKey('podcasts_list'),
      padding: const EdgeInsets.only(bottom: 160),
      itemCount: podcasts.length,
      itemBuilder: (context, i) {
        final show = podcasts[i];
        return ListTile(
          leading: ArtworkImage(
            url: show.artworkUrl,
            size: 52,
            kind: MediaKind.podcast,
          ),
          title: Text(show.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(show.author, maxLines: 1),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PodcastDetailScreen(show: show),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDownloads(WidgetRef ref) {
    final dlState = ref.watch(downloadsProvider);
    final items = dlState.items.values.toList()
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No downloaded tracks yet.\nTap the download button on any album or track menu.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final tracks = items.map((e) => e.toAudioTrack()).toList();
    return ListView.builder(
      key: const ValueKey('downloads_list'),
      padding: const EdgeInsets.only(bottom: 160),
      itemCount: items.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              '${items.length} downloaded • ${dlState.formattedTotalSize}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          );
        }
        final item = items[i - 1];
        return ListTile(
          leading: ArtworkImage(
            url: item.artworkUrl,
            size: 48,
            kind: item.kind,
          ),
          title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${item.artist} • ${(item.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
            maxLines: 1,
          ),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            onPressed: () =>
                ref.read(downloadManagerProvider).deleteDownload(item.trackId),
          ),
          onTap: () => ref
              .read(audioHandlerProvider)
              .playQueue(tracks, initialIndex: i - 1),
        );
      },
    );
  }
}

class _PodcastInboxScreen extends ConsumerWidget {
  const _PodcastInboxScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inboxAsync = ref.watch(podcastInboxProvider);
    final storage = ref.watch(appStorageProvider);
    final playedIds = storage.loadPlayedIds();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Podcast Inbox'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(podcastInboxProvider),
          ),
        ],
      ),
      body: inboxAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading inbox: $e')),
        data: (episodes) {
          if (episodes.isEmpty) {
            return const Center(
              child: Text('Subscribe to podcasts to see new episodes here.'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 160),
            itemCount: episodes.length,
            itemBuilder: (context, i) {
              final ep = episodes[i];
              final isPlayed = playedIds.contains(ep.id);
              return ListTile(
                leading: ArtworkImage(
                  url: ep.artworkUrl,
                  size: 48,
                  kind: MediaKind.podcast,
                ),
                title: Text(
                  ep.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: isPlayed ? FontWeight.w400 : FontWeight.w600,
                  ),
                ),
                subtitle: Text(ep.artist, maxLines: 1),
                trailing: Icon(
                  isPlayed
                      ? Icons.check_circle_rounded
                      : Icons.play_circle_outline_rounded,
                ),
                onTap: () => ref
                    .read(audioHandlerProvider)
                    .playQueue(episodes, initialIndex: i),
              );
            },
          );
        },
      ),
    );
  }
}

class _AddRssDialog extends StatefulWidget {
  const _AddRssDialog();

  @override
  State<_AddRssDialog> createState() => _AddRssDialogState();
}

class _AddRssDialogState extends State<_AddRssDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Podcast RSS Feed'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.url,
        inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
        decoration: const InputDecoration(
          hintText: 'https://feeds.example.com/podcast.xml',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: const Text('Subscribe'),
        ),
      ],
    );
  }
}

class _PodcastDiscoverScreen extends ConsumerStatefulWidget {
  const _PodcastDiscoverScreen();

  @override
  ConsumerState<_PodcastDiscoverScreen> createState() =>
      _PodcastDiscoverScreenState();
}

class _PodcastDiscoverScreenState
    extends ConsumerState<_PodcastDiscoverScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  List<PodcastShow> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.isEmpty) {
      setState(() {
        _loading = false;
        _results = const [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    setState(() => _loading = true);
    try {
      final found = await ref.read(podcastServiceProvider).searchPodcasts(q);
      if (mounted) {
        setState(() {
          _results = found;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subs = ref.watch(podcastsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Discover Podcasts')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              onChanged: _onChanged,
              onSubmitted: _search,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search podcasts by name or topic...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _results.isEmpty
                    ? const Center(
                        child: Text(
                          'Type a podcast name to search & subscribe',
                          style: TextStyle(color: Colors.white54),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 160),
                        itemCount: _results.length,
                        itemBuilder: (context, i) {
                          final show = _results[i];
                          final isSub =
                              subs.any((s) => s.feedUrl == show.feedUrl);
                          return ListTile(
                            leading: ArtworkImage(
                              url: show.artworkUrl,
                              size: 50,
                              kind: MediaKind.podcast,
                            ),
                            title: Text(
                              show.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              show.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: FilledButton.tonal(
                              onPressed: () {
                                final notifier =
                                    ref.read(podcastsProvider.notifier);
                                if (isSub) {
                                  notifier.unsubscribe(show.feedUrl);
                                } else {
                                  notifier.subscribe(show);
                                }
                              },
                              child: Text(isSub ? 'Added' : 'Add'),
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => PodcastDetailScreen(show: show),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
