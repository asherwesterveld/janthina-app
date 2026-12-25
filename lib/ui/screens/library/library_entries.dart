part of '../library_screen.dart';

class _LibEntry {
  const _LibEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.artworkUrl,
    required this.kind,
    required this.menuTarget,
    required this.onTap,
    this.isCircle = false,
    this.isBook = false,
    this.progress = 0.0,
    this.isDownloaded = false,
    this.onPlayNext,
    this.onAddToQueue,
    this.onTogglePlayed,
  });

  final String id;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final MediaKind kind;
  final MediaMenuTarget menuTarget;
  final VoidCallback onTap;
  final bool isCircle;
  final bool isBook;
  final double progress;
  final bool isDownloaded;
  final VoidCallback? onPlayNext;
  final VoidCallback? onAddToQueue;
  final VoidCallback? onTogglePlayed;
}

class _AuthorGroup {
  const _AuthorGroup({
    required this.name,
    this.id,
    this.artworkUrl,
    required this.bookCount,
  });

  final String name;
  final String? id;
  final String? artworkUrl;
  final int bookCount;
}

extension _LibraryEntriesHelper on _LibraryScreenState {
  String? _currentItemCountLabel() {
    final l10n = l10nOf(context);
    String fmtNum(int n) => NumberFormat.decimalPattern().format(n);

    final dlItems = ref.watch(downloadsProvider).items.values.toList();
    final dlIds = dlItems.map((d) => d.trackId).toSet();
    final downloadsOnly = _scope == _LibraryScope.downloads;

    if (_scope == _LibraryScope.favorites) {
      final favs = ref.watch(favoritesProvider);
      return l10n.libraryCountFavorites(fmtNum(favs.length), favs.length);
    }
    if (_scope == _LibraryScope.bookmarks) {
      final marks = ref.watch(allBookmarksProvider).value;
      return marks == null
          ? null
          : l10n.libraryCountBookmarks(fmtNum(marks.length), marks.length);
    }
    if (_scope == _LibraryScope.requests) {
      final reqs = ref.watch(mediaRequestsProvider);
      return l10n.libraryCountRequests(fmtNum(reqs.length), reqs.length);
    }
    if (_scope == _LibraryScope.dislikes) {
      final ex = ref.watch(excludedRecommendationsProvider);
      return l10n.libraryCountDislikes(fmtNum(ex.length), ex.length);
    }

    switch (_category) {
      case _LibraryCategory.songs:
        final count = downloadsOnly
            ? dlItems.where((d) => d.kind == MediaKind.music).length
            : (ref.watch(songsProvider).value ?? const <AudioTrack>[]).length;
        return l10n.libraryCountSongs(fmtNum(count), count);
      case _LibraryCategory.albums:
        final rawAlbums =
            ref.watch(albumsProvider).value ?? const <AlbumItem>[];
        final count = downloadsOnly
            ? rawAlbums
                  .where(
                    (a) => dlItems.any(
                      (d) => d.albumId == a.id || d.trackId == a.id,
                    ),
                  )
                  .length
            : rawAlbums.length;
        return l10n.libraryCountAlbums(fmtNum(count), count);
      case _LibraryCategory.artists:
        final rawArtists =
            ref.watch(artistsProvider).value ?? const <ArtistItem>[];
        final count = downloadsOnly
            ? rawArtists
                  .where(
                    (a) => dlItems.any(
                      (d) =>
                          d.artistId == a.id ||
                          d.artist.toLowerCase() == a.name.toLowerCase(),
                    ),
                  )
                  .length
            : rawArtists.length;
        return l10n.libraryCountArtists(fmtNum(count), count);
      case _LibraryCategory.playlists:
        final items =
            ref.watch(playlistsProvider).value ?? const <PlaylistItem>[];
        final filteredCount = downloadsOnly
            ? items.where((p) => dlIds.contains(p.id)).length
            : items.length;
        final favTracks = ref.watch(favoritesProvider);
        final includeFavs =
            !downloadsOnly || favTracks.any((t) => dlIds.contains(t.id));
        final total = filteredCount + (includeFavs ? 1 : 0);
        return l10n.libraryCountPlaylists(fmtNum(total), total);
      case _LibraryCategory.books:
        final items =
            (ref.watch(audiobooksProvider).value ?? const <AlbumItem>[]).where(
              (b) => !downloadsOnly || dlIds.contains(b.id),
            );
        final count = items.length;
        return l10n.libraryCountBooks(fmtNum(count), count);
      case _LibraryCategory.authors:
        final books =
            (ref.watch(audiobooksProvider).value ?? const <AlbumItem>[])
                .where((b) => !downloadsOnly || dlIds.contains(b.id))
                .toList();
        final count = _buildAuthorList(books).length;
        return l10n.libraryCountAuthors(fmtNum(count), count);
      case _LibraryCategory.podcasts:
        final shows = ref.watch(podcastsProvider);
        if (!downloadsOnly) {
          return l10n.libraryCountShows(fmtNum(shows.length), shows.length);
        }
        final allPodcastEps =
            ref.watch(allPodcastEpisodesProvider).value ?? const <AudioTrack>[];
        final count = shows
            .where(
              (p) => allPodcastEps.any(
                (e) =>
                    (e.album ?? '').toLowerCase() == p.title.toLowerCase() &&
                    dlIds.contains(e.id),
              ),
            )
            .length;
        return l10n.libraryCountShows(fmtNum(count), count);
      case _LibraryCategory.episodes:
        final eps =
            (ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[])
                .where((e) => !downloadsOnly || dlIds.contains(e.id));
        final count = eps.length;
        return l10n.libraryCountEpisodes(fmtNum(count), count);
      case null:
        return null;
    }
  }

