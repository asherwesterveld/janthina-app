import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/audio/app_audio_handler.dart';
import '../../core/logging/app_logger.dart';
import '../../core/models/media_models.dart';
import '../../core/plugin/janthina_plugin_client.dart' show MixRoute;
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';
import '../../core/storage/library_db.dart' show EpisodeStateRecord;
import '../screens/debug/mix_inspector_sheet.dart';
import '../screens/detail_screens.dart';
import '../screens/details/smart_mix_screen.dart';
import 'download_helpers.dart';
import 'artwork_image.dart';
import 'external_links.dart';

enum MediaMenuKind {
  song,
  album,
  playlist,
  artist,
  autoMix,
  book,
  author,
  podcastShow,
  podcastEpisode,
}

class MediaMenuTarget {
  const MediaMenuTarget._({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    this.artworkUrl,
    this.track,
    this.album,
    this.playlist,
    this.artist,
    this.podcast,
    this.authorName,
    this.authorId,
    this.mixRoute,
  });

  factory MediaMenuTarget.track(AudioTrack t) => MediaMenuTarget._(
    kind: switch (t.kind) {
      MediaKind.music => MediaMenuKind.song,
      MediaKind.audiobook => MediaMenuKind.book,
      MediaKind.podcast => MediaMenuKind.podcastEpisode,
    },
    id: t.id,
    title: t.title,
    subtitle: t.album != null && t.album!.isNotEmpty
        ? '${t.artist} · ${t.album}'
        : t.artist,
    artworkUrl: t.artworkUrl,
    track: t,
  );

  factory MediaMenuTarget.album(AlbumItem a) => MediaMenuTarget._(
    kind: a.kind == MediaKind.audiobook
        ? MediaMenuKind.book
        : MediaMenuKind.album,
    id: a.id,
    title: a.title,
    subtitle: a.artist,
    artworkUrl: a.artworkUrl,
    album: a,
  );

  factory MediaMenuTarget.playlist(PlaylistItem p) => MediaMenuTarget._(
    kind: MediaMenuKind.playlist,
    id: p.id,
    title: p.name,
    subtitle: p.trackCount != null ? '${p.trackCount} songs' : 'Playlist',
    artworkUrl: p.artworkUrl,
    playlist: p,
  );

  factory MediaMenuTarget.artist(ArtistItem a) => MediaMenuTarget._(
    kind: MediaMenuKind.artist,
    id: a.id,
    title: a.name,
    subtitle: a.id.startsWith('ext_') || a.id.startsWith('mb_')
        ? 'Artist · No music in library'
        : (a.albumCount != null ? '${a.albumCount} albums' : 'Artist'),
    artworkUrl: a.artworkUrl,
    artist: a,
  );

  factory MediaMenuTarget.author({
    required String name,
    String? id,
    String? artworkUrl,
  }) => MediaMenuTarget._(
    kind: MediaMenuKind.author,
    id: id ?? 'author_$name',
    title: name,
    subtitle: 'Author',
    artworkUrl: artworkUrl,
    authorName: name,
    authorId: id,
  );

  factory MediaMenuTarget.podcastShow(PodcastShow s) => MediaMenuTarget._(
    kind: MediaMenuKind.podcastShow,
    id: s.feedUrl,
    title: s.title,
    subtitle: s.author.isNotEmpty ? s.author : 'Podcast',
    artworkUrl: s.artworkUrl,
    podcast: s,
  );

  factory MediaMenuTarget.autoMix({
    required MixRoute route,
    required String title,
    required String subtitle,
    String? artworkUrl,
  }) => MediaMenuTarget._(
    kind: MediaMenuKind.autoMix,
    id: route.id,
    title: title,
    subtitle: subtitle,
    artworkUrl: artworkUrl,
    mixRoute: route,
  );

  final MediaMenuKind kind;
  final String id;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final AudioTrack? track;
  final AlbumItem? album;
  final PlaylistItem? playlist;
  final ArtistItem? artist;
  final PodcastShow? podcast;
  final String? authorName;
  final String? authorId;
  final MixRoute? mixRoute;

  String localizedSubtitle(AppLocalizations l10n) => switch (kind) {
    MediaMenuKind.playlist =>
      playlist?.trackCount != null
          ? l10n.menuPlaylistSongCount(playlist!.trackCount!)
          : l10n.libraryPlaylistFallback,
    MediaMenuKind.artist =>
      artist != null &&
              (artist!.id.startsWith('ext_') || artist!.id.startsWith('mb_'))
          ? l10n.menuArtistNoMusicInLibrary
          : (artist?.albumCount != null
                ? l10n.menuArtistAlbumCount(artist!.albumCount!)
                : l10n.libraryArtistFallback),
    MediaMenuKind.author => l10n.infoAuthorLabel,
    MediaMenuKind.podcastShow =>
      (podcast?.author.isNotEmpty ?? false)
          ? podcast!.author
          : l10n.libraryPodcastFallback,
    _ => subtitle,
  };

  bool get isMusic =>
      kind == MediaMenuKind.song ||
      kind == MediaMenuKind.album ||
      kind == MediaMenuKind.playlist ||
      kind == MediaMenuKind.artist;
}

