import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/external_links.dart';
import 'detail_screens.dart';

enum _LibraryCategory {
  playlists,
  songs,
  albums,
  artists,
  audiobooks,
  authors,
  podcasts,
  episodes,
}

enum _LibrarySort { recent, aToZ, zToA }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  _LibraryCategory? _category;
  _LibrarySort _sort = _LibrarySort.recent;

  List<T> _applySort<T>(List<T> list, String Function(T) keyOf) {
    if (_sort == _LibrarySort.recent) return list;
    final copy = List<T>.from(list);
    copy.sort((a, b) {
      final cmp = keyOf(a).toLowerCase().compareTo(keyOf(b).toLowerCase());
      return _sort == _LibrarySort.aToZ ? cmp : -cmp;
    });
    return copy;
  }

  void _showNewMenu() {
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
              ListTile(
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('New Playlist'),
                subtitle: const Text('Create a playlist on your Jellyfin server'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCreatePlaylistDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.rss_feed_rounded),
                title: const Text('Add Podcast RSS'),
                subtitle: const Text('Subscribe by RSS feed URL'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddRssDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCreatePlaylistDialog() async {
    final name = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (_) => const _SimpleInputDialog(
        title: 'New Playlist',
        hintText: 'Playlist name',
        actionLabel: 'Create',
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    try {
      await ref
          .read(jellyfinClientProvider)
          .createPlaylist(name: name, itemIds: const []);
      ref.invalidate(playlistsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Created playlist "$name"')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create playlist: $e')),
        );
      }
    }
  }

  Future<void> _showAddRssDialog() async {
    final url = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (_) => const _SimpleInputDialog(
        title: 'Add Podcast RSS Feed',
        hintText: 'https://feeds.example.com/podcast.xml',
        actionLabel: 'Subscribe',
        isUrl: true,
      ),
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasTrack = ref.watch(playbackProvider).currentTrack != null;
    final settings = ref.watch(settingsProvider);
    final downloadedOnly = settings.offlineMode;

    void toggleDownloadsOnly() {
      final next = !downloadedOnly;
      ref
          .read(settingsProvider.notifier)
          .update(settings.copyWith(offlineMode: next));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              next
                  ? 'Downloads-only mode enabled (system-wide)'
                  : 'Downloads-only mode disabled',
            ),
          ),
        );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
              child: Row(
                children: [
                  const Text(
                    'Library',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 22),
                  ),
                  const SizedBox(width: 8),
                  // System-wide Downloads-only / Offline mode toggle right next to Library title
                  IconButton(
                    tooltip: downloadedOnly
                        ? 'Downloads-only mode ON'
                        : 'Enable Downloads-only mode',
                    icon: Icon(
                      downloadedOnly
                          ? Icons.download_done_rounded
                          : Icons.download_outlined,
                      color: downloadedOnly
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    onPressed: toggleDownloadsOnly,
                  ),
                  const Spacer(),
                  PopupMenuButton<_LibrarySort>(
                    tooltip: 'Sort',
                    icon: Icon(
                      Icons.sort_rounded,
                      color: _sort != _LibrarySort.recent
                          ? scheme.primary
                          : null,
                    ),
                    initialValue: _sort,
                    onSelected: (v) => setState(() => _sort = v),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: _LibrarySort.recent,
                        child: Text('Recent'),
                      ),
                      PopupMenuItem(
                        value: _LibrarySort.aToZ,
                        child: Text('A – Z'),
                      ),
                      PopupMenuItem(
                        value: _LibrarySort.zToA,
                        child: Text('Z – A'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Clean category chips (no Downloads pill; separate Authors & Episodes)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Row(
                children: [
                  for (final entry in const [
                    (_LibraryCategory.playlists, 'Playlists'),
                    (_LibraryCategory.songs, 'Songs'),
                    (_LibraryCategory.albums, 'Albums'),
                    (_LibraryCategory.artists, 'Artists'),
                    (_LibraryCategory.audiobooks, 'Books'),
                    (_LibraryCategory.authors, 'Authors'),
                    (_LibraryCategory.podcasts, 'Podcasts'),
                    (_LibraryCategory.episodes, 'Episodes'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: _category == entry.$1,
                      showCheckmark: false,
                      onSelected: (sel) => setState(
                        () => _category = sel ? entry.$1 : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),

            // Active filters / sort strip
            if (downloadedOnly || _sort != _LibrarySort.recent)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    if (downloadedOnly) ...[
                      InputChip(
                        avatar: Icon(
                          Icons.download_done_rounded,
                          size: 16,
                          color: scheme.primary,
                        ),
                        label: const Text(
                          'Downloads only',
                          style: TextStyle(fontSize: 12),
                        ),
                        visualDensity: VisualDensity.compact,
                        onDeleted: toggleDownloadsOnly,
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (_sort != _LibrarySort.recent)
                      InputChip(
                        avatar: Icon(
                          Icons.sort_rounded,
                          size: 16,
                          color: scheme.primary,
                        ),
                        label: Text(
                          _sort == _LibrarySort.aToZ
                              ? 'Sort: A – Z'
                              : 'Sort: Z – A',
                          style: const TextStyle(fontSize: 12),
                        ),
                        visualDensity: VisualDensity.compact,
                        onDeleted: () =>
                            setState(() => _sort = _LibrarySort.recent),
                      ),
                  ],
                ),
              ),

            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: switch (_category) {
                  null => _buildRecentActivity(ref, downloadedOnly),
                  _LibraryCategory.playlists =>
                    _buildPlaylists(ref, downloadedOnly),
                  _LibraryCategory.songs => _buildSongs(ref, downloadedOnly),
                  _LibraryCategory.albums => _buildAlbums(ref, downloadedOnly),
                  _LibraryCategory.artists =>
                    _buildArtists(ref, downloadedOnly),
                  _LibraryCategory.audiobooks =>
                    _buildAudiobooks(ref, downloadedOnly),
                  _LibraryCategory.authors =>
                    _buildAuthors(ref, downloadedOnly),
                  _LibraryCategory.podcasts =>
                    _buildPodcasts(ref, downloadedOnly),
                  _LibraryCategory.episodes =>
                    _buildEpisodes(ref, downloadedOnly),
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: hasTrack ? 128 : 62),
        child: FloatingActionButton.extended(
          heroTag: 'library_new_fab',
          onPressed: _showNewMenu,
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'New',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentActivity(WidgetRef ref, bool downloadedOnly) {
    final scheme = Theme.of(context).colorScheme;
    final favs = ref.watch(favoritesProvider);
    final podcasts = _applySort(ref.watch(podcastsProvider), (p) => p.title);
    final dlState = ref.watch(downloadsProvider);
    final playlists = _applySort(
      ref.watch(playlistsProvider).value ?? const <PlaylistItem>[],
      (p) => p.name,
    );
    final albums = _applySort(
      ref.watch(albumsProvider).value ?? const <AlbumItem>[],
      (a) => a.title,
    );
    final artists = _applySort(
      ref.watch(artistsProvider).value ?? const <ArtistItem>[],
      (a) => a.name,
    );

    if (downloadedOnly) {
      return _buildDownloadedList(ref);
    }

    return ListView(
      key: const ValueKey('recent_activity'),
      padding: const EdgeInsets.only(bottom: 180),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            'Recent activity',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),

        // Pinned Favorites auto-playlist
        ListTile(
          leading: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [scheme.primary, scheme.secondary],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.favorite_rounded, color: Colors.white),
          ),
          title: const Text(
            'Liked Music',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text('Auto playlist • ${favs.length} tracks'),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const FavoritesDetailScreen(),
            ),
          ),
        ),

        // Pinned New Episodes auto-playlist
        if (podcasts.isNotEmpty)
          ListTile(
            leading: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.podcasts_rounded,
                color: scheme.onSecondaryContainer,
              ),
            ),
            title: const Text(
              'New Episodes',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Auto playlist • ${ref.watch(podcastInboxProvider).value?.length ?? 0} episodes',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PodcastInboxScreen(),
              ),
            ),
          ),

        // Playlists
        for (final pl in playlists.take(5))
          ListTile(
            leading: ArtworkImage(url: pl.artworkUrl, size: 52),
            title: Text(pl.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              'Playlist${pl.trackCount != null ? ' • ${pl.trackCount} tracks' : ''}',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PlaylistDetailScreen(playlist: pl),
              ),
            ),
          ),

        // Subscribed Podcasts
        for (final show in podcasts.take(4))
          ListTile(
            leading: ArtworkImage(
              url: show.artworkUrl,
              size: 52,
              kind: MediaKind.podcast,
            ),
            title: Text(show.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('Podcast • ${show.author}', maxLines: 1),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PodcastDetailScreen(show: show),
              ),
            ),
          ),

        // Recent Albums
        for (final album in albums.take(8))
          ListTile(
            leading: Hero(
              tag: 'recent_album_${album.id}',
              child: ArtworkImage(url: album.artworkUrl, size: 52),
            ),
            title: Text(album.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              'Album • ${album.artist}${album.year != null ? ' • ${album.year}' : ''}',
              maxLines: 1,
            ),
            onTap: () => Navigator.push(
              context,
              buildZoomFadeRoute(
                AlbumDetailScreen(
                  album: album,
                  heroTag: 'recent_album_${album.id}',
                ),
              ),
            ),
          ),

        // Artists
        for (final artist in artists.take(6))
          ListTile(
            leading: ArtworkImage(
              url: artist.artworkUrl,
              size: 52,
              circular: true,
            ),
            title: Text(artist.name),
            subtitle: const Text('Artist'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ArtistDetailScreen(artist: artist),
              ),
            ),
          ),

        if (dlState.items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              '${dlState.items.length} downloaded (${dlState.formattedTotalSize})',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  Widget _buildDownloadedList(WidgetRef ref) {
    final dlState = ref.watch(downloadsProvider);
    final raw = dlState.items.values.toList()
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    final items = _applySort(raw, (e) => e.title);

    if (items.isEmpty) {
      return Center(
        child: Text(
          'No downloaded items yet.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final tracks = items.map((e) => e.toAudioTrack()).toList();
    return ListView.builder(
      key: const ValueKey('downloads_filtered'),
      padding: const EdgeInsets.only(bottom: 180),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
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
              .playQueue(tracks, initialIndex: i),
        );
      },
    );
  }

  Widget _buildAlbums(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    return ref.watch(albumsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (allAlbums) {
            final filtered = downloadedOnly
                ? allAlbums
                    .where((a) => dlState.items.values.any((d) => d.albumId == a.id))
                    .toList()
                : allAlbums;
            final albums = _applySort(filtered, (a) => a.title);
            return GridView.builder(
              key: const ValueKey('albums_grid'),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 180),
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
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
  }

  Widget _buildArtists(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    return ref.watch(artistsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (allArtists) {
            final filtered = downloadedOnly
                ? allArtists
                    .where((a) => dlState.items.values.any((d) => d.artistId == a.id))
                    .toList()
                : allArtists;
            final artists = _applySort(filtered, (a) => a.name);
            return ListView.builder(
              key: const ValueKey('artists_list'),
              padding: const EdgeInsets.only(bottom: 180),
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
                    MaterialPageRoute<void>(
                      builder: (_) => ArtistDetailScreen(artist: artist),
                    ),
                  ),
                );
              },
            );
          },
        );
  }

  Widget _buildSongs(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    if (downloadedOnly) {
      final songs = _applySort(
        dlState.items.values
            .where((d) => d.kind == MediaKind.music)
            .map((d) => d.toAudioTrack())
            .toList(),
        (s) => s.title,
      );
      return ListView.builder(
        key: const ValueKey('songs_dl_list'),
        padding: const EdgeInsets.only(bottom: 180),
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
      );
    }

    return ref.watch(songsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (rawSongs) {
            final songs = _applySort(rawSongs, (s) => s.title);
            return ListView.builder(
              key: const ValueKey('songs_list'),
              padding: const EdgeInsets.only(bottom: 180),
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
            );
          },
        );
  }

  Widget _buildPlaylists(WidgetRef ref, bool downloadedOnly) {
    final favs = ref.watch(favoritesProvider);
    final dlState = ref.watch(downloadsProvider);
    final likedCount = downloadedOnly
        ? favs.where((t) => dlState.isDownloaded(t.id)).length
        : favs.length;
    return ref.watch(playlistsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (rawPlaylists) {
            final playlists = _applySort(rawPlaylists, (p) => p.name);
            return ListView.builder(
              key: const ValueKey('playlists_list'),
              padding: const EdgeInsets.only(bottom: 180),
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
                      'Liked Music',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('$likedCount liked songs'),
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
                    MaterialPageRoute<void>(
                      builder: (_) => PlaylistDetailScreen(playlist: pl),
                    ),
                  ),
                );
              },
            );
          },
        );
  }

  Widget _buildAudiobooks(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    return ref.watch(audiobooksProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (allBooks) {
            final filtered = downloadedOnly
                ? allBooks
                    .where((b) => dlState.items.values.any((d) => d.albumId == b.id))
                    .toList()
                : allBooks;
            final books = _applySort(filtered, (b) => b.title);
            if (books.isEmpty) {
              return Center(
                child: Text(
                  downloadedOnly
                      ? 'No downloaded audiobooks'
                      : 'No Jellyfin audiobooks found',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return ListView.builder(
              key: const ValueKey('audiobooks_list'),
              padding: const EdgeInsets.only(bottom: 180),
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
                    buildZoomFadeRoute(AlbumDetailScreen(album: book)),
                  ),
                );
              },
            );
          },
        );
  }

  Widget _buildAuthors(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    return ref.watch(audiobooksProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (allBooks) {
            final books = downloadedOnly
                ? allBooks
                    .where((b) => dlState.items.values.any((d) => d.albumId == b.id))
                    .toList()
                : allBooks;
            final authorMap = <String, List<AlbumItem>>{};
            for (final b in books) {
              authorMap.putIfAbsent(b.artist, () => []).add(b);
            }
            final names = _applySort(authorMap.keys.toList(), (n) => n);
            if (names.isEmpty) {
              return Center(
                child: Text(
                  downloadedOnly
                      ? 'No downloaded audiobook authors'
                      : 'No audiobook authors found',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return ListView.builder(
              key: const ValueKey('authors_list'),
              padding: const EdgeInsets.only(bottom: 180),
              itemCount: names.length,
              itemBuilder: (context, i) {
                final name = names[i];
                final authorBooks = authorMap[name]!;
                return ListTile(
                  leading: ArtworkImage(
                    url: authorBooks.first.artworkUrl,
                    size: 48,
                    circular: true,
                    kind: MediaKind.audiobook,
                  ),
                  title: Text(name),
                  subtitle: Text(
                    '${authorBooks.length} book${authorBooks.length == 1 ? '' : 's'}',
                  ),
                  onTap: () => Navigator.push(
                    context,
                    buildZoomFadeRoute(
                      AlbumDetailScreen(album: authorBooks.first),
                    ),
                  ),
                );
              },
            );
          },
        );
  }

  Widget _buildEpisodes(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    return ref.watch(podcastInboxProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (allEpisodes) {
            final filtered = downloadedOnly
                ? allEpisodes
                    .where((e) => dlState.isDownloaded(e.id))
                    .toList()
                : allEpisodes;
            final episodes = _applySort(filtered, (e) => e.title);
            if (episodes.isEmpty) {
              return Center(
                child: Text(
                  downloadedOnly
                      ? 'No downloaded episodes'
                      : 'No podcast episodes yet',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return ListView.builder(
              key: const ValueKey('episodes_list'),
              padding: const EdgeInsets.only(bottom: 180),
              itemCount: episodes.length,
              itemBuilder: (context, i) {
                final ep = episodes[i];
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
                  ),
                  subtitle: Text(ep.artist, maxLines: 1),
                  trailing: IconButton(
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onPressed: () => showTrackOptionsSheet(
                      context,
                      ref,
                      ep,
                      isPodcastInbox: true,
                    ),
                  ),
                  onTap: () => ref
                      .read(audioHandlerProvider)
                      .playQueue(episodes, initialIndex: i),
                );
              },
            );
          },
        );
  }

  Widget _buildPodcasts(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    final raw = ref.watch(podcastsProvider);
    final filtered = downloadedOnly
        ? raw
            .where((s) => dlState.items.values.any(
                  (d) => d.kind == MediaKind.podcast && d.artist == s.title,
                ))
            .toList()
        : raw;
    final podcasts = _applySort(filtered, (s) => s.title);
    if (podcasts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            downloadedOnly
                ? 'No podcasts with downloaded episodes.'
                : 'No podcast subscriptions yet.\nSearch for a podcast in Search or tap + New to add an RSS feed.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      key: const ValueKey('podcasts_list'),
      padding: const EdgeInsets.only(bottom: 180),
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
            MaterialPageRoute<void>(
              builder: (_) => PodcastDetailScreen(show: show),
            ),
          ),
        );
      },
    );
  }
}