  List<_LibraryCategory> _categoriesForScope(
    _LibraryScope scope, {
    required bool showMusic,
    required bool showAudiobooks,
    required bool showPodcasts,
  }) {
    final base = switch (scope) {
      _LibraryScope.all || _LibraryScope.downloads => const [
        _LibraryCategory.playlists,
        _LibraryCategory.songs,
        _LibraryCategory.albums,
        _LibraryCategory.artists,
        _LibraryCategory.books,
        _LibraryCategory.authors,
        _LibraryCategory.podcasts,
        _LibraryCategory.episodes,
      ],
      _LibraryScope.favorites => const [
        _LibraryCategory.songs,
        _LibraryCategory.albums,
        _LibraryCategory.artists,
      ],
      _LibraryScope.bookmarks => const [
        _LibraryCategory.books,
        _LibraryCategory.podcasts,
      ],
      _LibraryScope.requests => const [
        _LibraryCategory.songs,
        _LibraryCategory.albums,
        _LibraryCategory.books,
      ],
      _LibraryScope.dislikes => const <_LibraryCategory>[],
    };
    return base
        .where(
          (c) => switch (c) {
            _LibraryCategory.playlists ||
            _LibraryCategory.songs ||
            _LibraryCategory.albums ||
            _LibraryCategory.artists => showMusic,
            _LibraryCategory.books ||
            _LibraryCategory.authors => showAudiobooks,
            _LibraryCategory.podcasts ||
            _LibraryCategory.episodes => showPodcasts,
          },
        )
        .toList();
  }

  String _categoryLabel(_LibraryCategory c) {
    final l10n = l10nOf(context);
    return switch (c) {
      _LibraryCategory.playlists => l10n.commonPlaylists,
      _LibraryCategory.songs => l10n.commonSongs,
      _LibraryCategory.albums => l10n.commonAlbums,
      _LibraryCategory.artists => l10n.commonArtists,
      _LibraryCategory.books => l10n.commonBooks,
      _LibraryCategory.authors => l10n.commonAuthors,
      _LibraryCategory.podcasts => l10n.commonPodcasts,
      _LibraryCategory.episodes => l10n.commonEpisodes,
    };
  }