/// Unified Sprint 4 3-dot / long-press context menu supporting all 8 item types.
Future<void> showMediaContextMenu(
  BuildContext context,
  WidgetRef ref,
  MediaMenuTarget target, {
  VoidCallback? onOpenAlbum,
  VoidCallback? onOpenArtist,
  VoidCallback? onOpenAuthor,
  VoidCallback? onOpenPodcast,
  VoidCallback? onRemoveFromPlaylist,
  VoidCallback? onEditPlaylist,
  VoidCallback? onViewDetails,
}) async {
  final liquidGlass = readLiquidGlassUi(ref);
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    constraints: modalSheetConstraints(context),
    backgroundColor: liquidGlass
        ? AppTheme.transparent
        : Theme.of(context).colorScheme.surfaceContainerLow,
    elevation: liquidGlass ? 0 : null,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => LiquidGlassSheetContainer(
      enabled: liquidGlass,
      child: _MediaContextMenuSheet(
        parentContext: context,
        parentRef: ref,
        target: target,
        onOpenAlbum: onOpenAlbum,
        onOpenArtist: onOpenArtist,
        onOpenAuthor: onOpenAuthor,
        onOpenPodcast: onOpenPodcast,
        onRemoveFromPlaylist: onRemoveFromPlaylist,
        onEditPlaylist: onEditPlaylist,
        onViewDetails: onViewDetails,
      ),
    ),
  );
}

class _MediaContextMenuSheet extends ConsumerStatefulWidget {
  const _MediaContextMenuSheet({
    required this.parentContext,
    required this.parentRef,
    required this.target,
    this.onOpenAlbum,
    this.onOpenArtist,
    this.onOpenAuthor,
    this.onOpenPodcast,
    this.onRemoveFromPlaylist,
    this.onEditPlaylist,
    this.onViewDetails,
  });

  final BuildContext parentContext;
  final WidgetRef parentRef;
  final MediaMenuTarget target;
  final VoidCallback? onOpenAlbum;
  final VoidCallback? onOpenArtist;
  final VoidCallback? onOpenAuthor;
  final VoidCallback? onOpenPodcast;
  final VoidCallback? onRemoveFromPlaylist;
  final VoidCallback? onEditPlaylist;
  final VoidCallback? onViewDetails;

  @override
  ConsumerState<_MediaContextMenuSheet> createState() =>
      _MediaContextMenuSheetState();
}

