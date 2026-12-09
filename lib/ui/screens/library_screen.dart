import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/artwork_image.dart';
import '../widgets/external_links.dart';
import 'detail_screens.dart';

enum _LibraryTab { albums, artists, songs, playlists, audiobooks, podcasts }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  _LibraryTab _tab = _LibraryTab.albums;

  Future<void> _showAddRssDialog() async {
    final ctrl = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Podcast RSS Feed'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'https://feeds.example.com/podcast.xml',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Subscribe'),
          ),
        ],
      ),
    );
    ctrl.dispose();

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
                if (_tab == _LibraryTab.podcasts)
                  TextButton.icon(
                    onPressed: _showAddRssDialog,
                    icon: const Icon(Icons.rss_feed_rounded, size: 18),
                    label: const Text('Add RSS'),
                  ),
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
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AlbumDetailScreen(album: album),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, c) => ArtworkImage(
                          url: album.artworkUrl,
                          size: c.maxWidth,
                          radius: 12,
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
            itemCount: playlists.length,
            itemBuilder: (context, i) {
              final pl = playlists[i];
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
              FilledButton.tonalIcon(
                onPressed: _showAddRssDialog,
                icon: const Icon(Icons.rss_feed_rounded),
                label: const Text('Add RSS Feed'),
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
}
