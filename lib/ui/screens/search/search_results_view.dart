part of '../search_screen.dart';

extension _SearchResultsView on _SearchScreenState {
  Widget _buildRecentSearchesBody(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = watchLiquidGlassUi(ref);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    if (_recentSelections.isEmpty && _recentQueries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.searchEmptyPrompt,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        bottom:
            160 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.searchRecentSearches,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (liquidGlass)
                LiquidGlassButton(
                  enabled: true,
                  style: LiquidGlassButtonStyle.tonal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  onPressed: () async {
                    final storage = ref.read(appStorageProvider);
                    await storage.clearRecentSearchQueries();
                    await storage.clearRecentSearchSelections();
                    _refreshRecents();
                  },
                  label: Text(
                    l10n.commonClear,
                    style: const TextStyle(fontSize: 13),
                  ),
                )
              else
                TextButton(
                  onPressed: () async {
                    final storage = ref.read(appStorageProvider);
                    await storage.clearRecentSearchQueries();
                    await storage.clearRecentSearchSelections();
                    _refreshRecents();
                  },
                  child: Text(l10n.commonClear),
                ),
            ],
          ),
        ),
        if (_recentSelections.isNotEmpty) ...[
          SizedBox(
            height: 118 + 26 * textScale.clamp(1.0, 2.5),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _recentSelections.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final item = _recentSelections[i];
                final isArtist = item.kind == RecentSelectionKind.artist;
                final mediaKind = switch (item.kind) {
                  RecentSelectionKind.book => MediaKind.audiobook,
                  RecentSelectionKind.podcast => MediaKind.podcast,
                  _ => MediaKind.music,
                };
                return Semantics(
                  button: true,
                  label: item.title,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _openRecentSelection(item),
                    onLongPress: () async {
                      await ref
                          .read(appStorageProvider)
                          .removeRecentSearchSelection(item.kind, item.id);
                      _refreshRecents();
                    },
                    child: SizedBox(
                      width: 104,
                      child: Column(
                        crossAxisAlignment: isArtist
                            ? CrossAxisAlignment.center
                            : CrossAxisAlignment.start,
                        children: [
                          GrayscaleIf(
                            enabled: item.isUnowned,
                            child: ArtworkImage(
                              url: item.artworkUrl,
                              size: 104,
                              circular: isArtist,
                              kind: mediaKind,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: isArtist
                                ? TextAlign.center
                                : TextAlign.start,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (final q in _recentQueries)
          ListTile(
            leading: Icon(
              Icons.history_rounded,
              color: scheme.onSurfaceVariant,
            ),
            title: Text(q, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: l10n.searchFillTooltip,
              icon: Icon(
                Icons.north_west_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              onPressed: () {
                _ctrl.value = TextEditingValue(
                  text: q,
                  selection: TextSelection.collapsed(offset: q.length),
                );
                _onQueryChanged(q);
                _focusNode.requestFocus();
              },
            ),
            onTap: () {
              _focusNode.unfocus();
              _ctrl.value = TextEditingValue(
                text: q,
                selection: TextSelection.collapsed(offset: q.length),
              );
              unawaited(_recordQuery(q));
              unawaited(_runSearch(q));
            },
            onLongPress: () async {
              await ref.read(appStorageProvider).removeRecentSearchQuery(q);
              _refreshRecents();
            },
          ),
      ],
    );
  }

  Widget _wrapFilteredQueueSwipe({
    required Key key,
    required Widget child,
    required Future<void> Function() onPlayNext,
    required Future<void> Function() onAddToQueue,
  }) {
    if (_effectiveFilter == null) return child;
    return QueueSwipeDismissible(
      key: key,
      playNextIcon: Icons.playlist_play_rounded,
      addToQueueIcon: Icons.queue_music_rounded,
      onPlayNext: onPlayNext,
      onAddToQueue: onAddToQueue,
      child: child,
    );
  }

  Widget _buildResultsList({
    required BuildContext context,
    required String query,
    required SearchResults displayedResults,
    required List<DiscoveryTrack> unownedTracks,
    required List<AudioTrack> unownedAudioTracks,
    required List<AlbumItem> unownedAlbums,
    required List<ArtistItem> unownedArtists,
    required List<AlbumItem> unownedBooks,
    required List<PodcastShow> subs,
  }) {
    final l10n = l10nOf(context);
    final activeFilter = _effectiveFilter;
    final tilePadding = activeFilter == null
        ? EdgeInsets.zero
        : const EdgeInsets.symmetric(horizontal: 16);

    final songTiles = <Widget>[
      if (activeFilter == null || activeFilter == SearchCategory.songs) ...[
        for (final song in displayedResults.songs)
          _wrapFilteredQueueSwipe(
            key: ValueKey('search_swipe_song_${song.id}'),
            onPlayNext: () async {
              await ref.read(audioHandlerProvider).enqueueNext(song);
              if (context.mounted) {
                showAppToast(context, ref, l10n.playingTrackNext(song.title));
              }
            },
            onAddToQueue: () async {
              await ref.read(audioHandlerProvider).enqueueLast(song);
              if (context.mounted) {
                showAppToast(context, ref, l10n.addedTrackToQueue(song.title));
              }
            },
            child: ListTile(
              contentPadding: tilePadding,
              leading: ArtworkImage(url: song.artworkUrl, size: 48),
              title: Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                tooltip: l10n.commonMoreOptions,
                icon: const Icon(Icons.more_vert_rounded, size: 20),
                onPressed: () {
                  unawaited(
                    showMediaContextMenu(
                      context,
                      ref,
                      MediaMenuTarget.track(song),
                    ),
                  );
                },
              ),
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.track(song),
                  ),
                );
              },
              onTap: () {
                _focusNode.unfocus();
                unawaited(
                  _recordSelection(
                    RecentSearchSelection(
                      id: song.id,
                      kind: RecentSelectionKind.song,
                      title: song.title,
                      subtitle: song.artist,
                      artworkUrl: song.artworkUrl,
                      payload: _trackToPayload(song),
                    ),
                  ),
                );
                unawaited(playTrackWithRadio(ref, song));
              },
            ),
          ),
        for (var i = 0; i < unownedTracks.length; i++)
          GrayscaleIf(
            enabled: true,
            child: ListTile(
              contentPadding: tilePadding,
              leading: ArtworkImage(url: unownedTracks[i].artworkUrl, size: 48),
              title: Text(
                unownedTracks[i].title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                unownedTracks[i].artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildRequestIconButton(
                    itemKey: unownedAudioTracks[i].id,
                    title: unownedTracks[i].title,
                    artist: unownedTracks[i].artist,
                    album: unownedAudioTracks[i].album,
                    externalId: unownedAudioTracks[i].id,
                    sourceUrl: unownedAudioTracks[i].externalUrl,
                  ),
                  IconButton(
                    tooltip: l10n.commonMoreOptions,
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onPressed: () {
                      unawaited(
                        showMediaContextMenu(
                          context,
                          ref,
                          MediaMenuTarget.track(unownedAudioTracks[i]),
                        ),
                      );
                    },
                  ),
                ],
              ),
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.track(unownedAudioTracks[i]),
                  ),
                );
              },
              onTap: () {
                _focusNode.unfocus();
                final t = unownedAudioTracks[i];
                unawaited(
                  _recordSelection(
                    RecentSearchSelection(
                      id: t.id,
                      kind: RecentSelectionKind.song,
                      title: t.title,
                      subtitle: t.artist,
                      artworkUrl: t.artworkUrl,
                      isUnowned: true,
                      payload: _trackToPayload(t),
                    ),
                  ),
                );
                unawaited(
                  ref
                      .read(audioHandlerProvider)
                      .playQueue(unownedAudioTracks, initialIndex: i),
                );
              },
            ),
          ),
      ],
    ];

    final albumTiles = <Widget>[
      if (activeFilter == null || activeFilter == SearchCategory.albums) ...[
        for (final album in displayedResults.albums)
          _wrapFilteredQueueSwipe(
            key: ValueKey('search_swipe_album_${album.id}'),
            onPlayNext: () async {
              final tracks = await ref
                  .read(libraryRepositoryProvider)
                  .getAlbumTracks(album.id);
              for (final t in tracks.reversed) {
                await ref.read(audioHandlerProvider).enqueueNext(t);
              }
              if (context.mounted) {
                showAppToast(context, ref, l10n.playingTrackNext(album.title));
              }
            },
            onAddToQueue: () async {
              final tracks = await ref
                  .read(libraryRepositoryProvider)
                  .getAlbumTracks(album.id);
              await ref.read(audioHandlerProvider).enqueueAllLast(tracks);
              if (context.mounted) {
                showAppToast(context, ref, l10n.addedTrackToQueue(album.title));
              }
            },
            child: ListTile(
              contentPadding: tilePadding,
              leading: Hero(
                tag: 'search_album_${album.id}',
                child: ArtworkImage(url: album.artworkUrl, size: 48),
              ),
              title: Text(
                album.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                album.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.album(album),
                  ),
                );
              },
              onTap: () {
                _focusNode.unfocus();
                unawaited(
                  _recordSelection(
                    RecentSearchSelection(
                      id: album.id,
                      kind: RecentSelectionKind.album,
                      title: album.title,
                      subtitle: album.artist,
                      artworkUrl: album.artworkUrl,
                      payload: _albumToPayload(album),
                    ),
                  ),
                );
                unawaited(
                  Navigator.push(
                    context,
                    buildZoomFadeRoute(
                      AlbumDetailScreen(
                        album: album,
                        heroTag: 'search_album_${album.id}',
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        for (final album in unownedAlbums)
          GrayscaleIf(
            enabled: true,
            child: ListTile(
              contentPadding: tilePadding,
              leading: Hero(
                tag: 'search_album_${album.id}',
                child: ArtworkImage(url: album.artworkUrl, size: 48),
              ),
              title: Text(
                album.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                album.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: _buildRequestIconButton(
                itemKey: album.id,
                title: album.title,
                artist: album.artist,
                album: album.title,
                kind: 'album',
                externalId: album.id,
              ),
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.album(album),
                  ),
                );
              },
              onTap: () {
                _focusNode.unfocus();
                unawaited(
                  _recordSelection(
                    RecentSearchSelection(
                      id: album.id,
                      kind: RecentSelectionKind.album,
                      title: album.title,
                      subtitle: album.artist,
                      artworkUrl: album.artworkUrl,
                      isUnowned: true,
                      payload: _albumToPayload(album),
                    ),
                  ),
                );
                unawaited(
                  Navigator.push(
                    context,
                    buildZoomFadeRoute(
                      AlbumDetailScreen(
                        album: album,
                        heroTag: 'search_album_${album.id}',
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ];

    final artistTiles = <Widget>[
      if (activeFilter == null || activeFilter == SearchCategory.artists) ...[
        for (final artist in displayedResults.artists)
          ListTile(
            contentPadding: tilePadding,
            leading: ArtworkImage(
              url: artist.artworkUrl,
              size: 48,
              circular: true,
            ),
            title: Text(
              artist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onLongPress: () {
              unawaited(
                showMediaContextMenu(
                  context,
                  ref,
                  MediaMenuTarget.artist(artist),
                ),
              );
            },
            onTap: () {
              _focusNode.unfocus();
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: artist.id,
                    kind: RecentSelectionKind.artist,
                    title: artist.name,
                    artworkUrl: artist.artworkUrl,
                    payload: _artistToPayload(artist),
                  ),
                ),
              );
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ArtistDetailScreen(artist: artist),
                  ),
                ),
              );
            },
          ),
        for (final artist in unownedArtists)
          GrayscaleIf(
            enabled: true,
            child: ListTile(
              contentPadding: tilePadding,
              leading: ArtworkImage(
                url: artist.artworkUrl,
                size: 48,
                circular: true,
              ),
              title: Text(
                artist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: _buildRequestIconButton(
                itemKey: artist.id,
                title: artist.name,
                artist: artist.name,
                kind: 'artist',
                externalId: artist.id,
              ),
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.artist(artist),
                  ),
                );
              },
              onTap: () {
                _focusNode.unfocus();
                unawaited(
                  _recordSelection(
                    RecentSearchSelection(
                      id: artist.id,
                      kind: RecentSelectionKind.artist,
                      title: artist.name,
                      artworkUrl: artist.artworkUrl,
                      isUnowned: true,
                      payload: _artistToPayload(artist),
                    ),
                  ),
                );
                unawaited(
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ArtistDetailScreen(artist: artist),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ];

    final bookTiles = <Widget>[
      if (activeFilter == null || activeFilter == SearchCategory.books) ...[
        for (final book in displayedResults.audiobooks)
          ListTile(
            contentPadding: tilePadding,
            leading: ArtworkImage(
              url: book.artworkUrl,
              size: 48,
              kind: MediaKind.audiobook,
            ),
            title: Text(
              book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              book.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onLongPress: () {
              unawaited(
                showMediaContextMenu(context, ref, MediaMenuTarget.album(book)),
              );
            },
            onTap: () {
              _focusNode.unfocus();
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: book.id,
                    kind: RecentSelectionKind.book,
                    title: book.title,
                    subtitle: book.artist,
                    artworkUrl: book.artworkUrl,
                    payload: _albumToPayload(book),
                  ),
                ),
              );
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AlbumDetailScreen(album: book),
                  ),
                ),
              );
            },
          ),
        for (final book in unownedBooks)
          GrayscaleIf(
            enabled: true,
            child: ListTile(
              contentPadding: tilePadding,
              leading: ArtworkImage(
                url: book.artworkUrl,
                size: 48,
                kind: MediaKind.audiobook,
              ),
              title: Text(
                book.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                book.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onLongPress: () {
                unawaited(
                  showMediaContextMenu(
                    context,
                    ref,
                    MediaMenuTarget.album(book),
                  ),
                );
              },
              onTap: () {
                _focusNode.unfocus();
                unawaited(
                  _recordSelection(
                    RecentSearchSelection(
                      id: book.id,
                      kind: RecentSelectionKind.book,
                      title: book.title,
                      subtitle: book.artist,
                      artworkUrl: book.artworkUrl,
                      isUnowned: true,
                      payload: _albumToPayload(book),
                    ),
                  ),
                );
                unawaited(
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => AlbumDetailScreen(album: book),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ];

    final podcastTiles = <Widget>[
      if (activeFilter == null || activeFilter == SearchCategory.podcasts) ...[
        for (final show in displayedResults.podcasts)
          ListTile(
            contentPadding: tilePadding,
            leading: ArtworkImage(
              url: show.artworkUrl,
              size: 48,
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
            trailing: IconButton(
              tooltip: subs.any((s) => s.feedUrl == show.feedUrl)
                  ? l10n.menuUnsubscribe
                  : l10n.menuSubscribe,
              icon: Icon(
                subs.any((s) => s.feedUrl == show.feedUrl)
                    ? Icons.check_circle_rounded
                    : Icons.add_circle_outline_rounded,
              ),
              onPressed: () {
                final notifier = ref.read(podcastsProvider.notifier);
                if (subs.any((s) => s.feedUrl == show.feedUrl)) {
                  unawaited(notifier.unsubscribe(show.feedUrl));
                } else {
                  unawaited(notifier.subscribe(show));
                }
              },
            ),
            onLongPress: () {
              unawaited(
                showMediaContextMenu(
                  context,
                  ref,
                  MediaMenuTarget.podcastShow(show),
                ),
              );
            },
            onTap: () {
              _focusNode.unfocus();
              unawaited(
                _recordSelection(
                  RecentSearchSelection(
                    id: show.feedUrl,
                    kind: RecentSelectionKind.podcast,
                    title: show.title,
                    subtitle: show.author,
                    artworkUrl: show.artworkUrl,
                    payload: show.toJson(),
                  ),
                ),
              );
              unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PodcastDetailScreen(show: show),
                  ),
                ),
              );
            },
          ),
      ],
    ];

    final tilesByCategory = <SearchCategory, List<Widget>>{
      SearchCategory.songs: songTiles,
      SearchCategory.albums: albumTiles,
      SearchCategory.artists: artistTiles,
      SearchCategory.books: bookTiles,
      SearchCategory.podcasts: podcastTiles,
    };

    final titleByCategory = <SearchCategory, String>{
      SearchCategory.songs: l10n.commonSongs,
      SearchCategory.albums: l10n.commonAlbums,
      SearchCategory.artists: l10n.commonArtists,
      SearchCategory.books: l10n.commonBooks,
      SearchCategory.podcasts: l10n.commonPodcasts,
    };

    if (activeFilter != null) {
      final selected = activeFilter;
      final tiles = tilesByCategory[selected] ?? const <Widget>[];
      if (tiles.isEmpty) {
        return Center(
          child: Text(
            l10n.searchNoCategoryMatches(
              titleByCategory[selected]!.toLowerCase(),
              query,
            ),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        );
      }
      return CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(child: _Header(titleByCategory[selected]!)),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom:
                  160 +
                  MediaQuery.viewInsetsOf(context).bottom +
                  MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList.builder(
              itemCount: tiles.length,
              itemBuilder: (context, i) => ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _kSearchRowHeight),
                child: Center(child: tiles[i]),
              ),
            ),
          ),
        ],
      );
    }

    final candidatesByCategory = <SearchCategory, List<SearchMatchCandidate>>{
      SearchCategory.songs: [
        for (final s in displayedResults.songs)
          SearchMatchCandidate(
            primary: s.title,
            secondary: s.artist,
            owned: true,
          ),
        for (final d in unownedTracks)
          SearchMatchCandidate(
            primary: d.title,
            secondary: d.artist,
            owned: false,
          ),
      ],
      SearchCategory.albums: [
        for (final a in displayedResults.albums)
          SearchMatchCandidate(
            primary: a.title,
            secondary: a.artist,
            owned: true,
          ),
        for (final a in unownedAlbums)
          SearchMatchCandidate(
            primary: a.title,
            secondary: a.artist,
            owned: false,
          ),
      ],
      SearchCategory.artists: [
        for (final a in displayedResults.artists)
          SearchMatchCandidate(primary: a.name, owned: true),
        for (final a in unownedArtists)
          SearchMatchCandidate(primary: a.name, owned: false),
      ],
      SearchCategory.books: [
        for (final b in displayedResults.audiobooks)
          SearchMatchCandidate(
            primary: b.title,
            secondary: b.artist,
            owned: true,
          ),
        for (final b in unownedBooks)
          SearchMatchCandidate(
            primary: b.title,
            secondary: b.artist,
            owned: false,
          ),
      ],
      SearchCategory.podcasts: [
        for (final p in displayedResults.podcasts)
          SearchMatchCandidate(
            primary: p.title,
            secondary: p.author,
            owned: subs.any((s) => s.feedUrl == p.feedUrl),
          ),
      ],
    };

    final orderedCategories = rankSearchCategories(query, candidatesByCategory);

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        bottom:
            160 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        for (final cat in orderedCategories) ...[
          _Header(titleByCategory[cat]!, onTap: () => _setFilter(cat)),
          _SearchCategoryPager(
            key: ValueKey('pager_${cat.name}_${tilesByCategory[cat]!.length}'),
            items: tilesByCategory[cat]!,
          ),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title, {this.onTap});
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: l10nOf(context).searchSeeAllSemantics(title),
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

class _SearchCategoryPager extends StatefulWidget {
  const _SearchCategoryPager({super.key, required this.items});
  final List<Widget> items;

  @override
  State<_SearchCategoryPager> createState() => _SearchCategoryPagerState();
}

class _SearchCategoryPagerState extends State<_SearchCategoryPager> {
  static const int _rowsPerPage = 3;
  PageController? _controller;
  double _lastFraction = 1.0;

  int get _pageCount => (widget.items.length / _rowsPerPage).ceil();

  double _targetFraction(AdaptiveLayout layout) {
    if (_pageCount <= 1) return 1.0;
    return (layout.isLandscape || layout.isWidePortrait) ? 0.48 : 0.88;
  }

  PageController _ensureController(double fraction) {
    if (_controller == null || (_lastFraction - fraction).abs() > 0.01) {
      final oldPage = _controller?.hasClients == true
          ? (_controller!.page?.round() ?? 0)
          : 0;
      _controller?.dispose();
      _lastFraction = fraction;
      _controller = PageController(
        initialPage: oldPage,
        viewportFraction: fraction,
      );
    }
    return _controller!;
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibleRows = widget.items.length < _rowsPerPage
        ? widget.items.length
        : _rowsPerPage;
    if (visibleRows == 0) return const SizedBox.shrink();
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    final rowHeight = _kSearchRowHeight + 28.0 * (textScale - 1.0);
    final controller = _ensureController(
      _targetFraction(AdaptiveLayout.of(context)),
    );
    return SizedBox(
      height: visibleRows * rowHeight,
      child: PageView.builder(
        controller: controller,
        padEnds: false,
        itemCount: _pageCount,
        itemBuilder: (context, pageIndex) {
          final start = pageIndex * _rowsPerPage;
          final end = (start + _rowsPerPage).clamp(0, widget.items.length);
          final slice = widget.items.sublist(start, end);
          return Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Column(
              children: [
                for (final tile in slice)
                  SizedBox(
                    height: rowHeight,
                    child: Center(child: tile),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
