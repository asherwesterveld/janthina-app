part of '../library_screen.dart';

extension _LibraryViewsHelper on _LibraryScreenState {
  Widget _buildMainScope({
    required bool downloadsOnly,
    required bool isGrid,
    required double bottomPadding,
    double topPadding = 0,
  }) {
    final l10n = l10nOf(context);
    final category = _category;
    final includePlaylists =
        category == null || category == _LibraryCategory.playlists;
    final includeSongs = category == _LibraryCategory.songs;
    final includeAlbums =
        category == null || category == _LibraryCategory.albums;
    final includeArtists =
        category == null || category == _LibraryCategory.artists;
    final includeBooks =
        category == null ||
        category == _LibraryCategory.books ||
        category == _LibraryCategory.authors;
    final includeAuthors =
        category == null || category == _LibraryCategory.authors;
    final includePodcasts =
        category == null || category == _LibraryCategory.podcasts;
    final includeEpisodes = category == _LibraryCategory.episodes;

    final dlState = ref.watch(downloadsProvider);
    final dlItems = dlState.items.values.toList();
    final dlIds = dlState.items.keys.toSet();
    final dlTimeById =
        ((includeSongs ||
                category == _LibraryCategory.books ||
                category == null) &&
            _sort == _LibrarySort.recentlyAdded)
        ? {for (final d in dlItems) d.trackId: d.downloadedAt}
        : const <String, DateTime>{};
    final needsResume =
        (_sort == _LibrarySort.recentActivity ||
            _sort == _LibrarySort.recentlyPlayed) &&
        category != _LibraryCategory.authors &&
        category != _LibraryCategory.podcasts;
    final resumeMap = needsResume
        ? (ref.watch(resumePositionsProvider).value ??
              const <String, ResumePositionRecord>{})
        : const <String, ResumePositionRecord>{};
    DateTime? resumeDateOf(String id) {
      final rec = resumeMap[id];
      if (rec == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(rec.updatedAt);
    }

    if (includeSongs) {
      final songs = _applySort(
        downloadsOnly
            ? dlItems
                  .where((t) => t.kind == MediaKind.music)
                  .map((d) => d.toAudioTrack())
                  .toList()
            : (ref.watch(songsProvider).value ?? const <AudioTrack>[]),
        (t) => t.title,
        secondaryOf: (t) =>
            _sort == _LibrarySort.albumAToZ ? (t.album ?? '') : t.artist,
        durationMsOf: (t) => t.duration.inMilliseconds,
        dateOf: (t) => _sort == _LibrarySort.recentlyAdded
            ? (dlTimeById[t.id] ?? t.publishedAt)
            : (resumeDateOf(t.id) ?? t.publishedAt),
        activeOf: (t) =>
            resumeMap.containsKey(t.id) || t.resumePosition > Duration.zero,
      );
      return _buildSongsListView(
        songs,
        dlIds,
        bottomPadding,
        topPadding: topPadding,
      );
    }

    if (includeEpisodes) {
      final inboxEpisodes =
          ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[];
      final episodes = _applySort(
        inboxEpisodes
            .where((e) => !downloadsOnly || dlIds.contains(e.id))
            .toList(),
        (e) => e.title,
        secondaryOf: (e) => e.artist,
        dateOf: (e) =>
            (_sort == _LibrarySort.recentActivity ||
                _sort == _LibrarySort.recentlyPlayed)
            ? (resumeDateOf(e.id) ?? e.publishedAt)
            : e.publishedAt,
        durationMsOf: (e) => e.duration.inMilliseconds,
        activeOf: (e) =>
            resumeMap.containsKey(e.id) || e.resumePosition > Duration.zero,
      );
      return _buildEpisodesListView(
        episodes,
        dlIds,
        bottomPadding,
        topPadding: topPadding,
      );
    }

    final rawAllAlbums = (includeAlbums || includeArtists)
        ? (ref.watch(albumsProvider).value ?? const <AlbumItem>[])
        : const <AlbumItem>[];
    final albumCountByArtistId = <String, int>{};
    final albumCountByArtistName = <String, int>{};
    if (includeArtists) {
      for (final a in rawAllAlbums) {
        if (a.artistId != null && a.artistId!.isNotEmpty) {
          albumCountByArtistId[a.artistId!] =
              (albumCountByArtistId[a.artistId!] ?? 0) + 1;
        }
        final lower = a.artist.trim().toLowerCase();
        if (lower.isNotEmpty) {
          albumCountByArtistName[lower] =
              (albumCountByArtistName[lower] ?? 0) + 1;
        }
      }
    }

    final latestAlbumOrder = <String, int>{};
    if (includeAlbums && _sort == _LibrarySort.recentlyAdded) {
      final homeLatest =
          ref.watch(homeFeedProvider).value?.latestAlbums ??
          const <AlbumItem>[];
      for (var i = 0; i < homeLatest.length; i++) {
        latestAlbumOrder[homeLatest[i].id] = homeLatest.length - i;
      }
    }

    final playlists = includePlaylists
        ? _applySort(
            (ref.watch(playlistsProvider).value ?? const <PlaylistItem>[])
                .where((p) => !downloadsOnly || dlIds.contains(p.id))
                .toList(),
            (p) => p.name,
            countOf: (p) => p.trackCount ?? 0,
            dateOf: (p) => resumeDateOf(p.id),
          )
        : const <PlaylistItem>[];
    final albums = includeAlbums
        ? _applySort(
            rawAllAlbums
                .where(
                  (a) =>
                      !downloadsOnly ||
                      dlItems.any(
                        (d) => d.albumId == a.id || d.trackId == a.id,
                      ),
                )
                .toList(),
            (a) => a.title,
            secondaryOf: (a) => a.artist,
            yearOf: (a) => a.year ?? 0,
            durationMsOf: (a) => a.duration.inMilliseconds,
            dateOf: (a) {
              if (_sort == _LibrarySort.recentlyAdded) {
                final rank = latestAlbumOrder[a.id];
                if (rank != null) {
                  return DateTime.fromMillisecondsSinceEpoch(
                    rank * 1000000000000,
                  );
                }
                if (a.year != null && a.year! > 0) return DateTime(a.year!);
                return null;
              }
              return resumeDateOf(a.id);
            },
            activeOf: (a) =>
                resumeMap.containsKey(a.id) || a.resumePosition > Duration.zero,
          )
        : const <AlbumItem>[];
    final artists = includeArtists
        ? _applySort(
            (ref.watch(artistsProvider).value ?? const <ArtistItem>[])
                .where(
                  (a) =>
                      !downloadsOnly ||
                      dlItems.any(
                        (d) =>
                            d.artistId == a.id ||
                            d.artist.toLowerCase() == a.name.toLowerCase(),
                      ),
                )
                .toList(),
            (a) => a.name,
            countOf: (a) =>
                albumCountByArtistId[a.id] ??
                albumCountByArtistName[a.name.trim().toLowerCase()] ??
                a.albumCount ??
                0,
            dateOf: (a) => resumeDateOf(a.id),
          )
        : const <ArtistItem>[];
    final books = includeBooks
        ? _applySort(
            (ref.watch(audiobooksProvider).value ?? const <AlbumItem>[])
                .where((b) => !downloadsOnly || dlIds.contains(b.id))
                .toList(),
            (b) => b.title,
            secondaryOf: (b) => b.artist,
            yearOf: (b) => b.year ?? 0,
            durationMsOf: (b) => b.duration.inMilliseconds,
            dateOf: (b) => _sort == _LibrarySort.recentlyAdded
                ? (dlTimeById[b.id] ??
                      (b.year != null && b.year! > 0
                          ? DateTime(b.year!)
                          : null))
                : resumeDateOf(b.id),
            activeOf: (b) =>
                resumeMap.containsKey(b.id) || b.resumePosition > Duration.zero,
          )
        : const <AlbumItem>[];
    final authors = includeAuthors
        ? _applySort(
            _buildAuthorList(books),
            (a) => a.name,
            countOf: (a) => a.bookCount,
          )
        : const <_AuthorGroup>[];
    final allPodcastEps = includePodcasts
        ? (ref.watch(allPodcastEpisodesProvider).value ?? const <AudioTrack>[])
        : const <AudioTrack>[];
    final podcasts = includePodcasts
        ? _applySort(
            ref.watch(podcastsProvider).where((p) {
              if (!downloadsOnly) return true;
              return allPodcastEps.any(
                (e) =>
                    (e.album ?? '').toLowerCase() == p.title.toLowerCase() &&
                    dlIds.contains(e.id),
              );
            }).toList(),
            (p) => p.title,
          )
        : const <PodcastShow>[];

    final entries = <_LibEntry>[];
    if (includePlaylists) {
      final favTracks = ref.watch(favoritesProvider);
      if (!downloadsOnly || favTracks.any((t) => dlIds.contains(t.id))) {
        entries.add(
          _LibEntry(
            id: 'pl_virtual_favorites',
            title: l10n.libraryScopeFavorites,
            subtitle: favTracks.isNotEmpty
                ? l10n.libraryFavoritesAutoSubtitle(favTracks.length)
                : l10n.libraryAutoPlaylist,
            artworkUrl: favTracks.isNotEmpty
                ? favTracks.first.artworkUrl
                : null,
            kind: MediaKind.music,
            menuTarget: MediaMenuTarget.playlist(
              PlaylistItem(
                id: 'virtual_favorites',
                name: l10n.libraryScopeFavorites,
                artworkUrl: favTracks.isNotEmpty
                    ? favTracks.first.artworkUrl
                    : null,
                trackCount: favTracks.length,
              ),
            ),
            onTap: () {
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const PlaylistDetailScreen.favorites(),
                  ),
                ),
              );
            },
          ),
        );
      }
      entries.addAll(
        playlists.map(
          (p) => _LibEntry(
            id: 'pl_${p.id}',
            title: p.name,
            subtitle: p.trackCount != null
                ? l10n.libraryCountSongs(
                    NumberFormat.decimalPattern().format(p.trackCount!),
                    p.trackCount!,
                  )
                : l10n.libraryPlaylistFallback,
            artworkUrl: p.artworkUrl,
            kind: MediaKind.music,
            isDownloaded: dlIds.contains(p.id),
            menuTarget: MediaMenuTarget.playlist(p),
            onTap: () {
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PlaylistDetailScreen(playlist: p),
                  ),
                ),
              );
            },
            onPlayNext: () async {
              final tracks = await ref
                  .read(jellyfinClientProvider)
                  .getPlaylistTracks(p.id);
              if (tracks.isEmpty) return false;
              for (final t in tracks.reversed) {
                await ref.read(audioHandlerProvider).enqueueNext(t);
              }
              return true;
            },
            onAddToQueue: () async {
              final tracks = await ref
                  .read(jellyfinClientProvider)
                  .getPlaylistTracks(p.id);
              if (tracks.isEmpty) return false;
              await ref.read(audioHandlerProvider).enqueueAllLast(tracks);
              return true;
            },
          ),
        ),
      );
    }
    if (includeAlbums) {
      entries.addAll(
        albums.map(
          (a) => _LibEntry(
            id: 'al_${a.id}',
            title: a.title,
            subtitle: a.artist,
            artworkUrl: a.artworkUrl,
            kind: MediaKind.music,
            isDownloaded: dlItems.any((d) => d.albumId == a.id),
            menuTarget: MediaMenuTarget.album(a),
            onTap: () {
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AlbumDetailScreen(album: a),
                  ),
                ),
              );
            },
            onPlayNext: () async {
              final tracks = await ref
                  .read(libraryRepositoryProvider)
                  .getAlbumTracks(a.id);
              if (tracks.isEmpty) return false;
              for (final t in tracks.reversed) {
                await ref.read(audioHandlerProvider).enqueueNext(t);
              }
              return true;
            },
            onAddToQueue: () async {
              final tracks = await ref
                  .read(libraryRepositoryProvider)
                  .getAlbumTracks(a.id);
              if (tracks.isEmpty) return false;
              await ref.read(audioHandlerProvider).enqueueAllLast(tracks);
              return true;
            },
          ),
        ),
      );
    }
    if (includeArtists) {
      entries.addAll(
        artists.map(
          (ar) => _LibEntry(
            id: 'ar_${ar.id}',
            title: ar.name,
            subtitle: ar.albumCount != null
                ? l10n.libraryCountAlbums(
                    NumberFormat.decimalPattern().format(ar.albumCount!),
                    ar.albumCount!,
                  )
                : l10n.libraryArtistFallback,
            artworkUrl: ar.artworkUrl,
            kind: MediaKind.music,
            isCircle: true,
            menuTarget: MediaMenuTarget.artist(ar),
            onTap: () {
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ArtistDetailScreen(artist: ar),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }
    if (category == null || category == _LibraryCategory.books) {
      entries.addAll(
        books.map((b) {
          final dur = b.duration;
          final pos = b.resumePosition;
          final progress = dur.inMilliseconds > 0
              ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
              : 0.0;
          return _LibEntry(
            id: 'bk_${b.id}',
            title: b.title,
            subtitle: b.artist,
            artworkUrl: b.artworkUrl,
            kind: MediaKind.audiobook,
            isBook: true,
            progress: progress,
            isDownloaded: dlIds.contains(b.id),
            menuTarget: MediaMenuTarget.album(b),
            onTap: () {
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AlbumDetailScreen(album: b),
                  ),
                ),
              );
            },
            onTogglePlayed: () {
              unawaited(() async {
                final played = progress >= 0.95;
                await ref
                    .read(libraryDbProvider)
                    .saveResumePosition(b.id, played ? Duration.zero : dur);
                ref.invalidate(audiobooksProvider);
              }());
            },
          );
        }),
      );
    }
    if (includeAuthors) {
      entries.addAll(
        authors.map(
          (au) => _LibEntry(
            id: 'au_${au.name}',
            title: au.name,
            subtitle: l10n.libraryCountBooks(
              NumberFormat.decimalPattern().format(au.bookCount),
              au.bookCount,
            ),
            artworkUrl: au.artworkUrl,
            kind: MediaKind.audiobook,
            isCircle: true,
            menuTarget: MediaMenuTarget.author(
              name: au.name,
              id: au.id,
              artworkUrl: au.artworkUrl,
            ),
            onTap: () {
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AuthorDetailScreen(
                      authorName: au.name,
                      authorId: au.id,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }
    if (includePodcasts) {
      entries.addAll(
        podcasts.map(
          (p) => _LibEntry(
            id: 'pod_${p.feedUrl}',
            title: p.title,
            subtitle: p.author.isNotEmpty
                ? p.author
                : l10n.libraryPodcastFallback,
            artworkUrl: p.artworkUrl,
            kind: MediaKind.podcast,
            isDownloaded: allPodcastEps.any(
              (e) =>
                  (e.album ?? '').toLowerCase() == p.title.toLowerCase() &&
                  dlIds.contains(e.id),
            ),
            menuTarget: MediaMenuTarget.podcastShow(p),
            onTap: () {
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PodcastDetailScreen(show: p),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            downloadsOnly ? l10n.homeNoDownloadedItems : l10n.libraryNothingYet,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    if (isGrid) {
      return _buildGrid(
        entries,
        topPadding: topPadding,
        bottomPadding: bottomPadding,
        bookAspect: _category == _LibraryCategory.books,
      );
    }
    return _buildEntryListView(
      entries,
      topPadding: topPadding,
      bottomPadding: bottomPadding,
    );
  }

  Widget _buildSongsListView(
    List<AudioTrack> songs,
    Set<String> dlIds,
    double bottomPadding, {
    double topPadding = 0,
  }) {
    final l10n = l10nOf(context);
    if (songs.isEmpty) {
      return Center(child: Text(l10n.libraryNoSongsFound));
    }
    final currentId = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id),
    );
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      itemCount: songs.length,
      itemBuilder: (context, i) {
        final track = songs[i];
        return MediaTrackTile(
          track: track,
          subtitle: dlIds.contains(track.id)
              ? l10n.librarySongDownloadedSubtitle(track.artist)
              : track.artist,
          isCurrent: track.id == currentId,
          isPlaying: isPlaying && track.id == currentId,
          onTap: () {
            unawaited(
              ref.read(audioHandlerProvider).playQueue(songs, initialIndex: i),
            );
          },
        );
      },
    );
  }

  Widget _buildEpisodesListView(
    List<AudioTrack> episodes,
    Set<String> dlIds,
    double bottomPadding, {
    double topPadding = 0,
  }) {
    if (episodes.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(top: topPadding),
        children: [
          const SizedBox(height: 120),
          Center(child: Text(l10nOf(context).libraryNoEpisodesInbox)),
        ],
      );
    }
    final epStates =
        ref.watch(episodeStatesProvider).value ??
        const <String, EpisodeStateRecord>{};
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      itemCount: episodes.length,
      itemBuilder: (context, i) {
        final ep = episodes[i];
        return PodcastEpisodeTile(
          keyPrefix: 'lib_ep',
          episode: ep,
          isPlayed: epStates[ep.id]?.played ?? false,
          isDownloaded: dlIds.contains(ep.id),
        );
      },
    );
  }

  Widget _buildGrid(
    List<_LibEntry> entries, {
    required double bottomPadding,
    required bool bookAspect,
    double topPadding = 0,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final liquidGlass = watchLiquidGlassUi(ref);
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    return LayoutBuilder(
      builder: (context, constraints) {
        const hPad = 16.0;
        const spacing = 10.0;
        final metrics = AdaptiveLayout.libraryGridMetrics(
          constraints.maxWidth - hPad * 2,
          spacing: spacing,
          bookAspect: bookAspect,
          textAllowance: 68.0 * textScale,
        );
        final artSize = metrics.tileWidth.clamp(120.0, 220.0);
        return GridView.builder(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            hPad,
            topPadding + 4,
            hPad,
            bottomPadding,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: metrics.crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: 12,
            mainAxisExtent: metrics.mainAxisExtent,
          ),
          itemCount: entries.length,
          itemBuilder: (context, i) {
            final e = entries[i];
            final artRadius =
                e.isCircle ? 999.0 : ((e.isBook && bookAspect) ? 6.0 : 8.0);
            final artworkStack = ClipRRect(
              borderRadius: BorderRadius.circular(artRadius),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ArtworkImage(
                    url: e.artworkUrl,
                    size: artSize,
                    radius: e.isCircle ? artSize / 2 : 8,
                    kind: e.kind,
                  ),
                  if (liquidGlass && e.isDownloaded && !e.isCircle)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: LiquidGlassSurface(
                        radius: 999,
                        enableBlur: false,
                        enableShadow: false,
                        tintColor: scheme.primary,
                        tintOpacity: 0.36,
                        borderColor: scheme.primary.withValues(alpha: 0.50),
                        padding: const EdgeInsets.all(3),
                        child: Icon(
                          Icons.download_done_rounded,
                          size: 12,
                          color: isDark ? Colors.white : scheme.primary,
                        ),
                      ),
                    ),
                  if (e.isBook && e.progress > 0)
                    ArtworkProgressOverlay(
                      progress: e.progress,
                      minHeight: 3,
                    ),
                ],
              ),
            );
            return Semantics(
              button: true,
              label: e.title,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: e.onTap,
                onLongPress: () {
                  unawaited(showMediaContextMenu(context, ref, e.menuTarget));
                },
                child: Column(
                  crossAxisAlignment: e.isCircle
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: (e.isBook && bookAspect) ? (2 / 3) : 1.0,
                      child: liquidGlass
                          ? LiquidGlassSurface(
                              radius: artRadius,
                              variant: LiquidGlassVariant.clear,
                              enableBlur: false,
                              enableShadow: false,
                              child: artworkStack,
                            )
                          : artworkStack,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      e.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: e.isCircle
                          ? TextAlign.center
                          : TextAlign.start,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: e.isCircle
                          ? MainAxisAlignment.center
                          : MainAxisAlignment.start,
                      children: [
                        if (e.isDownloaded) ...[
                          Icon(
                            Icons.check_circle_rounded,
                            size: 12,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 3),
                        ],
                        Flexible(
                          child: Text(
                            e.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: e.isCircle
                                ? TextAlign.center
                                : TextAlign.start,
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEntryListView(
    List<_LibEntry> entries, {
    required double bottomPadding,
    double topPadding = 0,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = watchLiquidGlassUi(ref);
    return LiquidGlassBlurScope(
      enabled: false,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
        itemCount: entries.length,
        itemBuilder: (context, i) {
          final e = entries[i];
          Widget leading;
          if (e.isCircle) {
            leading = ClipOval(
              child: ArtworkImage(
                url: e.artworkUrl,
                size: 48,
                radius: 24,
                kind: e.kind,
              ),
            );
          } else if (e.isBook) {
            leading = ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                width: 36,
                height: 52,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ArtworkImage(
                      url: e.artworkUrl,
                      size: 52,
                      radius: 5,
                      kind: MediaKind.audiobook,
                    ),
                    if (e.progress > 0)
                      ArtworkProgressOverlay(
                        progress: e.progress,
                        minHeight: 2.5,
                      ),
                  ],
                ),
              ),
            );
          } else {
            leading = ArtworkImage(
              url: e.artworkUrl,
              size: 48,
              radius: 7,
              kind: e.kind,
            );
          }

          final tile = ListTile(
            leading: leading,
            title: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Row(
              children: [
                if (e.isDownloaded) ...[
                  Icon(
                    Icons.check_circle_rounded,
                    size: 13,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Text(
                    e.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            trailing: LiquidGlassIconButton(
              enabled: liquidGlass,
              visualSize: 36,
              tooltip: l10nOf(context).commonMoreOptions,
              icon: Icons.more_vert_rounded,
              onPressed: () {
                unawaited(showMediaContextMenu(context, ref, e.menuTarget));
              },
            ),
            onTap: e.onTap,
            onLongPress: () {
              unawaited(showMediaContextMenu(context, ref, e.menuTarget));
            },
          );

          final canSwipeMusic = e.onPlayNext != null && e.onAddToQueue != null;
          final canSwipeBook = e.isBook && e.onTogglePlayed != null;
          if (!canSwipeMusic && !canSwipeBook) return tile;

          final l10n = l10nOf(context);
          if (canSwipeMusic) {
            return QueueSwipeDismissible(
              key: ValueKey('lib_row_${e.id}'),
              playNextIcon: Icons.playlist_play_rounded,
              addToQueueIcon: Icons.queue_music_rounded,
              onPlayNext: () async {
                final ok = await e.onPlayNext!();
                if (ok && context.mounted) {
                  showAppToast(context, ref, l10n.menuAddedToPlayNext);
                }
              },
              onAddToQueue: () async {
                final ok = await e.onAddToQueue!();
                if (ok && context.mounted) {
                  showAppToast(context, ref, l10n.menuAddedToQueue);
                }
              },
              child: tile,
            );
          }
          return EdgeSafeDismissible(
            key: ValueKey('lib_row_${e.id}'),
            direction: DismissDirection.startToEnd,
            background: SwipeActionBackground(
              icon: Icons.check_circle_outline_rounded,
              label: e.progress >= 0.95 ? l10n.tileUnplayed : l10n.tilePlayed,
              color: AppTheme.statusSuccess,
              alignment: Alignment.centerLeft,
            ),
            secondaryBackground: const SizedBox.shrink(),
            confirmDismiss: (dir) async {
              unawaited(HapticFeedback.lightImpact());
              if (dir == DismissDirection.startToEnd) {
                e.onTogglePlayed!();
              }
              return false;
            },
            child: tile,
          );
        },
      ),
    );
  }
}