class _SimpleInputDialog extends StatefulWidget {
  const _SimpleInputDialog({
    required this.title,
    required this.hintText,
    required this.actionLabel,
    this.isUrl = false,
  });

  final String title;
  final String hintText;
  final String actionLabel;
  final bool isUrl;

  @override
  State<_SimpleInputDialog> createState() => _SimpleInputDialogState();
}

class _SimpleInputDialogState extends State<_SimpleInputDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        autocorrect: !widget.isUrl,
        enableSuggestions: !widget.isUrl,
        keyboardType: widget.isUrl ? TextInputType.url : TextInputType.text,
        inputFormatters: widget.isUrl
            ? [FilteringTextInputFormatter.deny(RegExp(r'\s'))]
            : null,
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
        decoration: InputDecoration(hintText: widget.hintText),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}

class PodcastInboxScreen extends ConsumerWidget {
  const PodcastInboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inboxAsync = ref.watch(podcastInboxProvider);
    final storage = ref.watch(appStorageProvider);
    final playedIds = storage.loadPlayedIds();

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Episodes'),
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
                trailing: IconButton(
                  icon: const Icon(Icons.more_vert_rounded, size: 20),
                  onPressed: () => showTrackOptionsSheet(
                    context,
                    ref,
                    ep,
                    isPodcastInbox: true,
                  ),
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