  List<_LibrarySort> _sortsForCurrentView() => switch (_category) {
    _LibraryCategory.songs => const [
      _LibrarySort.recentActivity,
      _LibrarySort.recentlyAdded,
      _LibrarySort.recentlyPlayed,
      _LibrarySort.aToZ,
      _LibrarySort.zToA,
      _LibrarySort.artistAToZ,
      _LibrarySort.albumAToZ,
      _LibrarySort.durationLongest,
    ],
    _LibraryCategory.albums => const [
      _LibrarySort.recentActivity,
      _LibrarySort.recentlyAdded,
      _LibrarySort.aToZ,
      _LibrarySort.zToA,
      _LibrarySort.artistAToZ,
      _LibrarySort.releaseYearNewest,
      _LibrarySort.releaseYearOldest,
    ],
    _LibraryCategory.books => const [
      _LibrarySort.recentActivity,
      _LibrarySort.recentlyAdded,
      _LibrarySort.recentlyPlayed,
      _LibrarySort.aToZ,
      _LibrarySort.zToA,
      _LibrarySort.artistAToZ,
      _LibrarySort.releaseYearNewest,
      _LibrarySort.releaseYearOldest,
      _LibrarySort.durationLongest,
    ],
    _LibraryCategory.episodes => const [
      _LibrarySort.oldestFirst,
      _LibrarySort.newestFirst,
      _LibrarySort.aToZ,
      _LibrarySort.zToA,
      _LibrarySort.artistAToZ,
      _LibrarySort.durationShortest,
      _LibrarySort.durationLongest,
    ],
    _LibraryCategory.playlists ||
    _LibraryCategory.artists ||
    _LibraryCategory.authors => const [
      _LibrarySort.recentActivity,
      _LibrarySort.aToZ,
      _LibrarySort.zToA,
      _LibrarySort.mostItems,
    ],
    _LibraryCategory.podcasts || null => const [
      _LibrarySort.recentActivity,
      _LibrarySort.recentlyAdded,
      _LibrarySort.recentlyPlayed,
      _LibrarySort.aToZ,
      _LibrarySort.zToA,
    ],
  };

  String _sortLabel(_LibrarySort s) {
    final l10n = l10nOf(context);
    return switch (s) {
      _LibrarySort.recentActivity => l10n.librarySortRecentActivity,
      _LibrarySort.recentlyAdded => l10n.librarySortRecentlyAdded,
      _LibrarySort.recentlyPlayed => l10n.librarySortRecentlyPlayed,
      _LibrarySort.aToZ => l10n.librarySortAToZ,
      _LibrarySort.zToA => l10n.librarySortZToA,
      _LibrarySort.oldestFirst => l10n.librarySortOldestFirst,
      _LibrarySort.newestFirst => l10n.librarySortNewestFirst,
      _LibrarySort.releaseYearNewest => l10n.librarySortReleaseYearNewest,
      _LibrarySort.releaseYearOldest => l10n.librarySortReleaseYearOldest,
      _LibrarySort.artistAToZ =>
        _category == _LibraryCategory.books
            ? l10n.librarySortAuthorAToZ
            : l10n.librarySortArtistAToZ,
      _LibrarySort.albumAToZ => l10n.librarySortAlbumAToZ,
      _LibrarySort.durationLongest => l10n.librarySortDurationLongest,
      _LibrarySort.durationShortest => l10n.librarySortDurationShortest,
      _LibrarySort.mostItems =>
        _category == _LibraryCategory.artists
            ? l10n.librarySortMostAlbums
            : (_category == _LibraryCategory.authors
                  ? l10n.librarySortMostBooks
                  : l10n.librarySortMostSongs),
    };
  }