class _MediaContextMenuSheetState
    extends ConsumerState<_MediaContextMenuSheet> {
  bool? _wholeBookmarked;
  bool? _bookPlayed;

  @override
  void initState() {
    super.initState();
    unawaited(_loadInitialState());
    if (const {
      MediaMenuKind.song,
      MediaMenuKind.album,
      MediaMenuKind.artist,
    }.contains(widget.target.kind)) {
      unawaited(ref.read(excludedRecommendationsProvider.notifier).refresh());
    }
  }

  Future<void> _loadInitialState() async {
    final t = widget.target;
    if (t.kind == MediaMenuKind.book ||
        t.kind == MediaMenuKind.podcastEpisode) {
      final db = ref.read(libraryDbProvider);
      final marked = await db.hasWholeItemBookmark(t.id);
      bool? played;
      if (t.kind == MediaMenuKind.book) {
        final resume = await db.getResumePosition(t.id);
        final dur = t.track?.duration ?? t.album?.duration ?? Duration.zero;
        played =
            dur > Duration.zero &&
            resume.inMilliseconds >= (dur.inMilliseconds * 0.95);
      }
      if (mounted) {
        setState(() {
          _wholeBookmarked = marked;
          _bookPlayed = played;
        });
      }
    }
  }

  Widget _buildHeaderThumb() {
    final t = widget.target;
    final artKind = switch (t.kind) {
      MediaMenuKind.book || MediaMenuKind.author => MediaKind.audiobook,
      MediaMenuKind.podcastShow ||
      MediaMenuKind.podcastEpisode => MediaKind.podcast,
      _ => MediaKind.music,
    };
    if (t.kind == MediaMenuKind.artist || t.kind == MediaMenuKind.author) {
      return ClipOval(
        child: ArtworkImage(
          url: t.artworkUrl,
          size: 48,
          radius: 24,
          kind: artKind,
        ),
      );
    }
    if (t.kind == MediaMenuKind.book) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: SizedBox(
          width: 36,
          height: 52,
          child: ArtworkImage(
            url: t.artworkUrl,
            size: 52,
            radius: 5,
            kind: MediaKind.audiobook,
          ),
        ),
      );
    }
    return ArtworkImage(url: t.artworkUrl, size: 48, radius: 7, kind: artKind);
  }

  PinnedItem? _buildPinnedItem() {
    final t = widget.target;
    if (!t.isMusic) return null;
    return PinnedItem(
      id: t.id,
      kind: switch (t.kind) {
        MediaMenuKind.song => PinnedItemKind.song,
        MediaMenuKind.album => PinnedItemKind.album,
        MediaMenuKind.playlist => PinnedItemKind.playlist,
        MediaMenuKind.artist => PinnedItemKind.artist,
        _ => PinnedItemKind.song,
      },
      title: t.title,
      subtitle: t.localizedSubtitle(l10nOf(context)),
      artworkUrl: t.artworkUrl,
      artistId: t.track?.artistId ?? t.album?.artistId,
      albumId: t.track?.albumId ?? t.album?.id,
    );
  }

  AudioTrack? _bookAsTrack() {
    final t = widget.target;
    if (t.track != null) return t.track;
    final a = t.album;
    if (a == null) return null;
    return AudioTrack(
      id: a.id,
      title: a.title,
      artist: a.artist,
      album: a.title,
      albumId: a.id,
      artistId: a.artistId,
      artworkUrl: a.artworkUrl,
      duration: a.duration,
      kind: MediaKind.audiobook,
      resumePosition: a.resumePosition,
    );
  }

  Future<List<AudioTrack>> _resolveMusicTracks() async {
    final t = widget.target;
    if (t.track != null) return [t.track!];
    if (t.album != null) {
      return ref
          .read(libraryRepositoryProvider)
          .getAlbumTracks(t.album!.id, kind: t.album!.kind);
    }
    if (t.playlist != null) {
      return ref.read(jellyfinClientProvider).getPlaylistTracks(t.playlist!.id);
    }
    if (t.artist != null) {
      return ref.read(jellyfinClientProvider).getArtistTopTracks(t.artist!.id);
    }
    return const [];
  }

  Future<void> _enqueueMusic(
    AppAudioHandler handler, {
    required bool next,
  }) async {
    final parent = widget.parentContext;
    final parentRef = widget.parentRef;
    final l10n = l10nOf(context);
    final pendingTracks = _resolveMusicTracks();
    Navigator.pop(context);
    bool stillCurrent() =>
        parent.mounted &&
        identical(parentRef.read(audioHandlerProvider), handler);
    var message = l10n.menuQueueNoTracksAdded;
    try {
      final tracks = (await pendingTracks)
          .where((track) => track.kind == MediaKind.music && !track.isUnowned)
          .toList();
      if (!stillCurrent()) return;
      if (handler.snapshot.currentTrack?.kind.isLongForm ?? false) {
        message = l10n.menuQueueUnavailableSpokenWord;
      } else if (tracks.isNotEmpty) {
        final ids = tracks.map((track) => track.id).toSet();
        int requestedCount(PlaybackSnapshot state) =>
            state.queue.where((track) => ids.contains(track.id)).length;
        final before = handler.snapshot;
        if (next && before.queue.isNotEmpty) {
          for (final track in tracks.reversed) {
            if (!stillCurrent()) return;
            await handler.enqueueNext(track);
          }
        } else {
          // With an empty queue, start with the first track, not the last.
          await handler.enqueueAllLast(tracks);
        }
        final after = handler.snapshot;
        if (requestedCount(after) > requestedCount(before) &&
            (before.queue.isNotEmpty || after.lastError == null)) {
          message = next ? l10n.menuAddedToPlayNext : l10n.menuAddedToQueue;
        }
      }
    } catch (e) {
      AppLogger.instance.log('Queue add failed: $e', level: 'W');
      message = l10n.menuQueueCouldNotAdd;
    }
    if (parent.mounted && stillCurrent()) {
      showAppToast(parent, parentRef, message);
    }
  }

  Future<void> _startMusicRadio(AppAudioHandler handler) async {
    final parent = widget.parentContext;
    final parentRef = widget.parentRef;
    final l10n = l10nOf(context);
    final pendingTracks = _resolveMusicTracks();
    Navigator.pop(context);
    bool stillCurrent() =>
        parent.mounted &&
        identical(parentRef.read(audioHandlerProvider), handler);
    try {
      final tracks = await pendingTracks;
      if (!parent.mounted || !stillCurrent()) return;
      final music = tracks.where(
        (t) => t.kind == MediaKind.music && !t.isUnowned,
      );
      if (music.isNotEmpty) {
        await playTrackWithRadio(parentRef, music.first, context: parent);
      }
    } catch (e) {
      AppLogger.instance.log('Start radio failed: $e', level: 'W');
      if (parent.mounted && stillCurrent()) {
        showAppToast(parent, parentRef, l10n.menuCouldNotStartRadio);
      }
    }
  }

  void _openDetails() {
    if (widget.onViewDetails != null) {
      widget.onViewDetails!();
      return;
    }
    final t = widget.target;
    final nav = Navigator.of(widget.parentContext);
    switch (t.kind) {
      case MediaMenuKind.song:
        final albums = ref.read(albumsProvider).value ?? const <AlbumItem>[];
        final match = albums
            .where(
              (a) =>
                  a.id == t.track?.albumId ||
                  a.title.toLowerCase() == (t.track?.album ?? '').toLowerCase(),
            )
            .firstOrNull;
        if (match != null) {
          unawaited(
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => AlbumDetailScreen(album: match),
              ),
            ),
          );
        }
      case MediaMenuKind.album:
      case MediaMenuKind.book:
        final album =
            t.album ??
            AlbumItem(
              id: t.track?.albumId ?? t.id,
              title: t.track?.album ?? t.title,
              artist: t.track?.artist ?? t.localizedSubtitle(l10nOf(context)),
              artistId: t.track?.artistId,
              artworkUrl: t.artworkUrl,
              kind: t.kind == MediaMenuKind.book
                  ? MediaKind.audiobook
                  : MediaKind.music,
              duration: t.track?.duration ?? Duration.zero,
              resumePosition: t.track?.resumePosition ?? Duration.zero,
            );
        unawaited(
          nav.push(
            MaterialPageRoute<void>(
              builder: (_) => AlbumDetailScreen(album: album),
            ),
          ),
        );
      case MediaMenuKind.playlist:
        if (t.playlist != null) {
          unawaited(
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => PlaylistDetailScreen(playlist: t.playlist!),
              ),
            ),
          );
        }
      case MediaMenuKind.artist:
        if (t.artist != null) {
          unawaited(
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => ArtistDetailScreen(artist: t.artist!),
              ),
            ),
          );
        }
      case MediaMenuKind.author:
        unawaited(
          nav.push(
            MaterialPageRoute<void>(
              builder: (_) => AuthorDetailScreen(
                authorName: t.authorName ?? t.title,
                authorId: t.authorId,
              ),
            ),
          ),
        );
      case MediaMenuKind.podcastShow:
        if (t.podcast != null) {
          unawaited(
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => PodcastDetailScreen(show: t.podcast!),
              ),
            ),
          );
        }
      case MediaMenuKind.podcastEpisode:
        if (t.track != null) {
          unawaited(
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => PodcastEpisodeDetailScreen(episode: t.track!),
              ),
            ),
          );
        }
      case MediaMenuKind.autoMix:
        _openAutoMix();
    }
  }

  void _openAutoMix({bool refresh = false}) {
    final target = widget.target;
    final route = target.mixRoute!;
    final parent = widget.parentContext;
    final accent = Theme.of(parent).colorScheme.primary;
    unawaited(
      Navigator.of(parent).push(
        MaterialPageRoute<void>(
          builder: (_) => SmartMixScreen(
            mixType: route.id,
            recommendation: route.recommendation,
            refreshOnOpen: refresh,
            title: target.title,
            subtitle: target.subtitle,
            accentColor: accent,
          ),
        ),
      ),
    );
  }

  void _goToParentCreator() {
    final t = widget.target;
    final nav = Navigator.of(widget.parentContext);
    switch (t.kind) {
      case MediaMenuKind.song:
      case MediaMenuKind.album:
        if (widget.onOpenArtist != null) {
          widget.onOpenArtist!();
          return;
        }
        final name = t.track?.artist ?? t.album?.artist ?? '';
        final id = t.track?.artistId ?? t.album?.artistId ?? 'ext_$name';
        if (name.isEmpty) return;
        unawaited(
          nav.push(
            MaterialPageRoute<void>(
              builder: (_) => ArtistDetailScreen(
                artist: ArtistItem(id: id, name: name),
              ),
            ),
          ),
        );
      case MediaMenuKind.book:
        if (widget.onOpenAuthor != null) {
          widget.onOpenAuthor!();
          return;
        }
        final name = t.track?.artist ?? t.album?.artist ?? '';
        final id = t.track?.artistId ?? t.album?.artistId;
        if (name.isEmpty) return;
        unawaited(
          nav.push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  AuthorDetailScreen(authorName: name, authorId: id),
            ),
          ),
        );
      case MediaMenuKind.podcastEpisode:
        if (widget.onOpenPodcast != null) {
          widget.onOpenPodcast!();
          return;
        }
        final shows = ref.read(podcastsProvider);
        final match = shows
            .where(
              (s) =>
                  s.title.toLowerCase() == (t.track?.album ?? '').toLowerCase(),
            )
            .firstOrNull;
        if (match != null) {
          unawaited(
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => PodcastDetailScreen(show: match),
              ),
            ),
          );
        }
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final t = widget.target;
    final scheme = Theme.of(context).colorScheme;
    final handler = ref.watch(audioHandlerProvider);
    final pinnedList = ref.watch(pinnedItemsProvider);
    final isPinned = pinnedList.any((p) => p.id == t.id);
    final favorites = ref.watch(favoritesProvider);
    final dislikes = ref.watch(dislikedTracksProvider);
    ref.watch(excludedRecommendationsProvider);
    final exclusions = ref.read(excludedRecommendationsProvider.notifier);
    Widget exclusionTile(String id, String kind) {
      final hidden = exclusions.contains(id, kind);
      return ListTile(
        leading: Icon(
          hidden ? Icons.visibility_off_rounded : Icons.visibility_off_outlined,
          color: hidden ? scheme.primary : null,
        ),
        title: Text(
          hidden ? l10n.menuAllowInSuggestions : l10n.menuDontSuggest,
        ),
        onTap: () async {
          final parent = widget.parentContext;
          Navigator.pop(context);
          final ok = await exclusions.toggle(
            id,
            itemKind: kind,
            exclude: !hidden,
          );
          if (!ok && parent.mounted) {
            ScaffoldMessenger.of(parent).showSnackBar(
              buildLiquidGlassSnackBar(
                parent,
                liquidGlass: liquidGlass,
                message: l10n.menuCouldNotUpdateRecommendations,
              ),
            );
          }
        },
      );
    }

    final followed = ref.watch(followedArtistsProvider);
    final downloads = ref.watch(downloadsProvider);
    final epStates =
        ref.watch(episodeStatesProvider).value ??
        const <String, EpisodeStateRecord>{};
    final isDownloaded = downloads.items.containsKey(t.id);

    final playbackItems = <Widget>[];
    final libraryItems = <Widget>[];
    final navItems = <Widget>[];

    // 1. Playback / Discovery (Music only)
    if (t.kind == MediaMenuKind.song ||
        t.kind == MediaMenuKind.album ||
        t.kind == MediaMenuKind.playlist) {
      final isUnowned = t.track?.isUnowned ?? false;
      if (!isUnowned) {
        final longFormActive = ref.watch(
          playbackProvider.select(
            (s) => s.currentTrack?.kind.isLongForm ?? false,
          ),
        );
        playbackItems.addAll([
          if (!longFormActive) ...[
            ListTile(
              leading: const Icon(Icons.playlist_play_rounded),
              title: Text(l10n.playNextLabel),
              onTap: () => unawaited(_enqueueMusic(handler, next: true)),
            ),
            ListTile(
              leading: const Icon(Icons.queue_music_rounded),
              title: Text(l10n.addToQueueLabel),
              onTap: () => unawaited(_enqueueMusic(handler, next: false)),
            ),
          ],
          ListTile(
            leading: const Icon(Icons.radio_rounded),
            title: Text(l10n.menuStartRadio),
            onTap: () => unawaited(_startMusicRadio(handler)),
          ),
        ]);
      }
    } else if (t.kind == MediaMenuKind.artist) {
      playbackItems.add(
        ListTile(
          leading: const Icon(Icons.radio_rounded),
          title: Text(l10n.menuStartRadio),
          onTap: () => unawaited(_startMusicRadio(handler)),
        ),
      );
    }

    // 2. Library / Saved
    switch (t.kind) {
      case MediaMenuKind.song:
        final tr = t.track!;
        if (!tr.isUnowned) {
          libraryItems.add(
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded),
              title: Text(l10n.playerAddToPlaylist),
              onTap: () {
                Navigator.pop(context);
                unawaited(
                  showAddToPlaylistSheet(widget.parentContext, ref, tr),
                );
              },
            ),
          );
          if (widget.onRemoveFromPlaylist != null) {
            libraryItems.add(
              ListTile(
                leading: const Icon(Icons.playlist_remove_rounded),
                title: Text(l10n.menuRemoveFromPlaylist),
                onTap: () {
                  Navigator.pop(context);
                  widget.onRemoveFromPlaylist!();
                },
              ),
            );
          }
          final isSmartDl =
              ref.read(downloadsProvider).items[tr.id]?.isSmart ?? false;
          libraryItems.add(
            ListTile(
              leading: Icon(
                downloadIconFor(isDownloaded: isDownloaded, isSmart: isSmartDl),
                color: downloadIconColorFor(
                  context,
                  isDownloaded: isDownloaded,
                  isSmart: isSmartDl,
                ),
              ),
              title: Text(
                isDownloaded
                    ? (isSmartDl
                          ? l10n.downloadKeepPermanently
                          : l10n.downloadRemoveTooltip)
                    : l10n.downloadAction,
              ),
              onTap: () {
                final parent = widget.parentContext;
                final parentRef = widget.parentRef;
                Navigator.pop(context);
                unawaited(handleTrackDownloadTap(parent, parentRef, tr));
              },
            ),
          );
          final isFav = favorites.any((f) => f.id == tr.id);
          libraryItems.add(
            ListTile(
              leading: Icon(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFav ? scheme.primary : null,
              ),
              title: Text(
                isFav ? l10n.menuRemoveFromFavorites : l10n.playerFavorite,
              ),
              onTap: () async {
                final parent = widget.parentContext;
                final parentRef = widget.parentRef;
                Navigator.pop(context);
                parentRef
                    .read(favoritesProvider.notifier)
                    .toggleOptimistic(tr.copyWith(isFavorite: !isFav));
                try {
                  final synced = await parentRef
                      .read(offlineMutationServiceProvider)
                      .toggleFavorite(tr.id, !isFav);
                  if (!synced && parent.mounted) {
                    showAppToast(
                      parent,
                      parentRef,
                      l10n.menuSavedOfflineSyncWhenConnected,
                    );
                  }
                } catch (e) {
                  AppLogger.instance.log(
                    'Context menu toggleFavorite failed: $e',
                    level: 'W',
                  );
                  parentRef
                      .read(favoritesProvider.notifier)
                      .toggleOptimistic(tr.copyWith(isFavorite: isFav));
                  if (parent.mounted) {
                    showAppToast(
                      parent,
                      parentRef,
                      'Failed to update favorite',
                    );
                  }
                }
              },
            ),
          );
          final isDisliked = dislikes.contains(tr.id);
          libraryItems.add(
            ListTile(
              leading: Icon(
                isDisliked
                    ? Icons.thumb_down_rounded
                    : Icons.thumb_down_outlined,
                color: isDisliked ? scheme.error : null,
              ),
              title: Text(
                isDisliked ? l10n.menuRemoveDislike : l10n.menuDislike,
              ),
              subtitle: Text(
                isDisliked
                    ? l10n.menuRestoreInRecommendations
                    : l10n.menuHidesFromMixes,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              onTap: () async {
                final parentRef = widget.parentRef;
                Navigator.pop(context);
                await parentRef
                    .read(dislikedTracksProvider.notifier)
                    .toggle(tr.id);
                await exclusions.toggle(tr.id, exclude: !isDisliked);
              },
            ),
          );
        }
      case MediaMenuKind.album:
        final al = t.album!;
        libraryItems.add(exclusionTile(al.id, 'album'));
        libraryItems.add(
          ListTile(
            leading: const Icon(Icons.playlist_add_rounded),
            title: Text(l10n.playerAddToPlaylist),
            onTap: () async {
              final parent = widget.parentContext;
              final parentRef = widget.parentRef;
              final pendingTracks = _resolveMusicTracks();
              Navigator.pop(context);
              final tracks = await pendingTracks;
              if (tracks.isNotEmpty && parent.mounted) {
                await showAddToPlaylistSheet(parent, parentRef, tracks.first);
              }
            },
          ),
        );
        libraryItems.add(
          ListTile(
            leading: Icon(
              isDownloaded
                  ? Icons.download_done_rounded
                  : Icons.download_outlined,
            ),
            title: Text(
              isDownloaded ? l10n.downloadRemoveTooltip : l10n.downloadAction,
            ),
            onTap: () async {
              final mgr = widget.parentRef.read(downloadManagerProvider);
              final pendingTracks = _resolveMusicTracks();
              Navigator.pop(context);
              final tracks = await pendingTracks;
              for (final tr in tracks) {
                if (isDownloaded) {
                  await mgr.deleteDownload(tr.id);
                } else {
                  await mgr.downloadTrack(tr);
                }
              }
            },
          ),
        );
        final isFav = favorites.any((f) => f.id == al.id || f.albumId == al.id);
        libraryItems.add(
          ListTile(
            leading: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFav ? scheme.primary : null,
            ),
            title: Text(
              isFav ? l10n.menuRemoveFromFavorites : l10n.playerFavorite,
            ),
            onTap: () async {
              final parent = widget.parentContext;
              final parentRef = widget.parentRef;
              Navigator.pop(context);
              final synced = await parentRef
                  .read(offlineMutationServiceProvider)
                  .toggleFavorite(al.id, !isFav);
              if (!parent.mounted) return;
              parentRef.invalidate(albumsProvider);
              if (!synced) {
                showAppToast(
                  parent,
                  parentRef,
                  l10n.menuSavedOfflineSyncWhenConnected,
                );
              }
            },
          ),
        );
      case MediaMenuKind.playlist:
        libraryItems.add(
          ListTile(
            leading: Icon(
              isDownloaded
                  ? Icons.download_done_rounded
                  : Icons.download_outlined,
            ),
            title: Text(
              isDownloaded ? l10n.downloadRemoveTooltip : l10n.downloadAction,
            ),
            onTap: () async {
              final mgr = widget.parentRef.read(downloadManagerProvider);
              final pendingTracks = _resolveMusicTracks();
              Navigator.pop(context);
              final tracks = await pendingTracks;
              for (final tr in tracks) {
                if (isDownloaded) {
                  await mgr.deleteDownload(tr.id);
                } else {
                  await mgr.downloadTrack(tr);
                }
              }
            },
          ),
        );
        if (widget.onEditPlaylist != null) {
          libraryItems.add(
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.menuEditPlaylist),
              onTap: () {
                Navigator.pop(context);
                widget.onEditPlaylist!();
              },
            ),
          );
        }
      case MediaMenuKind.artist:
        final ar = t.artist!;
        final lower = ar.name.trim().toLowerCase();
        final isFavArtist = followed.any(
          (a) => a.trim().toLowerCase() == lower,
        );
        final isExternal = ar.id.startsWith('ext_') || ar.id.startsWith('mb_');
        libraryItems.add(
          ListTile(
            leading: Icon(
              isFavArtist
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: isFavArtist ? scheme.primary : null,
            ),
            title: Text(
              isFavArtist ? l10n.menuFavoritedArtist : l10n.menuFavoriteArtist,
            ),
            subtitle: Text(
              isExternal
                  ? l10n.menuArtistExternalSubtitle
                  : l10n.menuArtistJellyfinSubtitle,
            ),
            onTap: () {
              Navigator.pop(context);
              unawaited(
                ref
                    .read(followedArtistsProvider.notifier)
                    .toggle(ar.name, artistId: isExternal ? null : ar.id),
              );
            },
          ),
        );
        if (!isExternal) libraryItems.add(exclusionTile(ar.id, 'artist'));
      case MediaMenuKind.autoMix:
        playbackItems.addAll([
          ListTile(
            leading: const Icon(Icons.refresh_rounded),
            title: Text(l10n.menuRefreshMix),
            onTap: () {
              Navigator.pop(context);
              _openAutoMix(refresh: true);
            },
          ),
        ]);
        if (t.mixRoute!.recommendation) {
          navItems.add(
            ListTile(
              leading: const Icon(Icons.query_stats_rounded),
              title: Text(l10n.menuWhyThisMix),
              onTap: () {
                Navigator.pop(context);
                unawaited(
                  showMixInspectorSheet(
                    widget.parentContext,
                    route: t.mixRoute!,
                    mixTitle: t.title,
                  ),
                );
              },
            ),
          );
        }
      case MediaMenuKind.book:
        final bookTrack = _bookAsTrack();
        final marked = _wholeBookmarked ?? false;
        libraryItems.add(
          ListTile(
            leading: Icon(
              marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: marked ? scheme.primary : null,
            ),
            title: Text(marked ? l10n.menuRemoveBookmark : l10n.menuBookmark),
            onTap: () async {
              final parent = widget.parentContext;
              final parentRef = widget.parentRef;
              Navigator.pop(context);
              await parentRef
                  .read(libraryDbProvider)
                  .toggleWholeItemBookmark(t.id);
              if (parent.mounted) parentRef.invalidate(allBookmarksProvider);
            },
          ),
        );
        final played = _bookPlayed ?? false;
        libraryItems.add(
          ListTile(
            leading: Icon(
              played
                  ? Icons.radio_button_unchecked_rounded
                  : Icons.check_circle_outline_rounded,
            ),
            title: Text(
              played ? l10n.menuMarkAsUnplayed : l10n.menuMarkAsPlayed,
            ),
            onTap: () async {
              final parent = widget.parentContext;
              final parentRef = widget.parentRef;
              Navigator.pop(context);
              final dur = bookTrack?.duration ?? Duration.zero;
              final pos = played ? Duration.zero : dur;
              await parentRef
                  .read(libraryDbProvider)
                  .saveResumePosition(t.id, pos);
              if (!parent.mounted) return;
              if (!parentRef.read(settingsProvider).offlineMode &&
                  parentRef.read(authProvider) != null) {
                try {
                  await parentRef
                      .read(jellyfinClientProvider)
                      .reportProgress(
                        itemId: t.id,
                        position: pos,
                        isPaused: true,
                      );
                } catch (e) {
                  AppLogger.instance.log(
                    'Report audiobook progress failed: $e',
                    level: 'W',
                  );
                }
              }
              if (parent.mounted) parentRef.invalidate(audiobooksProvider);
            },
          ),
        );
        if (bookTrack != null) {
          libraryItems.add(
            ListTile(
              leading: Icon(
                isDownloaded
                    ? Icons.download_done_rounded
                    : Icons.download_outlined,
              ),
              title: Text(
                isDownloaded ? l10n.downloadRemoveTooltip : l10n.downloadAction,
              ),
              onTap: () {
                Navigator.pop(context);
                if (isDownloaded) {
                  unawaited(
                    ref.read(downloadManagerProvider).deleteDownload(t.id),
                  );
                } else {
                  unawaited(
                    ref.read(downloadManagerProvider).downloadTrack(bookTrack),
                  );
                }
              },
            ),
          );
        }
      case MediaMenuKind.author:
        break;
      case MediaMenuKind.podcastShow:
        final show = t.podcast!;
        libraryItems.addAll([
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text(l10n.menuDownloadLatestEpisode),
            onTap: () {
              Navigator.pop(context);
              final eps =
                  ref.read(allPodcastEpisodesProvider).value ??
                  const <AudioTrack>[];
              final latest = eps
                  .where(
                    (e) =>
                        (e.album ?? '').toLowerCase() ==
                        show.title.toLowerCase(),
                  )
                  .firstOrNull;
              if (latest != null) {
                unawaited(
                  ref.read(downloadManagerProvider).downloadTrack(latest),
                );
              }
            },
          ),
          ListTile(
            leading: Icon(Icons.unsubscribe_outlined, color: scheme.error),
            title: Text(
              l10n.menuUnsubscribe,
              style: TextStyle(color: scheme.error),
            ),
            onTap: () {
              Navigator.pop(context);
              unawaited(
                ref.read(podcastsProvider.notifier).unsubscribe(show.feedUrl),
              );
            },
          ),
        ]);
      case MediaMenuKind.podcastEpisode:
        final ep = t.track!;
        final st = epStates[ep.id];
        final isPlayed = st?.played ?? false;
        final inboxIds =
            (ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[])
                .map((e) => e.id)
                .toSet();
        final inInbox =
            st?.inboxState == 1 ||
            ((st?.inboxState ?? 0) != -1 && inboxIds.contains(ep.id));
        final marked = _wholeBookmarked ?? false;
        libraryItems.addAll([
          ListTile(
            leading: Icon(
              marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: marked ? scheme.primary : null,
            ),
            title: Text(marked ? l10n.menuRemoveBookmark : l10n.menuBookmark),
            onTap: () async {
              final parent = widget.parentContext;
              final parentRef = widget.parentRef;
              Navigator.pop(context);
              await parentRef
                  .read(libraryDbProvider)
                  .toggleWholeItemBookmark(ep.id);
              if (parent.mounted) parentRef.invalidate(allBookmarksProvider);
            },
          ),
          ListTile(
            leading: Icon(
              isPlayed
                  ? Icons.radio_button_unchecked_rounded
                  : Icons.check_circle_outline_rounded,
            ),
            title: Text(
              isPlayed ? l10n.menuMarkAsUnplayed : l10n.menuMarkAsPlayed,
            ),
            onTap: () async {
              final parentRef = widget.parentRef;
              Navigator.pop(context);
              await parentRef
                  .read(libraryDbProvider)
                  .setEpisodePlayed(ep.id, !isPlayed);
            },
          ),
          ListTile(
            leading: Icon(
              inInbox ? Icons.inbox_rounded : Icons.move_to_inbox_rounded,
            ),
            title: Text(
              inInbox ? l10n.menuRemoveFromInbox : l10n.menuAddToInbox,
            ),
            onTap: () async {
              final parentRef = widget.parentRef;
              Navigator.pop(context);
              await setPodcastEpisodeInInbox(parentRef, ep.id, !inInbox);
            },
          ),
          ListTile(
            leading: Icon(
              downloadIconFor(
                isDownloaded: isDownloaded,
                isSmart:
                    ref.read(downloadsProvider).items[ep.id]?.isSmart ?? false,
              ),
              color: downloadIconColorFor(
                context,
                isDownloaded: isDownloaded,
                isSmart:
                    ref.read(downloadsProvider).items[ep.id]?.isSmart ?? false,
              ),
            ),
            title: Text(
              isDownloaded
                  ? ((ref.read(downloadsProvider).items[ep.id]?.isSmart ??
                            false)
                        ? l10n.downloadKeepPermanently
                        : l10n.downloadRemoveTooltip)
                  : l10n.downloadAction,
            ),
            onTap: () {
              final parent = widget.parentContext;
              final parentRef = widget.parentRef;
              Navigator.pop(context);
              unawaited(handleTrackDownloadTap(parent, parentRef, ep));
            },
          ),
        ]);
    }

    // 3. Navigation / External
    if (t.kind == MediaMenuKind.song &&
        ((t.track?.album ?? '').isNotEmpty ||
            (t.track?.albumId ?? '').isNotEmpty)) {
      navItems.add(
        ListTile(
          leading: const Icon(Icons.album_outlined),
          title: Text(l10n.menuGoToAlbum),
          onTap: () {
            Navigator.pop(context);
            if (widget.onOpenAlbum != null) {
              widget.onOpenAlbum!();
            } else {
              final albums =
                  ref.read(albumsProvider).value ?? const <AlbumItem>[];
              final match = albums
                  .where(
                    (a) =>
                        a.id == t.track?.albumId ||
                        a.title.toLowerCase() ==
                            (t.track?.album ?? '').toLowerCase(),
                  )
                  .firstOrNull;
              if (match != null) {
                unawaited(
                  Navigator.of(widget.parentContext).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AlbumDetailScreen(album: match),
                    ),
                  ),
                );
              }
            }
          },
        ),
      );
    }

    if (t.kind == MediaMenuKind.song || t.kind == MediaMenuKind.album) {
      navItems.add(
        ListTile(
          leading: const Icon(Icons.person_outline_rounded),
          title: Text(l10n.menuGoToArtist),
          onTap: () {
            Navigator.pop(context);
            _goToParentCreator();
          },
        ),
      );
    } else if (t.kind == MediaMenuKind.book) {
      navItems.add(
        ListTile(
          leading: const Icon(Icons.person_outline_rounded),
          title: Text(l10n.menuGoToAuthor),
          onTap: () {
            Navigator.pop(context);
            _goToParentCreator();
          },
        ),
      );
    } else if (t.kind == MediaMenuKind.podcastEpisode) {
      navItems.add(
        ListTile(
          leading: const Icon(Icons.podcasts_rounded),
          title: Text(l10n.menuGoToPodcast),
          onTap: () {
            Navigator.pop(context);
            _goToParentCreator();
          },
        ),
      );
    }

    if (t.kind == MediaMenuKind.podcastShow ||
        t.kind == MediaMenuKind.podcastEpisode) {
      final shareUrl = t.podcast?.feedUrl ?? t.track?.externalUrl ?? '';
      if (shareUrl.isNotEmpty) {
        navItems.add(
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: Text(l10n.menuShareRssLink),
            onTap: () {
              Navigator.pop(context);
              unawaited(SharePlus.instance.share(ShareParams(text: shareUrl)));
            },
          ),
        );
      }
    }

    final extKind = switch (t.kind) {
      MediaMenuKind.book || MediaMenuKind.author => MediaKind.audiobook,
      MediaMenuKind.podcastShow ||
      MediaMenuKind.podcastEpisode => MediaKind.podcast,
      _ => MediaKind.music,
    };
    navItems.add(
      ListTile(
        leading: const Icon(Icons.open_in_new_rounded),
        title: Text(l10n.menuOpenInEllipsis),
        onTap: () {
          Navigator.pop(context);
          showOpenInAnotherAppSheet(
            widget.parentContext,
            '${t.title} ${t.localizedSubtitle(l10n)}',
            kind: extKind,
          );
        },
      ),
    );
    navItems.add(
      ListTile(
        leading: const Icon(Icons.info_outline_rounded),
        title: Text(l10n.menuViewDetails),
        onTap: () {
          Navigator.pop(context);
          _openDetails();
        },
      ),
    );

    final pinCandidate = _buildPinnedItem();

    return MediaQuery.removePadding(
      context: context,
      removeLeft: true,
      removeRight: true,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        bottom: !liquidGlass,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!liquidGlass) ...[
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  liquidGlass ? 10 : 14,
                  12,
                  10,
                ),
                child: Row(
                  children: [
                    _buildHeaderThumb(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            t.localizedSubtitle(l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (pinCandidate != null)
                      LiquidGlassIconButton(
                        enabled: liquidGlass,
                        active: isPinned,
                        tooltip: isPinned
                            ? l10n.menuUnpinFromForYou
                            : l10n.menuPinToForYou,
                        icon: isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        iconColor: isPinned
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        onPressed: () {
                          unawaited(
                            ref
                                .read(pinnedItemsProvider.notifier)
                                .togglePin(pinCandidate),
                          );
                        },
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 12),
                  children: [
                    ...playbackItems,
                    if (playbackItems.isNotEmpty && libraryItems.isNotEmpty)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    ...libraryItems,
                    if ((playbackItems.isNotEmpty || libraryItems.isNotEmpty) &&
                        navItems.isNotEmpty)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    ...navItems,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
