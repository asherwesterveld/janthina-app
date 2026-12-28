part of '../library_screen.dart';

extension _LibraryScopeViewsHelper on _LibraryScreenState {
  Future<void> _promptGoOnline(_LibraryScope targetScope) async {
    final l10n = l10nOf(context);
    final liquidGlass = readLiquidGlassUi(ref);
    final desc = targetScope == _LibraryScope.requests
        ? l10n.libraryOfflineDescRequests
        : l10n.libraryOfflineDescFullLibrary;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) {
        final dL10n = l10nOf(dCtx);
        return LiquidGlassDialog(
          enabled: liquidGlass,
          title: Text(dL10n.libraryOfflineDialogTitle),
          content: Text(dL10n.libraryOfflineDialogBody(desc)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(dL10n.commonCancel),
            ),
            LiquidGlassButton(
              enabled: liquidGlass,
              onPressed: () => Navigator.pop(dCtx, true),
              label: Text(dL10n.libraryGoOnline),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      final settings = ref.read(settingsProvider);
      await ref
          .read(settingsProvider.notifier)
          .update(settings.copyWith(offlineMode: false));
      _applyScopeReset(targetScope);
    }
  }

  void _showSortSheet() {
    final available = _sortsForCurrentView();
    final active = _sort;
    final liquidGlass = readLiquidGlassUi(ref);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        constraints: modalSheetConstraints(context),
        backgroundColor: liquidGlass ? AppTheme.transparent : null,
        elevation: liquidGlass ? 0 : null,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: Text(
                        l10nOf(ctx).librarySortByTitle,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    for (final s in available)
                      ListTile(
                        leading: Icon(
                          active == s ? Icons.check_rounded : Icons.sort_rounded,
                          color: active == s
                              ? Theme.of(ctx).colorScheme.primary
                              : null,
                        ),
                        title: Text(_sortLabel(s)),
                        onTap: () {
                          Navigator.pop(ctx);
                          _setSortForCurrentView(s);
                        },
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

  void _showNewMenu() {
    final visibility = ref.read(effectiveMediaVisibilityProvider);
    final canCreatePlaylist = visibility.isConnected && visibility.showMusic;
    if (!canCreatePlaylist) {
      unawaited(_showAddRssDialog());
      return;
    }
    final liquidGlass = readLiquidGlassUi(ref);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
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
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.playlist_add_rounded),
                      title: Text(l10nOf(ctx).playlistNewTitleCase),
                      subtitle: Text(l10nOf(ctx).libraryNewPlaylistSubtitle),
                      onTap: () {
                        Navigator.pop(ctx);
                        unawaited(_showCreatePlaylistDialog());
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.rss_feed_rounded),
                      title: Text(l10nOf(ctx).libraryAddPodcastRss),
                      subtitle: Text(l10nOf(ctx).libraryAddPodcastRssSubtitle),
                      onTap: () {
                        Navigator.pop(ctx);
                        unawaited(_showAddRssDialog());
                      },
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

  Future<void> _showCreatePlaylistDialog() async {
    final l10n = l10nOf(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => SimpleInputDialog(
        title: l10n.playlistNewTitleCase,
        hintText: l10n.playlistNameHint,
        actionLabel: l10n.commonCreate,
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    try {
      final synced = await ref
          .read(offlineMutationServiceProvider)
          .createPlaylist(name: name, itemIds: const []);
      ref.invalidate(playlistsProvider);
      if (mounted) {
        final cL10n = l10nOf(context);
        showAppToast(
          context,
          ref,
          synced
              ? cL10n.playlistCreatedToast(name)
              : cL10n.queueSavedPlaylistOffline(name),
        );
      }
    } catch (e) {
      AppLogger.instance.log('Create playlist failed: $e', level: 'W');
      if (mounted) {
        showAppToast(
          context,
          ref,
          l10nOf(context).playlistCouldNotCreate('$e'),
        );
      }
    }
  }

  Future<void> _showAddRssDialog() async {
    final l10n = l10nOf(context);
    if (ref.read(settingsProvider).offlineMode) {
      showAppToast(context, ref, l10n.offlineModeActionBlocked);
      return;
    }
    final url = await showDialog<String>(
      context: context,
      builder: (_) => SimpleInputDialog(
        title: l10n.libraryAddRssDialogTitle,
        hintText: l10n.libraryAddRssDialogHint,
        actionLabel: l10n.menuSubscribe,
        isUrl: true,
      ),
    );
    if (url != null && url.isNotEmpty && mounted) {
      try {
        await ref.read(podcastsProvider.notifier).subscribeByUrl(url);
        if (mounted) {
          showAppToast(
            context,
            ref,
            l10nOf(context).librarySubscribedPodcastToast,
          );
        }
      } catch (e) {
        AppLogger.instance.log('Add RSS feed failed: $e', level: 'W');
        if (mounted) {
          showAppToast(
            context,
            ref,
            l10nOf(context).libraryRssParseFailed('$e'),
          );
        }
      }
    }
  }

  Future<void> _showNewRequestDialog() async {
    final result =
        await showDialog<
          ({String title, String artist, String kind, String? notes})
        >(context: context, builder: (_) => const _NewLibraryRequestDialog());
    if (result != null && result.title.isNotEmpty && mounted) {
      await ref
          .read(mediaRequestsProvider.notifier)
          .toggleRequest(
            title: result.title,
            artist: result.artist,
            kind: result.kind,
            notes: result.notes,
          );
      if (mounted) {
        showAppToast(context, ref, l10nOf(context).libraryRequestSubmitted);
      }
    }
  }

  Widget _buildFavoritesScope({
    required bool isGrid,
    required double bottomPadding,
    double topPadding = 0,
  }) {
    final favTracks = ref.watch(favoritesProvider);
    final favIds = favTracks.map((t) => t.id).toSet();
    final favAlbumIds = favTracks
        .map((t) => t.albumId)
        .whereType<String>()
        .toSet();
    final followedNames = ref.watch(followedArtistsProvider);
    final songs = _applySort(favTracks, (s) => s.title);
    final albums = _applySort(
      (ref.watch(albumsProvider).value ?? const <AlbumItem>[])
          .where((a) => favIds.contains(a.id) || favAlbumIds.contains(a.id))
          .toList(),
      (a) => a.title,
    );

    final ownedArtists =
        ref.watch(artistsProvider).value ?? const <ArtistItem>[];
    final ownedByLower = {
      for (final a in ownedArtists) a.name.trim().toLowerCase(): a,
    };
    final artistMap = <String, ArtistItem>{};
    for (final a in ownedArtists) {
      if (favIds.contains(a.id) ||
          followedNames.any(
            (f) => f.trim().toLowerCase() == a.name.trim().toLowerCase(),
          )) {
        artistMap[a.name.trim().toLowerCase()] = a;
      }
    }
    for (final name in followedNames) {
      final lower = name.trim().toLowerCase();
      artistMap.putIfAbsent(
        lower,
        () => ownedByLower[lower] ?? ArtistItem(id: 'ext_$name', name: name),
      );
    }
    final favArtists = _applySort(artistMap.values.toList(), (a) => a.name);

    if (_category == _LibraryCategory.songs) {
      final dlIds = ref.watch(downloadsProvider).items.keys.toSet();
      return _buildSongsListView(
        songs,
        dlIds,
        bottomPadding,
        topPadding: topPadding,
      );
    }

    final entries = <_LibEntry>[];
    if (_category == null) {
      entries.addAll(
        songs.map(
          (s) => _LibEntry(
            id: 'fs_${s.id}',
            title: s.title,
            subtitle: s.artist,
            artworkUrl: s.artworkUrl,
            kind: MediaKind.music,
            menuTarget: MediaMenuTarget.track(s),
            onTap: () {
              unawaited(ref.read(audioHandlerProvider).playSingle(s));
            },
            onPlayNext: () async {
              await ref.read(audioHandlerProvider).enqueueNext(s);
              return true;
            },
            onAddToQueue: () async {
              await ref.read(audioHandlerProvider).enqueueLast(s);
              return true;
            },
          ),
        ),
      );
    }
    if (_category == null || _category == _LibraryCategory.albums) {
      entries.addAll(
        albums.map(
          (a) => _LibEntry(
            id: 'fa_${a.id}',
            title: a.title,
            subtitle: a.artist,
            artworkUrl: a.artworkUrl,
            kind: MediaKind.music,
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
    final l10n = l10nOf(context);
    if (_category == null || _category == _LibraryCategory.artists) {
      entries.addAll(
        favArtists.map((ar) {
          final noLibraryMusic =
              ar.id.startsWith('ext_') || ar.id.startsWith('mb_');
          return _LibEntry(
            id: 'far_${ar.name}',
            title: ar.name,
            subtitle: noLibraryMusic
                ? l10n.libraryArtistNoMusic
                : (ar.albumCount != null
                      ? l10n.libraryCountAlbums(
                          NumberFormat.decimalPattern().format(ar.albumCount!),
                          ar.albumCount!,
                        )
                      : l10n.libraryArtistFallback),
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
          );
        }),
      );
    }

    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.libraryNoFavoritesYet),
        ),
      );
    }

    return isGrid
        ? _buildGrid(
            entries,
            topPadding: topPadding,
            bottomPadding: bottomPadding,
            bookAspect: false,
          )
        : _buildEntryListView(
            entries,
            topPadding: topPadding,
            bottomPadding: bottomPadding,
          );
  }

  Widget _buildBookmarksScope(double bottomPadding, {double topPadding = 0}) {
    final bookmarksAsync = ref.watch(allBookmarksProvider);
    final books = ref.watch(audiobooksProvider).value ?? const <AlbumItem>[];
    final podcastEps =
        ref.watch(allPodcastEpisodesProvider).value ?? const <AudioTrack>[];
    final downloads = ref.watch(downloadsProvider).items.values;

    final trackById = <String, AudioTrack>{};
    for (final d in downloads) {
      trackById[d.trackId] = d.toAudioTrack();
    }
    for (final ep in podcastEps) {
      trackById.putIfAbsent(ep.id, () => ep);
    }
    for (final b in books) {
      trackById.putIfAbsent(
        b.id,
        () => AudioTrack(
          id: b.id,
          title: b.title,
          artist: b.artist,
          album: b.title,
          albumId: b.id,
          artistId: b.artistId,
          artworkUrl: b.artworkUrl,
          duration: b.duration,
          kind: MediaKind.audiobook,
          resumePosition: b.resumePosition,
        ),
      );
    }

    final l10n = l10nOf(context);
    return bookmarksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) =>
          Center(child: Text(l10n.libraryBookmarksLoadError('$e'))),
      data: (marks) {
        final filtered = <({Bookmark mark, AudioTrack? track})>[];
        for (final m in marks) {
          final tr = trackById[m.trackId];
          if (_category == _LibraryCategory.books &&
              tr?.kind != MediaKind.audiobook) {
            continue;
          }
          if (_category == _LibraryCategory.podcasts &&
              tr?.kind != MediaKind.podcast) {
            continue;
          }
          filtered.add((mark: m, track: tr));
        }

        if (filtered.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l10n.libraryNoBookmarksYet,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final scheme = Theme.of(context).colorScheme;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final liquidGlass = watchLiquidGlassUi(ref);
        return ListView.builder(
          controller: _scrollController,
          padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final item = filtered[i];
            final m = item.mark;
            final tr = item.track;
            final isWhole = m.positionMs == LibraryDb.wholeItemPositionMs;
            final pos = Duration(milliseconds: m.positionMs.clamp(0, 1 << 30));
            final badgeText = isWhole
                ? l10n.libraryBookmarkSavedBadge
                : formatDuration(pos);

            return SwipeWithInlineUndo(
              key: ValueKey('bm_${m.id}'),
              undoLabel: l10n.libraryBookmarkRemovedUndo,
              onCommit: () async {
                await ref.read(libraryDbProvider).deleteBookmark(m.id);
                ref.invalidate(allBookmarksProvider);
              },
              child: ListTile(
                leading: tr != null
                    ? ArtworkImage(url: tr.artworkUrl, size: 48, kind: tr.kind)
                    : const CircleAvatar(child: Icon(Icons.bookmark_rounded)),
                title: Text(
                  tr?.title ?? m.trackId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  m.note.isNotEmpty
                      ? m.note
                      : (tr?.artist ?? l10n.bookmarkDefaultNote),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: liquidGlass
                    ? LiquidGlassSurface(
                        radius: 999,
                        variant: LiquidGlassVariant.clear,
                        enableBlur: false,
                        enableShadow: false,
                        tintColor: scheme.primary,
                        tintOpacity: 0.22,
                        borderColor: scheme.primary.withValues(alpha: 0.45),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : scheme.primary,
                            fontFeatures: isWhole
                                ? null
                                : const [FontFeature.tabularFigures()],
                          ),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: scheme.onPrimaryContainer,
                            fontFeatures: isWhole
                                ? null
                                : const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                onTap: tr == null
                    ? null
                    : () async {
                        final handler = ref.read(audioHandlerProvider);
                        await handler.playSingle(tr);
                        if (!isWhole) {
                          await handler.seek(pos);
                        }
                      },
                onLongPress: tr == null
                    ? null
                    : () {
                        unawaited(
                          showMediaContextMenu(
                            context,
                            ref,
                            MediaMenuTarget.track(tr),
                          ),
                        );
                      },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRequestsScope({
    required bool isGrid,
    required double bottomPadding,
    double topPadding = 0,
  }) {
    final liquidGlass = watchLiquidGlassUi(ref);
    final allRequests = ref.watch(mediaRequestsProvider);
    final filtered = _applySort(
      allRequests.where((r) {
        final k = r.kind.toLowerCase();
        return switch (_category) {
          _LibraryCategory.songs => k == 'music' || k == 'song',
          _LibraryCategory.albums => k == 'album',
          _LibraryCategory.books => k == 'audiobook' || k == 'book',
          _ => true,
        };
      }).toList(),
      (r) => r.title,
    );

    final l10n = l10nOf(context);
    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.libraryNoRequestsYet,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    if (isGrid) {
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
            textAllowance: 68.0 * textScale,
          );
          return LiquidGlassBlurScope(
            enabled: false,
            child: GridView.builder(
            controller: _scrollController,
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
            itemCount: filtered.length,
            itemBuilder: (context, i) {
              final r = filtered[i];
              return Semantics(
                button: true,
                label: l10n.libraryCancelRequestPrompt(r.title),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  onLongPress: () => unawaited(_confirmCancelRequest(r)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            LiquidGlassCard(
                              enabled: liquidGlass,
                              enableBlur: false,
                              radius: AppSpacing.radiusSm,
                              fallbackColor: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHigh,
                              child: Center(
                                child: Icon(
                                  r.kind == 'audiobook'
                                      ? Icons.menu_book_rounded
                                      : Icons.album_rounded,
                                  size: 32,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: LiquidGlassIconButton(
                                enabled: liquidGlass,
                                visualSize: 32,
                                iconSize: 18,
                                tooltip: l10n.commonDelete,
                                icon: Icons.close_rounded,
                                iconColor: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                onPressed: () =>
                                    unawaited(_confirmCancelRequest(r)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        r.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      _buildStatusPill(r.status),
                    ],
                  ),
                ),
              );
            },
          ),
          );
        },
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      itemCount: filtered.length,
      itemBuilder: (context, i) {
        final r = filtered[i];
        return SwipeWithInlineUndo(
          key: ValueKey('req_${r.id}'),
          undoLabel: l10n.libraryRequestCancelledUndo,
          swipeLeftLabel: l10n.commonCancel,
          onCommit: () =>
              ref.read(mediaRequestsProvider.notifier).deleteRequest(r.id),
          child: ListTile(
            leading: CircleAvatar(
              child: Icon(
                r.kind == 'audiobook'
                    ? Icons.menu_book_rounded
                    : Icons.music_note_rounded,
              ),
            ),
            title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              r.artist.isNotEmpty ? r.artist : r.kind,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _buildStatusPill(r.status),
          ),
        );
      },
    );
  }

  Future<void> _confirmCancelRequest(MediaRequestItem request) async {
    final liquidGlass = readLiquidGlassUi(ref);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) {
        final dL10n = l10nOf(dCtx);
        return LiquidGlassDialog(
          enabled: liquidGlass,
          content: Text(dL10n.libraryCancelRequestPrompt(request.title)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(dL10n.commonCancel),
            ),
            LiquidGlassButton(
              enabled: liquidGlass,
              onPressed: () => Navigator.pop(dCtx, true),
              label: Text(dL10n.commonDelete),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await ref.read(mediaRequestsProvider.notifier).deleteRequest(request.id);
    if (mounted) {
      showAppToast(context, ref, l10nOf(context).libraryRequestCancelledUndo);
    }
  }

  Widget _buildStatusPill(String status) {
    final l10n = l10nOf(context);
    final liquidGlass = readLiquidGlassUi(ref);
    final lower = status.toLowerCase();
    final (Color bg, Color fg, String label) = switch (lower) {
      'fulfilled' || 'available' => (
        AppTheme.statusSuccess.withValues(alpha: 0.18),
        AppTheme.statusSuccess,
        l10n.requestsAvailable,
      ),
      'approved' => (
        AppTheme.statusInfo.withValues(alpha: 0.18),
        AppTheme.statusInfo,
        l10n.requestsApproved,
      ),
      _ => (
        AppTheme.statusWarning.withValues(alpha: 0.18),
        AppTheme.statusWarning,
        l10n.requestsPending,
      ),
    };
    if (liquidGlass) {
      return LiquidGlassSurface(
        radius: 999,
        variant: LiquidGlassVariant.clear,
        enableBlur: false,
        enableShadow: false,
        tintColor: fg,
        tintOpacity: 0.22,
        borderColor: fg.withValues(alpha: 0.45),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _buildDislikesScope(double bottomPadding, {double topPadding = 0}) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final dislikedIds = ref.watch(dislikedTracksProvider).toList();
    if (dislikedIds.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.libraryNoDislikesYet, textAlign: TextAlign.center),
        ),
      );
    }

    final songs = ref.watch(songsProvider).value ?? const <AudioTrack>[];
    final byId = {for (final s in songs) s.id: s};
    final downloads = ref.watch(downloadsProvider).items.values;
    for (final d in downloads) {
      byId.putIfAbsent(d.trackId, () => d.toAudioTrack());
    }

    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      itemCount: dislikedIds.length,
      itemBuilder: (context, i) {
        final id = dislikedIds[i];
        final track = byId[id];
        return SwipeWithInlineUndo(
          key: ValueKey('dis_$id'),
          undoLabel: l10n.libraryDislikeRemovedUndo,
          onCommit: () => ref.read(dislikedTracksProvider.notifier).toggle(id),
          child: ListTile(
            leading: ArtworkImage(url: track?.artworkUrl, size: 48),
            title: Text(
              track?.title ?? l10n.trackFallbackTitle(id),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              track?.artist ?? l10n.libraryDislikedSongFallback,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: LiquidGlassButton(
              enabled: liquidGlass,
              style: LiquidGlassButtonStyle.tonal,
              enableBlur: false,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              onPressed: () {
                unawaited(ref.read(dislikedTracksProvider.notifier).toggle(id));
              },
              icon: const Icon(Icons.thumb_down_rounded, size: 15),
              label: Text(
                l10n.commonUndo,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NewLibraryRequestDialog extends ConsumerStatefulWidget {
  const _NewLibraryRequestDialog();

  @override
  ConsumerState<_NewLibraryRequestDialog> createState() =>
      _NewLibraryRequestDialogState();
}

class _NewLibraryRequestDialogState
    extends ConsumerState<_NewLibraryRequestDialog> {
  final _titleCtrl = TextEditingController();
  final _artistCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _kind = 'album';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dL10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    return LiquidGlassDialog(
      enabled: liquidGlass,
      title: Text(dL10n.requestsNew),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LiquidGlassSegmentedControl<String>(
              enabled: liquidGlass,
              enableBlur: false,
              segments: [
                LiquidGlassSegment(
                  value: 'music',
                  label: dL10n.libraryRequestSong,
                ),
                LiquidGlassSegment(
                  value: 'album',
                  label: dL10n.libraryRequestAlbum,
                ),
                LiquidGlassSegment(
                  value: 'audiobook',
                  label: dL10n.libraryRequestBook,
                ),
              ],
              selected: _kind,
              onChanged: (next) => setState(() => _kind = next),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: InputDecoration(labelText: dL10n.detailsTitleLabel),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _artistCtrl,
              decoration: InputDecoration(
                labelText: _kind == 'audiobook'
                    ? dL10n.infoAuthorLabel
                    : dL10n.detailsArtistLabel,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: dL10n.libraryNotesOptional,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(dL10n.commonCancel),
        ),
        LiquidGlassButton(
          enabled: liquidGlass,
          onPressed: () {
            final notes = _notesCtrl.text.trim();
            Navigator.pop(context, (
              title: _titleCtrl.text.trim(),
              artist: _artistCtrl.text.trim(),
              kind: _kind,
              notes: notes.isEmpty ? null : notes,
            ));
          },
          label: Text(dL10n.commonSubmit),
        ),
      ],
    );
  }
}