  List<T> _applySort<T>(
    List<T> list,
    String Function(T) keyOf, {
    String Function(T)? secondaryOf,
    DateTime? Function(T)? dateOf,
    int Function(T)? yearOf,
    int Function(T)? durationMsOf,
    int Function(T)? countOf,
    bool Function(T)? activeOf,
  }) {
    final copy = List<T>.from(list);
    int cmpText(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    switch (_sort) {
      case _LibrarySort.aToZ:
        copy.sort((a, b) => cmpText(keyOf(a), keyOf(b)));
      case _LibrarySort.zToA:
        copy.sort((a, b) => cmpText(keyOf(b), keyOf(a)));
      case _LibrarySort.artistAToZ:
      case _LibrarySort.albumAToZ:
        if (secondaryOf != null) {
          copy.sort((a, b) {
            final c = cmpText(secondaryOf(a), secondaryOf(b));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        } else {
          copy.sort((a, b) => cmpText(keyOf(a), keyOf(b)));
        }
      case _LibrarySort.oldestFirst:
        if (dateOf != null) {
          copy.sort((a, b) {
            final da = dateOf(a);
            final db = dateOf(b);
            if (da != null && db != null) {
              final c = da.compareTo(db);
              if (c != 0) return c;
            } else if (da != null) {
              return -1;
            } else if (db != null) {
              return 1;
            }
            return cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.newestFirst:
      case _LibrarySort.recentlyAdded:
        if (dateOf != null) {
          copy.sort((a, b) {
            final da = dateOf(a);
            final db = dateOf(b);
            if (da != null && db != null) {
              final c = db.compareTo(da);
              if (c != 0) return c;
            } else if (da != null) {
              return -1;
            } else if (db != null) {
              return 1;
            }
            return cmpText(keyOf(a), keyOf(b));
          });
        } else {
          return copy.reversed.toList();
        }
      case _LibrarySort.recentActivity:
      case _LibrarySort.recentlyPlayed:
        if (activeOf != null) {
          copy.sort((a, b) {
            final aa = activeOf(a) ? 0 : 1;
            final ab = activeOf(b) ? 0 : 1;
            if (aa != ab) return aa.compareTo(ab);
            return cmpText(keyOf(a), keyOf(b));
          });
        } else if (dateOf != null) {
          copy.sort((a, b) {
            final da = dateOf(a);
            final db = dateOf(b);
            if (da != null && db != null) {
              final c = db.compareTo(da);
              if (c != 0) return c;
            } else if (da != null) {
              return -1;
            } else if (db != null) {
              return 1;
            }
            return cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.releaseYearNewest:
        if (yearOf != null) {
          copy.sort((a, b) {
            final c = yearOf(b).compareTo(yearOf(a));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.releaseYearOldest:
        if (yearOf != null) {
          copy.sort((a, b) {
            final ya = yearOf(a) == 0 ? 9999 : yearOf(a);
            final yb = yearOf(b) == 0 ? 9999 : yearOf(b);
            final c = ya.compareTo(yb);
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.durationLongest:
        if (durationMsOf != null) {
          copy.sort((a, b) {
            final c = durationMsOf(b).compareTo(durationMsOf(a));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.durationShortest:
        if (durationMsOf != null) {
          copy.sort((a, b) {
            final c = durationMsOf(a).compareTo(durationMsOf(b));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
      case _LibrarySort.mostItems:
        if (countOf != null) {
          copy.sort((a, b) {
            final c = countOf(b).compareTo(countOf(a));
            return c != 0 ? c : cmpText(keyOf(a), keyOf(b));
          });
        }
    }
    return copy;
  }

  List<_AuthorGroup> _buildAuthorList(List<AlbumItem> books) {
    final l10n = l10nOf(context);
    final map = <String, _AuthorGroup>{};
    for (final b in books) {
      final name = b.artist.trim().isEmpty
          ? l10n.libraryUnknownAuthor
          : b.artist.trim();
      final key = name.toLowerCase();
      final prev = map[key];
      if (prev == null) {
        map[key] = _AuthorGroup(
          name: name,
          id: b.artistId,
          artworkUrl: b.artworkUrl,
          bookCount: 1,
        );
      } else {
        map[key] = _AuthorGroup(
          name: prev.name,
          id: prev.id ?? b.artistId,
          artworkUrl: prev.artworkUrl ?? b.artworkUrl,
          bookCount: prev.bookCount + 1,
        );
      }
    }
    return _applySort(map.values.toList(), (a) => a.name);
  }

  String _formatTs(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
