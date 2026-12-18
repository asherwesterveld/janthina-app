import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/app_routes.dart';
import '../widgets/artwork_image.dart';
import '../widgets/edge_safe_dismissible.dart';
import '../widgets/external_links.dart';
import '../widgets/media_track_tile.dart';
import '../widgets/simple_input_dialog.dart';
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
      builder: (_) => const SimpleInputDialog(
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
      builder: (_) => const SimpleInputDialog(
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
    final hasTrack = ref.watch(playbackProvider.select((s) => s.currentTrack != null));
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
                  ? 'Offline mode enabled'
                  : 'Offline mode disabled',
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
                  // System-wide Offline mode toggle right next to Library title
                  IconButton(
                    tooltip: downloadedOnly
                        ? 'Offline mode ON'
                        : 'Enable offline mode',
                    icon: Icon(
                      downloadedOnly
                          ? Icons.cloud_off_rounded
                          : Icons.cloud_off_outlined,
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

            // Active sort strip
            if (_sort != _LibrarySort.recent)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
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
    if (downloadedOnly) {
      final map = <String, AlbumItem>{};
      for (final d in dlState.items.values) {
        if (d.kind != MediaKind.music) continue;
        final title = (d.album != null && d.album!.isNotEmpty) ? d.album! : d.title;
        final key = d.albumId ?? 'dl_album:$title:${d.artist}';
        map.putIfAbsent(
          key,
          () => AlbumItem(
            id: key,
            title: title,
            artist: d.artist,
            artistId: d.artistId,
            artworkUrl: d.artworkUrl,
          ),
        );
      }
      final albums = _applySort(map.values.toList(), (a) => a.title);
      if (albums.isEmpty) {
        return Center(
          child: Text(
            'No downloaded albums',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        );
      }
      return _albumsGridView(albums);
    }
    return ref.watch(albumsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (allAlbums) {
            final albums = _applySort(allAlbums, (a) => a.title);
            return _albumsGridView(albums);
          },
        );
  }

  Widget _albumsGridView(List<AlbumItem> albums) {
    final scheme = Theme.of(context).colorScheme;
    if (albums.isEmpty) {
      return Center(
        child: Text(
          'No albums found',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return ListView.builder(
      key: const ValueKey('albums_list'),
      padding: const EdgeInsets.only(bottom: 180),
      itemCount: albums.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text(
              '${albums.length} ${albums.length == 1 ? 'album' : 'albums'}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          );
        }
        final album = albums[i - 1];
        final tag = 'lib_album_${album.id}';
        final subtitle = [
          album.artist,
          if (album.year != null) '${album.year}',
        ].join(' • ');
        return ListTile(
          leading: Hero(
            tag: tag,
            child: ArtworkImage(
              url: album.artworkUrl,
              size: 52,
            ),
          ),
          title: Text(
            album.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: IconButton(
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onPressed: () => showAlbumOptionsSheet(context, ref, album),
          ),
          onTap: () => Navigator.push(
            context,
            buildZoomFadeRoute(
              AlbumDetailScreen(album: album, heroTag: tag),
            ),
          ),
        );
      },
    );
  }

  Widget _buildArtists(WidgetRef ref, bool downloadedOnly) {
    final scheme = Theme.of(context).colorScheme;
    final dlState = ref.watch(downloadsProvider);
    final allSongs = ref.watch(songsProvider).value ?? const <AudioTrack>[];
    final songCountsById = <String, int>{};
    final songCountsByName = <String, int>{};
    var totalSongs = 0;

    if (downloadedOnly) {
      for (final d in dlState.items.values) {
        if (d.kind != MediaKind.music) continue;
        totalSongs++;
        if (d.artistId != null && d.artistId!.isNotEmpty) {
          songCountsById[d.artistId!] = (songCountsById[d.artistId!] ?? 0) + 1;
        }
        final key = d.artist.trim().toLowerCase();
        if (key.isNotEmpty) {
          songCountsByName[key] = (songCountsByName[key] ?? 0) + 1;
        }
      }
    } else {
      for (final s in allSongs) {
        if (s.kind != MediaKind.music) continue;
        totalSongs++;
        if (s.artistId != null && s.artistId!.isNotEmpty) {
          songCountsById[s.artistId!] = (songCountsById[s.artistId!] ?? 0) + 1;
        }
        final key = s.artist.trim().toLowerCase();
        if (key.isNotEmpty) {
          songCountsByName[key] = (songCountsByName[key] ?? 0) + 1;
        }
      }
    }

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
              itemCount: artists.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                    child: Text(
                      totalSongs > 0
                          ? '${artists.length} ${artists.length == 1 ? 'artist' : 'artists'} • $totalSongs songs'
                          : '${artists.length} ${artists.length == 1 ? 'artist' : 'artists'}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                final artist = artists[i - 1];
                final count = songCountsById[artist.id] ??
                    songCountsByName[artist.name.trim().toLowerCase()];
                return ListTile(
                  leading: ArtworkImage(
                    url: artist.artworkUrl,
                    size: 48,
                    circular: true,
                  ),
                  title: Text(artist.name),
                  subtitle: count != null && count > 0
                      ? Text('$count ${count == 1 ? 'song' : 'songs'}')
                      : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onPressed: () =>
                        showArtistOptionsSheet(context, ref, artist),
                  ),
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
    final currentTrackId =
        ref.watch(playbackProvider.select((s) => s.currentTrack?.id));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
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
          return MediaTrackTile(
            track: song,
            isCurrent: currentTrackId == song.id,
            isPlaying: isPlaying,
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
                return MediaTrackTile(
                  track: song,
                  isCurrent: currentTrackId == song.id,
                  isPlaying: isPlaying,
                  onTap: () {
                    if (ref.read(settingsProvider).offlineMode) {
                      ref
                          .read(audioHandlerProvider)
                          .playQueue(songs, initialIndex: i);
                    } else {
                      unawaited(playTrackWithRadio(ref, song));
                    }
                  },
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
    if (downloadedOnly) {
      final map = <String, AlbumItem>{};
      for (final d in dlState.items.values) {
        if (d.kind != MediaKind.audiobook) continue;
        final title = (d.album != null && d.album!.isNotEmpty) ? d.album! : d.title;
        final key = d.albumId ?? d.album ?? d.trackId;
        map.putIfAbsent(
          key,
          () => AlbumItem(
            id: key,
            title: title,
            artist: d.artist,
            artistId: d.artistId,
            artworkUrl: d.artworkUrl,
            kind: MediaKind.audiobook,
          ),
        );
      }
      final books = _applySort(map.values.toList(), (b) => b.title);
      if (books.isEmpty) {
        return Center(
          child: Text(
            'No downloaded audiobooks',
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
    }
    return ref.watch(audiobooksProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (allBooks) {
            final books = _applySort(allBooks, (b) => b.title);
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
                final authorId = authorBooks.first.artistId;
                final jfPhoto = ref
                    .watch(authorPhotoProvider((name: name, id: authorId)))
                    .value;
                final artUrl = (jfPhoto != null && jfPhoto.isNotEmpty)
                    ? jfPhoto
                    : authorBooks.first.artworkUrl;
                return ListTile(
                  leading: ArtworkImage(
                    url: artUrl,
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
                    MaterialPageRoute<void>(
                      builder: (_) => AuthorDetailScreen(
                        authorName: name,
                        authorId: authorId,
                        artworkUrl: artUrl,
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
  }

  Widget _buildEpisodeListTile(
    BuildContext context,
    WidgetRef ref,
    AudioTrack ep,
    List<AudioTrack> list,
    int index,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isDownloaded = ref.watch(
      downloadsProvider.select((s) => s.isDownloaded(ep.id)),
    );
    final dlProg = ref.watch(
      downloadProgressProvider.select((m) => m[ep.id]),
    );
    final shows = ref.read(podcastsProvider);
    final matchingShow = shows.cast<PodcastShow?>().firstWhere(
          (s) => s!.title.toLowerCase() == ep.artist.toLowerCase(),
          orElse: () => null,
        );
    final targetShow = matchingShow ??
        PodcastShow(
          feedUrl: ep.albumId ?? '',
          title: ep.artist.isNotEmpty ? ep.artist : 'Podcast',
          author: ep.artist,
          artworkUrl: ep.artworkUrl,
        );

    return EdgeSafeDismissible(
      key: ValueKey('lib_ep_${ep.id}_$index'),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 16),
        color: scheme.primary.withValues(alpha: 0.22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.queue_play_next_rounded, color: scheme.primary),
            const SizedBox(width: 8),
            Text(
              'Play next',
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Colors.redAccent.withValues(alpha: 0.25),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Remove from Inbox',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.inbox_outlined, color: Colors.redAccent),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await ref.read(audioHandlerProvider).enqueueNext(ep);
          if (context.mounted) {
            showAppToast(context, ref, 'Playing "${ep.title}" next');
          }
          return false;
        }
        await ref.read(libraryDbProvider).setEpisodeInInbox(ep.id, false);
        ref.invalidate(podcastInboxProvider);
        if (context.mounted) {
          showAppToast(
            context,
            ref,
            'Removed "${ep.title}" from Inbox',
            actionLabel: 'Undo',
            onAction: () async {
              await ref.read(libraryDbProvider).setEpisodeInInbox(ep.id, true);
              ref.invalidate(podcastInboxProvider);
            },
          );
        }
        return false;
      },
      child: ListTile(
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
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: dlProg != null
                  ? 'Cancel download'
                  : (isDownloaded ? 'Downloaded' : 'Download'),
              icon: dlProg != null
                  ? Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            value: dlProg,
                            strokeWidth: 2,
                          ),
                        ),
                        const Icon(Icons.close_rounded, size: 11),
                      ],
                    )
                  : Icon(
                      isDownloaded
                          ? Icons.download_done_rounded
                          : Icons.download_outlined,
                      size: 20,
                      color: isDownloaded ? scheme.primary : null,
                    ),
              onPressed: () {
                final mgr = ref.read(downloadManagerProvider);
                if (dlProg != null) {
                  unawaited(mgr.cancelDownload(ep.id));
                  showAppToast(context, ref, 'Download cancelled');
                } else if (isDownloaded) {
                  unawaited(mgr.deleteDownload(ep.id));
                } else {
                  unawaited(
                    mgr.downloadTrack(
                      ep,
                      maxCapMb: ref.read(settingsProvider).smartDownloadCapMb,
                    ),
                  );
                }
              },
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Episode info',
              icon: const Icon(Icons.info_outline_rounded, size: 20),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PodcastEpisodeDetailScreen(
                    episode: ep,
                    show: targetShow,
                  ),
                ),
              ),
            ),
          ],
        ),
        onTap: () => ref
            .read(audioHandlerProvider)
            .playQueue(list, initialIndex: index),
      ),
    );
  }

  Widget _buildEpisodes(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    if (downloadedOnly) {
      final raw = dlState.items.values
          .where((d) => d.kind == MediaKind.podcast)
          .toList()
        ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
      final episodes = _applySort(
        raw.map((d) => d.toAudioTrack()).toList(),
        (e) => e.title,
      );
      if (episodes.isEmpty) {
        return Center(
          child: Text(
            'No downloaded episodes',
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
        itemBuilder: (context, i) => _buildEpisodeListTile(
          context,
          ref,
          episodes[i],
          episodes,
          i,
        ),
      );
    }

    return ref.watch(podcastInboxProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (allEpisodes) {
            final episodes = _applySort(allEpisodes, (e) => e.title);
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
              itemBuilder: (context, i) => _buildEpisodeListTile(
                context,
                ref,
                episodes[i],
                episodes,
                i,
              ),
            );
          },
        );
  }

  Widget _buildPodcasts(WidgetRef ref, bool downloadedOnly) {
    final dlState = ref.watch(downloadsProvider);
    final raw = ref.watch(podcastsProvider);
    final inboxEpisodes =
        ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[];
    final inboxCounts = <String, int>{};
    for (final ep in inboxEpisodes) {
      final k = ep.artist.trim().toLowerCase();
      if (k.isNotEmpty) inboxCounts[k] = (inboxCounts[k] ?? 0) + 1;
    }

    final filtered = downloadedOnly
        ? raw
            .where((s) => dlState.items.values.any(
                  (d) =>
                      d.kind == MediaKind.podcast &&
                      (d.artist.toLowerCase() == s.title.toLowerCase() ||
                          (d.album?.toLowerCase() == s.title.toLowerCase())),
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
        final inboxCount =
            inboxCounts[show.title.trim().toLowerCase()] ?? 0;
        return ListTile(
          leading: ArtworkImage(
            url: show.artworkUrl,
            size: 52,
            kind: MediaKind.podcast,
          ),
          title: Text(show.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '$inboxCount in inbox • ${show.author}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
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
