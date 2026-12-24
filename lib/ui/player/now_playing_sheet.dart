import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../core/audio/app_audio_handler.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/storage/app_database.dart';
import '../screens/dislikes_screen.dart';
import '../theme/adaptive_layout.dart';
import '../widgets/download_helpers.dart';
import '../widgets/artwork_image.dart';
import '../widgets/cast_sheet.dart';
import '../widgets/external_links.dart';
import '../widgets/marquee_text.dart';
import 'bookmarks_panel.dart';
import 'chapters_transcript_panel.dart';
import 'long_form_info_panel.dart';
import 'lyrics_panel.dart';
import 'player_seek_bar.dart';
import 'track_details_panel.dart';
import 'up_next_panel.dart';

enum _PlayerPanel {
  details,
  queue,
  lyrics,
  info,
  chapters,
  bookmarks,
}

const double kDrawerMidStop = 0.5;

double resolveDrawerSnapTarget(double value, double velocity) {
  if (velocity < -2000) return 1.0;
  if (velocity < -1400) return value > 0.35 ? 1.0 : kDrawerMidStop;
  if (velocity < -300) return value < 0.52 ? kDrawerMidStop : 1.0;
  if (velocity > 1600) return value < 0.65 ? 0.0 : kDrawerMidStop;
  if (velocity > 300) return value > 0.52 ? kDrawerMidStop : 0.0;
  if (value < 0.25) return 0.0;
  if (value < 0.75) return kDrawerMidStop;
  return 1.0;
}

enum _VerticalDragMode { none, sheet, drawer }

/// Selects the next podcast episode to suggest after [completed] finishes.
///
/// Priority:
/// 1. Oldest unplayed episode in [inboxEpisodes] from the same show that is
///    chronologically newer than [completed] (e.g. ep 17 -> ep 18, or ep 19).
/// 2. Oldest unplayed episode in [inboxEpisodes] from the same show.
/// 3. Oldest unplayed episode in [inboxEpisodes] across all shows.
AudioTrack? selectNextPodcastEpisode({
  required AudioTrack completed,
  required List<AudioTrack> inboxEpisodes,
  required bool Function(String episodeId) isPlayed,
}) {
  final eligible = inboxEpisodes
      .where((e) => e.id != completed.id && !isPlayed(e.id))
      .toList();
  if (eligible.isEmpty) return null;

  int compareOldestFirst(AudioTrack a, AudioTrack b) {
    final ta = a.publishedAt;
    final tb = b.publishedAt;
    if (ta != null && tb != null) {
      final cmp = ta.compareTo(tb);
      if (cmp != 0) return cmp;
    } else if (ta != null) {
      return -1;
    } else if (tb != null) {
      return 1;
    }
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  bool isSameShow(AudioTrack e) {
    final compAlbum = (completed.album ?? '').trim().toLowerCase();
    final eAlbum = (e.album ?? '').trim().toLowerCase();
    if (compAlbum.isNotEmpty && eAlbum.isNotEmpty) {
      return eAlbum == compAlbum;
    }
    final compArtist = completed.artist.trim().toLowerCase();
    final eArtist = e.artist.trim().toLowerCase();
    return compArtist.isNotEmpty && eArtist == compArtist;
  }

  final sameShow = eligible.where(isSameShow).toList()..sort(compareOldestFirst);
  if (sameShow.isNotEmpty) {
    final compTime = completed.publishedAt;
    if (compTime != null) {
      for (final ep in sameShow) {
        if (ep.publishedAt != null && ep.publishedAt!.isAfter(compTime)) {
          return ep;
        }
      }
    }
    return sameShow.first;
  }

  final allSorted = List<AudioTrack>.from(eligible)..sort(compareOldestFirst);
  return allSorted.first;
}

class NowPlayingSheet extends ConsumerStatefulWidget {
  const NowPlayingSheet({
    super.key,
    required this.controller,
    required this.minHeight,
    required this.bottomNavHeight,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    required this.onOpenAuthor,
    required this.onOpenPodcastShow,
    required this.onOpenFavorites,
  });

  final AnimationController controller;
  final double minHeight;
  final double bottomNavHeight;
  final void Function(AlbumItem album) onOpenAlbum;
  final void Function(ArtistItem artist) onOpenArtist;
  final void Function(String authorName, String? authorId) onOpenAuthor;
  final void Function(PodcastShow show) onOpenPodcastShow;
  final VoidCallback onOpenFavorites;

  @override
  ConsumerState<NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends ConsumerState<NowPlayingSheet>
    with SingleTickerProviderStateMixin {
  _PlayerPanel _activeTab = _PlayerPanel.queue;
  _VerticalDragMode _dragMode = _VerticalDragMode.none;
  bool _ignoreDrawerDrag = false;
  late final AnimationController _drawerCtrl;
  late final ValueNotifier<SkippedAdNotice?> _skippedAdNotifier;
  String? _playerToastText;
  String? _playerToastActionLabel;
  VoidCallback? _playerToastAction;
  Timer? _playerToastTimer;

  @override
  void initState() {
    super.initState();
    _drawerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    widget.controller.addListener(_onSheetAnimTick);
    _skippedAdNotifier = ref.read(audioHandlerProvider).skippedAdNotifier;
    _skippedAdNotifier.addListener(_onAdSkipped);
  }

  void _onAdSkipped() {
    final notice = _skippedAdNotifier.value;
    if (notice == null || !mounted) return;
    _showPlayerToast(
      'Skipped ad',
      actionLabel: 'Undo',
      onAction: () => unawaited(ref.read(audioHandlerProvider).undoLastSkippedAd()),
    );
  }

  void _onSheetAnimTick() {
    if (widget.controller.value < 0.05 && _drawerCtrl.value > 0) {
      _drawerCtrl.value = 0.0;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSheetAnimTick);
    _skippedAdNotifier.removeListener(_onAdSkipped);
    _drawerCtrl.dispose();
    _playerToastTimer?.cancel();
    super.dispose();
  }

  AudioTrack? _resolveSuggestedNextLongForm(AudioTrack completed) {
    if (completed.kind == MediaKind.podcast) {
      final epStates =
          ref.read(episodeStatesProvider).value ?? const <String, dynamic>{};
      final inbox = ref.read(podcastInboxProvider).value ?? const <AudioTrack>[];
      return selectNextPodcastEpisode(
        completed: completed,
        inboxEpisodes: inbox,
        isPlayed: (id) => epStates[id]?.played == true,
      );
    }
    if (completed.kind == MediaKind.audiobook) {
      final books = ref.read(audiobooksProvider).value ?? const <AlbumItem>[];
      AlbumItem? sameAuthor;
      AlbumItem? fallback;
      for (final b in books) {
        if (b.id == completed.id || b.id == completed.albumId) continue;
        if (b.artist.toLowerCase() == completed.artist.toLowerCase() &&
            sameAuthor == null) {
          sameAuthor = b;
        }
        fallback ??= b;
      }
      final pick = sameAuthor ?? fallback;
      if (pick == null) return null;
      return AudioTrack(
        id: pick.id,
        title: pick.title,
        artist: pick.artist,
        album: pick.title,
        albumId: pick.id,
        artistId: pick.artistId,
        artworkUrl: pick.artworkUrl,
        duration: pick.duration,
        kind: MediaKind.audiobook,
        resumePosition: pick.resumePosition,
      );
    }
    return null;
  }

  void _showPlayerToast(
    String text, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    _playerToastTimer?.cancel();
    setState(() {
      _playerToastText = text;
      _playerToastActionLabel = actionLabel;
      _playerToastAction = onAction;
    });
    _playerToastTimer = Timer(const Duration(seconds: 3), _dismissPlayerToast);
  }

  void _dismissPlayerToast() {
    _playerToastTimer?.cancel();
    if (!mounted || _playerToastText == null) return;
    setState(() {
      _playerToastText = null;
      _playerToastActionLabel = null;
      _playerToastAction = null;
    });
  }

  void _expand() {
    widget.controller.animateTo(
      1.0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _collapse() {
    if (_drawerCtrl.value > 0) {
      _drawerCtrl.animateTo(
        0.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      );
    }
    widget.controller.animateTo(
      0.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _onDragUpdate(DragUpdateDetails details, double maxTravel) {
    if (maxTravel <= 0) return;
    final delta = -details.primaryDelta! / maxTravel;
    widget.controller.value = (widget.controller.value + delta).clamp(0.0, 1.0);
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -450) {
      _expand();
    } else if (velocity > 450) {
      _collapse();
    } else if (widget.controller.value > 0.35) {
      _expand();
    } else {
      _collapse();
    }
  }

  void _onDragCancel() {
    if (widget.controller.value > 0.5) {
      _expand();
    } else {
      _collapse();
    }
  }

  void _navigateToAlbum(AudioTrack track) {
    final albumTitle = (track.album ?? '').trim();
    if (albumTitle.isEmpty && (track.albumId == null || track.albumId!.isEmpty)) {
      return;
    }
    _collapse();
    final ownedAlbums = ref.read(albumsProvider).value ?? const <AlbumItem>[];
    final ownedMatch = ownedAlbums.cast<AlbumItem?>().firstWhere(
          (a) =>
              (track.albumId != null && a!.id == track.albumId) ||
              (albumTitle.isNotEmpty &&
                  a!.title.toLowerCase() == albumTitle.toLowerCase()),
          orElse: () => null,
        );
    widget.onOpenAlbum(
      ownedMatch ??
          AlbumItem(
            id: (track.albumId != null && track.albumId!.isNotEmpty)
                ? track.albumId!
                : 'unowned_album:${track.id}',
            title: albumTitle.isNotEmpty ? albumTitle : track.title,
            artist: track.artist,
            artistId: track.artistId,
            artworkUrl: track.artworkUrl,
            kind: track.kind,
            source: track.source,
          ),
    );
  }

  void _navigateToArtist(AudioTrack track) {
    final artistName = track.artist.split(',').first.trim();
    if (artistName.isEmpty) return;
    _collapse();
    final ownedArtists =
        ref.read(artistsProvider).value ?? const <ArtistItem>[];
    final ownedMatch = ownedArtists.cast<ArtistItem?>().firstWhere(
          (a) => a!.name.toLowerCase() == artistName.toLowerCase(),
          orElse: () => null,
        );
    widget.onOpenArtist(
      ownedMatch ??
          ArtistItem(
            id: (track.artistId != null && track.artistId!.isNotEmpty)
                ? track.artistId!
                : 'unowned_artist_name:$artistName',
            name: artistName,
            source: (track.artistId != null &&
                    track.artistId!.isNotEmpty &&
                    !track.isUnowned)
                ? track.source
                : MediaSource.discovery,
          ),
    );
  }

  void _navigateToBook(AudioTrack track) {
    final targetId = (track.albumId != null && track.albumId!.isNotEmpty)
        ? track.albumId!
        : track.id;
    _collapse();
    final ownedBooks =
        ref.read(audiobooksProvider).value ?? const <AlbumItem>[];
    final match = ownedBooks.cast<AlbumItem?>().firstWhere(
          (b) =>
              b!.id == targetId ||
              (track.album != null &&
                  track.album!.isNotEmpty &&
                  b.title.toLowerCase() == track.album!.toLowerCase()),
          orElse: () => null,
        );
    widget.onOpenAlbum(
      match ??
          AlbumItem(
            id: targetId,
            title: (track.album != null && track.album!.isNotEmpty)
                ? track.album!
                : track.title,
            artist: track.artist,
            artistId: track.artistId,
            artworkUrl: track.artworkUrl,
            kind: MediaKind.audiobook,
            source: track.source,
            duration: track.duration,
            resumePosition: track.resumePosition,
          ),
    );
  }

  void _navigateToAuthor(AudioTrack track) {
    final authorName = track.artist.trim();
    if (authorName.isEmpty) return;
    _collapse();
    widget.onOpenAuthor(authorName, track.artistId);
  }

  void _navigateToPodcast(BuildContext context, AudioTrack track) {
    final shows = ref.read(podcastsProvider);
    final match = shows.cast<PodcastShow?>().firstWhere(
          (s) => s!.title.toLowerCase() == track.artist.toLowerCase(),
          orElse: () => null,
        );
    if (match == null) return;
    _collapse();
    widget.onOpenPodcastShow(match);
  }

  @override
  Widget build(BuildContext context) {
    // Watch only structural playback fields; position ticks live inside _MiniPlayerProgressBar & _FullPlayerSeekBar.
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    if (track == null) return const SizedBox.shrink();
    ref.watch(
      playbackProvider.select(
        (s) => (
          s.queue,
          s.currentIndex,
          s.isPlaying,
          s.isBuffering,
          s.speed,
          s.shuffleEnabled,
          s.repeatMode,
          s.sleepTimerEndsAt,
          s.sleepAtEndOfTrack,
        ),
      ),
    );
    final playback = ref.read(playbackProvider);
    final qKey = playback.queue.isEmpty
        ? 'empty'
        : '${Object.hashAll(playback.queue.map((t) => t.id))}_${playback.queue.length}';

    final handler = ref.read(audioHandlerProvider);
    final artScheme = ref.watch(albumArtSchemeProvider(track.artworkUrl)).value;
    final themeScheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final accent = artScheme?.primary ?? themeScheme.primary;
    final fg = themeScheme.onSurface;
    final fgMuted = themeScheme.onSurfaceVariant;

    final solidBase = themeScheme.surface;
    final miniSolid = themeScheme.surfaceContainerLow;
    final liquidGlass = ref.watch(
      settingsProvider.select((s) => s.liquidGlassUi),
    );
    final tintAlpha = isLight ? 0.25 : 0.62;
    final fullTop = Color.alphaBlend(
      (artScheme?.primaryContainer ?? themeScheme.primaryContainer)
          .withValues(alpha: tintAlpha),
      solidBase,
    );
    final fullMid = Color.alphaBlend(
      (artScheme?.surfaceContainerLow ?? themeScheme.surfaceContainerLow)
          .withValues(alpha: isLight ? 0.45 : 0.85),
      solidBase,
    );

    final size = MediaQuery.sizeOf(context);
    final screenHeight = size.height;
    final screenWidth = size.width;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final layout = AdaptiveLayout.of(context);
    final isLandscape = layout.isLandscape;
    if (isLandscape && _drawerCtrl.value > 0.0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _drawerCtrl.value > 0.0) {
          _drawerCtrl.value = 0.0;
        }
      });
    }
    final hasBottomNav = widget.bottomNavHeight > 0;
    final collapsedInset = hasBottomNav ? 0.0 : bottomInset;
    final effectiveMinHeight = widget.minHeight + collapsedInset;
    final maxTravel =
        (screenHeight - effectiveMinHeight - widget.bottomNavHeight -
                (hasBottomNav ? bottomInset : 0.0))
            .clamp(1.0, double.infinity);

    // Extra-large YTM-proportioned album art centered vertically between top bar and title row
    final topBarBottom = topInset + 42.0;
    final controlsTop = screenHeight - bottomInset - 286.0;
    final availableArtHeight = (controlsTop - topBarBottom).clamp(120.0, 920.0);
    final maxArtSize = (availableArtHeight - 16).clamp(80.0, 820.0);
    final fullArtSize = (screenWidth - 20).clamp(80.0, maxArtSize);
    final fullArtLeft = (screenWidth - fullArtSize) / 2;
    final fullArtTop =
        topBarBottom + math.max(8.0, (availableArtHeight - fullArtSize) * 0.5);

    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, _drawerCtrl]),
      builder: (context, _) {
        final t = widget.controller.value;
        final d = _drawerCtrl.value;
        final showLandscapeTwoPane = isLandscape;
        final currentHeight = lerpDouble(effectiveMinHeight, screenHeight, t)!;
        final bottomOffset = hasBottomNav
            ? lerpDouble(widget.bottomNavHeight + bottomInset, 0, t)!
            : 0.0;

        final topColor = Color.lerp(miniSolid, fullTop, t)!;
        final midColor = Color.lerp(miniSolid, fullMid, t)!;
        final botColor = Color.lerp(miniSolid, solidBase, t)!;

        final miniArtSize = widget.minHeight <= 58.0 ? 40.0 : 50.0;
        const miniArtLeft = 12.0;
        final miniArtTop =
            ((widget.minHeight - 2.5 - miniArtSize) / 2).clamp(2.0, 20.0);

        final collapsedDrawerH = bottomInset + 72.0;
        final fullDrawerH = (screenHeight - topInset - 64.0)
            .clamp(collapsedDrawerH + 140.0, screenHeight);
        final midArtW = screenWidth;
        final midArtH =
            _portraitMidArtHeight(screenWidth, screenHeight, layout);
        final midDrawerH = (screenHeight - midArtH).clamp(
          collapsedDrawerH + 120.0,
          math.max(collapsedDrawerH + 120.0, fullDrawerH - 80.0),
        );

        final midProgress = (d / kDrawerMidStop).clamp(0.0, 1.0);
        final fullProgress =
            ((d - kDrawerMidStop) / (1.0 - kDrawerMidStop)).clamp(0.0, 1.0);

        final midArtWidth = lerpDouble(fullArtSize, midArtW, midProgress)!;
        final midArtHeight = lerpDouble(fullArtSize, midArtH, midProgress)!;
        final midArtLeft = lerpDouble(fullArtLeft, 0.0, midProgress)!;
        final midArtTop = lerpDouble(fullArtTop, 0.0, midProgress)!;
        final midArtRadius = lerpDouble(14.0, 0.0, midProgress)!;

        const topMiniArtSize = 46.0;
        const topMiniArtLeft = 12.0;
        final topMiniArtTop = topInset + 9.0;
        const topMiniArtRadius = 4.0;

        final drawerArtW =
            lerpDouble(midArtWidth, topMiniArtSize, fullProgress)!;
        final drawerArtH =
            lerpDouble(midArtHeight, topMiniArtSize, fullProgress)!;
        final drawerArtLeft =
            lerpDouble(midArtLeft, topMiniArtLeft, fullProgress)!;
        final drawerArtTop =
            lerpDouble(midArtTop, topMiniArtTop, fullProgress)!;
        final drawerArtRadius =
            lerpDouble(midArtRadius, topMiniArtRadius, fullProgress)!;

        final artW = lerpDouble(miniArtSize, drawerArtW, t)!;
        final artH = lerpDouble(miniArtSize, drawerArtH, t)!;
        final artLeft = lerpDouble(miniArtLeft, drawerArtLeft, t)!;
        final artTop = lerpDouble(miniArtTop, drawerArtTop, t)!;
        final artRadius = lerpDouble(4.0, drawerArtRadius, t)!;
        final miniUsesPager =
            t <= 0.001 && !track.kind.isLongForm && playback.queue.length > 1;
        final useFullPager = !isLandscape &&
            !miniUsesPager &&
            !track.kind.isLongForm &&
            t >= 0.99 &&
            d < 0.995 &&
            playback.queue.length > 1;
        final showMorphArt = !miniUsesPager &&
            !useFullPager &&
            (isLandscape ? (t > 0.001 && t < 0.98) : (t < 0.99 || d < 0.995));

        // Faster dim for non-cover full-player UI when minimizing
        final fullUiOpacity = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
        final miniUiOpacity = (1.0 - (t / 0.25)).clamp(0.0, 1.0);

        // Always keep outer vertical drag handlers attached so a drag never drops mid-gesture
        final glassCollapse =
            liquidGlass ? (1.0 - (t / 0.15).clamp(0.0, 1.0)) : 0.0;
        final glassRadius = 20.0 * glassCollapse;
        final glassHPad = 12.0 * glassCollapse;
        final glassBottomGap = 8.0 * glassCollapse;
        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              glassHPad,
              0,
              glassHPad,
              bottomOffset + glassBottomGap,
            ),
            child: SizedBox(
              height: currentHeight,
              width: double.infinity,
              child: GestureDetector(
                onVerticalDragStart: (details) {
                  final screenHeight = MediaQuery.sizeOf(context).height;
                  final bottomGuard =
                      math.max(MediaQuery.paddingOf(context).bottom, 24.0) +
                          20.0;
                  if (_drawerCtrl.value < 0.05 &&
                      details.globalPosition.dy >= screenHeight - bottomGuard) {
                    _ignoreDrawerDrag = true;
                    _dragMode = _VerticalDragMode.none;
                    return;
                  }
                  _ignoreDrawerDrag = false;
                  if (isLandscape) {
                    _dragMode = _VerticalDragMode.sheet;
                  } else if (widget.controller.value < 0.99) {
                    _dragMode = _VerticalDragMode.sheet;
                  } else if (_drawerCtrl.value > 0.01) {
                    _dragMode = _VerticalDragMode.drawer;
                  } else {
                    _dragMode = _VerticalDragMode.none;
                  }
                },
                onVerticalDragUpdate: (details) {
                  if (_ignoreDrawerDrag) return;
                  final dy = details.primaryDelta ?? 0.0;
                  if (_dragMode == _VerticalDragMode.none) {
                    if (dy < 0) {
                      _dragMode = _VerticalDragMode.drawer;
                      final defaultTab = track.kind.isLongForm
                          ? _PlayerPanel.chapters
                          : _PlayerPanel.queue;
                      if (_activeTab != defaultTab) {
                        setState(() => _activeTab = defaultTab);
                      }
                    } else if (dy > 0) {
                      _dragMode = _VerticalDragMode.sheet;
                    } else {
                      return;
                    }
                  }
                  if (_dragMode == _VerticalDragMode.drawer) {
                    final segTravel = _drawerCtrl.value <= kDrawerMidStop
                        ? ((midDrawerH - collapsedDrawerH) / kDrawerMidStop)
                            .clamp(1.0, double.infinity)
                        : ((fullDrawerH - midDrawerH) / (1.0 - kDrawerMidStop))
                            .clamp(1.0, double.infinity);
                    _onDrawerDragUpdate(details, segTravel);
                  } else if (_dragMode == _VerticalDragMode.sheet) {
                    _onDragUpdate(details, maxTravel);
                  }
                },
                onVerticalDragEnd: (details) {
                  if (_ignoreDrawerDrag) {
                    _ignoreDrawerDrag = false;
                    return;
                  }
                  if (_dragMode == _VerticalDragMode.drawer) {
                    _onDrawerDragEnd(details);
                  } else if (_dragMode == _VerticalDragMode.sheet) {
                    _onDragEnd(details);
                  }
                  _dragMode = _VerticalDragMode.none;
                },
                onVerticalDragCancel: () {
                  if (_ignoreDrawerDrag) {
                    _ignoreDrawerDrag = false;
                    return;
                  }
                  if (_dragMode == _VerticalDragMode.drawer) {
                    _onDrawerDragCancel();
                  } else if (_dragMode == _VerticalDragMode.sheet) {
                    _onDragCancel();
                  }
                  _dragMode = _VerticalDragMode.none;
                },
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(glassRadius),
                    boxShadow: (liquidGlass && glassCollapse > 0.02)
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: 0.26 * glassCollapse,
                              ),
                              blurRadius: 18 * glassCollapse,
                              offset: Offset(0, 5 * glassCollapse),
                            ),
                          ]
                        : null,
                  ),
                  child: Material(
                    color: (t < 0.15 && liquidGlass)
                        ? Colors.transparent
                        : solidBase,
                    borderRadius: BorderRadius.circular(glassRadius),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(glassRadius),
                      child: BackdropFilter(
                        enabled: t < 0.15 && liquidGlass,
                        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(glassRadius),
                            border: (liquidGlass && glassCollapse > 0.02)
                                ? Border.all(
                                    color: Colors.white.withValues(
                                      alpha: 0.15 * glassCollapse,
                                    ),
                                    width: 0.9,
                                  )
                                : null,
                            gradient: t < 0.02
                                ? null
                                : LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [topColor, midColor, botColor],
                                  ),
                            color: t < 0.02
                                ? (liquidGlass
                                    ? miniSolid.withValues(alpha: 0.60)
                                    : miniSolid)
                                : null,
                          ),
                          child: Stack(
                        children: [
                          if (t < 0.05 && !liquidGlass)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: 1,
                            child: ColoredBox(
                              color: fg.withValues(alpha: 0.09),
                            ),
                          ),
                        // Mini-player UI (appears cleanly near the bottom)
                        if (miniUiOpacity > 0.01)
                          Opacity(
                            opacity: miniUiOpacity,
                            child: _buildMiniPlayer(
                              context,
                              playback,
                              track,
                              accent,
                              fg,
                              fgMuted,
                              miniUsesPager,
                              artSize: miniArtSize,
                              bottomInset: collapsedInset,
                            ),
                          ),

                        // Native PageView 1:1 horizontal swipe in Closed & Mid phases;
                        // stays mounted through Mid -> Full shrink so drags never drop!
                        if (useFullPager)
                          Positioned(
                            left: d <= 0.52 ? 0 : drawerArtLeft,
                            right: d <= 0.52 ? 0 : null,
                            width: d <= 0.52 ? null : drawerArtW,
                            top: drawerArtTop,
                            height: drawerArtH,
                            child: _SyncedQueuePager(
                              key: ValueKey('pv_$qKey'),
                              currentIndex: playback.currentIndex,
                              currentTrackId: playback.currentTrack?.id,
                              itemCount: playback.queue.length,
                              physics: d > 0.52
                                  ? const NeverScrollableScrollPhysics()
                                  : null,
                              onUserPageSettled: handler.jumpToQueueIndex,
                              itemBuilder: (context, idx) {
                                final qTrack = playback.queue[idx];
                                final isUnowned = qTrack.isUnowned;
                                return KeyedSubtree(
                                  key: ValueKey('full_${qTrack.id}_$idx'),
                                  child: Center(
                                    child: SizedBox(
                                      width: drawerArtW,
                                      height: drawerArtH,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            drawerArtRadius,
                                          ),
                                          boxShadow: midProgress < 0.95
                                              ? [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withValues(
                                                      alpha: 0.35 *
                                                          (1.0 - midProgress),
                                                    ),
                                                    blurRadius: 28 *
                                                        (1.0 - midProgress),
                                                    offset: Offset(
                                                      0,
                                                      14 * (1.0 - midProgress),
                                                    ),
                                                  ),
                                                ]
                                              : null,
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            drawerArtRadius,
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.cover,
                                            child: GrayscaleIf(
                                              enabled: isUnowned,
                                              child: ArtworkImage(
                                                key: ValueKey(
                                                  'pv_art_${qTrack.id}',
                                                ),
                                                url: highResArtworkUrl(
                                                  qTrack.artworkUrl,
                                                ),
                                                size: math.max(
                                                  drawerArtW,
                                                  drawerArtH,
                                                ),
                                                radius: 0,
                                                kind: qTrack.kind,
                                                fadeInDuration: Duration.zero,
                                                cacheWidth: 1024,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        else if (showMorphArt)
                          Positioned(
                            left: isLandscape
                                ? lerpDouble(
                                    miniArtLeft,
                                    (screenWidth * 0.48 -
                                            math.min(
                                              screenWidth * 0.48,
                                              screenHeight,
                                            )) /
                                        2,
                                    t,
                                  )!
                                : artLeft,
                            top: isLandscape
                                ? lerpDouble(miniArtTop, 0.0, t)!
                                : artTop,
                            width: isLandscape
                                ? lerpDouble(
                                    miniArtSize,
                                    math.min(
                                      screenWidth * 0.48,
                                      screenHeight,
                                    ),
                                    t,
                                  )!
                                : artW,
                            height: isLandscape
                                ? lerpDouble(
                                    miniArtSize,
                                    math.min(
                                      screenWidth * 0.48,
                                      screenHeight,
                                    ),
                                    t,
                                  )!
                                : artH,
                            child: IgnorePointer(
                              ignoring: t > 0.5 && d > 0.52,
                              child: Opacity(
                                opacity: 1.0,
                                child: isLandscape
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          lerpDouble(4.0, 0.0, t)!,
                                        ),
                                        child: GrayscaleIf(
                                          enabled: track.isUnowned,
                                          child: ArtworkImage(
                                            key: ValueKey(
                                              'land_morph_${track.id}',
                                            ),
                                            url: highResArtworkUrl(
                                              track.artworkUrl,
                                            ),
                                            size: lerpDouble(
                                              miniArtSize,
                                              math.min(
                                                screenWidth * 0.48,
                                                screenHeight,
                                              ),
                                              t,
                                            )!,
                                            radius: 0,
                                            kind: track.kind,
                                            fadeInDuration: Duration.zero,
                                            cacheWidth: 1024,
                                          ),
                                        ),
                                      )
                                    : _SpokenWordSwipeWrapper(
                                        enabled:
                                            t > 0.9 && track.kind.isLongForm,
                                        accent: accent,
                                        fg: fg,
                                        onBack10: () =>
                                            _backTenSeconds(handler),
                                        onForward30: () =>
                                            _forwardThirtySeconds(handler),
                                        child: GestureDetector(
                                          onTap: t < 0.5 ? _expand : null,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              DecoratedBox(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    artRadius,
                                                  ),
                                                  boxShadow: t > 0.25 &&
                                                          midProgress < 0.95
                                                      ? [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withValues(
                                                              alpha: 0.35 *
                                                                  t *
                                                                  (1.0 -
                                                                      midProgress),
                                                            ),
                                                            blurRadius: 28 *
                                                                t *
                                                                (1.0 -
                                                                    midProgress),
                                                            offset: Offset(
                                                              0,
                                                              14 *
                                                                  t *
                                                                  (1.0 -
                                                                      midProgress),
                                                            ),
                                                          ),
                                                        ]
                                                      : null,
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    artRadius,
                                                  ),
                                                  child: FittedBox(
                                                    fit: BoxFit.cover,
                                                    child: GrayscaleIf(
                                                      enabled: track.isUnowned,
                                                      child: ArtworkImage(
                                                        key: ValueKey(
                                                          'morph_${track.id}',
                                                        ),
                                                        url: highResArtworkUrl(
                                                          track.artworkUrl,
                                                        ),
                                                        size: math.max(
                                                          artW,
                                                          artH,
                                                        ),
                                                        radius: 0,
                                                        kind: track.kind,
                                                        fadeInDuration:
                                                            Duration.zero,
                                                        cacheWidth: 1024,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              if (t > 0.85 &&
                                                  track.kind.isLongForm &&
                                                  playback.completedLongFormTrack
                                                          ?.id ==
                                                      track.id)
                                                _buildSuggestedNextOverlay(
                                                  context,
                                                  track,
                                                  artRadius,
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          ),

                        // Full-screen player UI (renders above Mid-phase edge-to-edge cover art)
                        if (fullUiOpacity > 0.01)
                          Opacity(
                            opacity: fullUiOpacity,
                            child: showLandscapeTwoPane
                                ? _buildLandscapeExpandedPlayer(
                                    context,
                                    playback,
                                    track,
                                    accent,
                                    fg,
                                    fgMuted,
                                    layout,
                                    topColor: topColor,
                                    midColor: midColor,
                                    botColor: botColor,
                                    solidBase: solidBase,
                                    isLight: isLight,
                                    showArt: t >= 0.98,
                                  )
                                : _buildFullPlayer(
                                    context,
                                    playback,
                                    track,
                                    accent,
                                    fg,
                                    fgMuted,
                                    solidBase,
                                    artScheme?.surfaceContainerHigh ??
                                        themeScheme.surfaceContainerHigh,
                                    isLight,
                                    fullArtSize,
                                    maxTravel,
                                  ),
                          ),
                      ],
                    ),
                  ),
                  ),
                  ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _backTenSeconds(AppAudioHandler handler) {
    _skipSpokenWord(handler, const Duration(seconds: -10));
  }

  void _forwardThirtySeconds(AppAudioHandler handler) {
    _skipSpokenWord(handler, const Duration(seconds: 30));
  }

  void _skipSpokenWord(AppAudioHandler handler, Duration delta) {
    final target = handler.currentPosition + delta;
    final duration = handler.snapshot.duration;
    final clamped = target.isNegative
        ? Duration.zero
        : (duration > Duration.zero && target > duration ? duration : target);
    unawaited(handler.seek(clamped));
  }

  Widget _buildCompactPlayerBar({
    required BuildContext context,
    required PlaybackSnapshot playback,
    required AudioTrack track,
    required Color accent,
    required Color fg,
    required Color fgMuted,
    required bool usePager,
    required bool showLeadingArtWhenNotPager,
    required double artSize,
    required VoidCallback onTap,
    required String pagerKeyPrefix,
  }) {
    final handler = ref.read(audioHandlerProvider);

    Widget buildMeta(AudioTrack t) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                height: 1.15,
                color: fg,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              t.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.15,
                color: fgMuted,
              ),
            ),
          ],
        );

    return _SpokenWordSwipeWrapper(
      enabled: track.kind.isLongForm,
      accent: accent,
      fg: fg,
      compact: true,
      onBack10: () => _backTenSeconds(handler),
      onForward30: () => _forwardThirtySeconds(handler),
      child: InkWell(
        onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Row(
          children: [
            Expanded(
              child: usePager
                  ? _SyncedQueuePager(
                      key: ValueKey(
                        '${pagerKeyPrefix}_${Object.hashAll(playback.queue.map((t) => t.id))}_${playback.queue.length}',
                      ),
                      currentIndex: playback.currentIndex,
                      currentTrackId: playback.currentTrack?.id,
                      itemCount: playback.queue.length,
                      onUserPageSettled: handler.jumpToQueueIndex,
                      itemBuilder: (context, idx) {
                              final qTrack = playback.queue[idx];
                              return KeyedSubtree(
                                key: ValueKey('mini_${qTrack.id}_$idx'),
                                child: Padding(
                                padding: const EdgeInsets.only(left: 12),
                                child: Row(
                                  children: [
                                    GrayscaleIf(
                                      enabled: qTrack.isUnowned,
                                      child: ArtworkImage(
                                        url: highResArtworkUrl(
                                          qTrack.artworkUrl,
                                        ),
                                        size: artSize,
                                        radius: 4,
                                        kind: qTrack.kind,
                                        fadeInDuration: Duration.zero,
                                        cacheWidth: 1024,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(child: buildMeta(qTrack)),
                                  ],
                                ),
                                ),
                              );
                      },
                    )
                  : Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Row(
                        children: [
                          if (showLeadingArtWhenNotPager)
                            GrayscaleIf(
                              enabled: track.isUnowned,
                              child: ArtworkImage(
                                url: highResArtworkUrl(track.artworkUrl),
                                size: artSize,
                                radius: 4,
                                kind: track.kind,
                                fadeInDuration: Duration.zero,
                                cacheWidth: 1024,
                              ),
                            )
                          else
                            SizedBox(width: artSize),
                          const SizedBox(width: 10),
                          Expanded(child: buildMeta(track)),
                        ],
                      ),
                    ),
            ),
            if (track.kind.isLongForm)
              IconButton(
                constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.replay_10_rounded,
                  size: 26,
                  color: fg,
                ),
                tooltip: 'Back 10 seconds',
                onPressed: () => _backTenSeconds(handler),
              )
            else
              IconButton(
                constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
                padding: EdgeInsets.zero,
                icon: Icon(
                  track.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 23,
                  color: track.isFavorite ? accent : fg,
                ),
                tooltip: 'Favorite',
                onPressed: () async {
                  final wasFav = track.isFavorite;
                  await handler.toggleCurrentTrackFavorite();
                  ref.read(favoritesProvider.notifier).toggleOptimistic(
                        track.copyWith(isFavorite: !wasFav),
                      );
                },
              ),
            if (playback.isBuffering)
              const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              IconButton(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
                icon: Icon(
                  playback.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 30,
                  color: fg,
                ),
                tooltip: playback.isPlaying ? 'Pause' : 'Play',
                onPressed: playback.isPlaying ? handler.pause : handler.play,
              ),
            IconButton(
              constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
              padding: EdgeInsets.zero,
              icon: Icon(
                track.kind.isLongForm
                    ? Icons.forward_30_rounded
                    : Icons.skip_next_rounded,
                size: 26,
                color: fg,
              ),
              tooltip: track.kind.isLongForm
                  ? 'Forward 30 seconds'
                  : 'Next track',
              onPressed: track.kind.isLongForm
                  ? () => _forwardThirtySeconds(handler)
                  : handler.skipToNext,
            ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildMiniPlayer(
    BuildContext context,
    PlaybackSnapshot playback,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted,
    bool usePager, {
    double artSize = 50,
    double bottomInset = 0,
  }) {
    return Column(
      children: [
        Expanded(
          child: _buildCompactPlayerBar(
            context: context,
            playback: playback,
            track: track,
            accent: accent,
            fg: fg,
            fgMuted: fgMuted,
            usePager: usePager,
            showLeadingArtWhenNotPager: false,
            artSize: artSize,
            onTap: _expand,
            pagerKeyPrefix: 'mini_pv',
          ),
        ),
        MiniPlayerProgressBar(fg: fg, accent: accent),
        if (bottomInset > 0) SizedBox(height: bottomInset),
      ],
    );
  }

  Widget _buildPlayerTopBarRow(
    BuildContext context,
    AudioTrack track,
    Color accent,
    Color fg, {
    bool compact = false,
  }) {
    final isDownloaded = ref.watch(
      downloadsProvider.select((s) => s.isDownloaded(track.id)),
    );
    final dlProgress = ref.watch(
      downloadProgressProvider.select((m) => m[track.id]),
    );
    final query = '${track.title.replaceAll(' (Preview)', '')} ${track.artist}';
    final btnConstraints = compact
        ? const BoxConstraints(minWidth: 34, minHeight: 34)
        : null;
    final btnPadding = compact ? EdgeInsets.zero : null;
    final btnDensity = compact ? VisualDensity.compact : null;
    return Row(
      children: [
        IconButton(
          constraints: btnConstraints,
          padding: btnPadding,
          visualDensity: btnDensity,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: compact ? 26 : 30,
            color: fg,
          ),
          tooltip: 'Minimize',
          onPressed: _collapse,
        ),
        const Spacer(),
        if (track.isUnowned) ...[
          Builder(
            builder: (context) {
              ref.watch(mediaRequestsProvider);
              final isRequested = ref
                      .read(mediaRequestsProvider.notifier)
                      .findMatch(
                        externalId: track.id,
                        title: track.title,
                        artist: track.artist,
                      ) !=
                  null;
              final style = FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
              );
              void onTap() => unawaited(
                    toggleMediaRequest(
                      context,
                      ref,
                      title: track.title,
                      artist: track.artist,
                      album: track.album,
                      kind: track.kind.name,
                      externalId: track.id,
                    ),
                  );
              if (isRequested) {
                return FilledButton.tonalIcon(
                  onPressed: onTap,
                  icon: const Icon(
                    Icons.check_circle_rounded,
                    size: 17,
                  ),
                  label: const Text(
                    'Requested',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: style,
                );
              }
              return FilledButton.icon(
                onPressed: onTap,
                icon: const Icon(
                  Icons.add_circle_outline_rounded,
                  size: 17,
                ),
                label: const Text(
                  'Request',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: style,
              );
            },
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            onPressed: () => showOpenInAnotherAppSheet(
              context,
              query,
              kind: track.kind,
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 17),
            label: const Text(
              'Open',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ] else ...[
          IconButton(
            constraints: btnConstraints,
            padding: btnPadding,
            visualDensity: btnDensity,
            icon: dlProgress != null
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          value: dlProgress,
                          strokeWidth: 2,
                          color: accent,
                        ),
                      ),
                      Icon(
                        Icons.close_rounded,
                        size: 12,
                        color: accent,
                      ),
                    ],
                  )
                : Icon(
                    downloadIconFor(
                      isDownloaded: isDownloaded,
                      isSmart: ref.watch(
                        downloadsProvider.select(
                          (s) => s.items[track.id]?.isSmart ?? false,
                        ),
                      ),
                    ),
                    color: isDownloaded
                        ? (ref.watch(
                            downloadsProvider.select(
                              (s) => s.items[track.id]?.isSmart ?? false,
                            ),
                          )
                            ? fg.withValues(alpha: 0.78)
                            : accent)
                        : fg,
                  ),
            style: isDownloaded
                ? IconButton.styleFrom(
                    backgroundColor: accent.withValues(alpha: 0.18),
                  )
                : null,
            tooltip: downloadTooltipFor(
              isDownloaded: isDownloaded,
              isSmart: ref.watch(
                downloadsProvider.select(
                  (s) => s.items[track.id]?.isSmart ?? false,
                ),
              ),
              isDownloading: dlProgress != null,
            ),
            onPressed: () => handleTrackDownloadTap(context, ref, track),
          ),
          SizedBox(width: compact ? 2 : 4),
          IconButton(
            constraints: btnConstraints,
            padding: btnPadding,
            visualDensity: btnDensity,
            icon: Icon(Icons.open_in_new_rounded, color: fg),
            tooltip: 'Open in another app',
            onPressed: () => showOpenInAnotherAppSheet(
              context,
              query,
              kind: track.kind,
            ),
          ),
        ],
        SizedBox(width: compact ? 2 : 4),
        IconButton(
          constraints: btnConstraints,
          padding: btnPadding,
          visualDensity: btnDensity,
          icon: Icon(
            ref.watch(castStateProvider).isConnected
                ? Icons.cast_connected_rounded
                : Icons.cast_rounded,
            color: ref.watch(castStateProvider).isConnected ? accent : fg,
          ),
          tooltip: 'Cast',
          onPressed: () => showCastPickerSheet(context, ref),
        ),
      ],
    );
  }

  Widget _buildTrackMetadataBlock(
    BuildContext context,
    AppAudioHandler handler,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted, {
    bool compact = false,
  }) {
    final disliked = ref.watch(dislikedTracksProvider).contains(track.id);
    final titleSize = compact ? 17.0 : 20.0;
    final subSize = compact ? 13.0 : 14.0;
    final iconSize = compact ? 21.0 : 24.0;
    final btnMin = compact ? 36.0 : 40.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: _playerToastText == null
              ? const SizedBox.shrink()
              : Padding(
                  key: ValueKey(_playerToastText),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHigh
                        .withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(12),
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _playerToastText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fg,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (_playerToastActionLabel != null &&
                              _playerToastAction != null)
                            TextButton(
                              onPressed: _playerToastAction,
                              style: TextButton.styleFrom(
                                foregroundColor: accent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                minimumSize: const Size(0, 30),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                _playerToastActionLabel!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        if (track.kind == MediaKind.music) ...[
          Row(
            children: [
              Expanded(
                child: MarqueeText(
                  track.title,
                  style: TextStyle(
                    fontSize: titleSize,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (!track.isUnowned)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: BoxConstraints(
                    minWidth: btnMin,
                    minHeight: btnMin,
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: iconSize,
                  icon: Icon(Icons.playlist_add_rounded, color: fgMuted),
                  tooltip: 'Add to playlist',
                  onPressed: () => showAddToPlaylistSheet(context, ref, track),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: BoxConstraints(
                  minWidth: btnMin,
                  minHeight: btnMin,
                ),
                padding: EdgeInsets.zero,
                iconSize: iconSize,
                icon: Icon(
                  disliked
                      ? Icons.thumb_down_rounded
                      : Icons.thumb_down_outlined,
                  color: disliked ? accent : fgMuted,
                ),
                tooltip: 'Dislike (exclude from auto-mixes)',
                onPressed: () async {
                  await ref
                      .read(dislikedTracksProvider.notifier)
                      .toggle(track.id);
                  unawaited(
                    ref
                        .read(excludedRecommendationsProvider.notifier)
                        .toggle(track.id, exclude: !disliked),
                  );
                  if (mounted) {
                    _showPlayerToast(
                      !disliked
                          ? 'Excluded from auto-mixes'
                          : 'Removed dislike',
                      actionLabel: !disliked ? 'Dislikes' : null,
                      onAction: !disliked
                          ? () {
                              _dismissPlayerToast();
                              _collapse();
                              Navigator.of(
                                context,
                                rootNavigator: true,
                              ).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const DislikesScreen(),
                                ),
                              );
                            }
                          : null,
                    );
                  }
                },
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: BoxConstraints(
                  minWidth: btnMin,
                  minHeight: btnMin,
                ),
                padding: EdgeInsets.zero,
                iconSize: iconSize,
                icon: Icon(
                  track.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: track.isFavorite ? accent : fgMuted,
                ),
                tooltip: 'Favorite',
                onPressed: () async {
                  final wasFav = track.isFavorite;
                  await handler.toggleCurrentTrackFavorite();
                  ref.read(favoritesProvider.notifier).toggleOptimistic(
                        track.copyWith(isFavorite: !wasFav),
                      );
                  if (mounted) {
                    _showPlayerToast(
                      !wasFav
                          ? 'Added to Favorites'
                          : 'Removed from Favorites',
                      actionLabel: !wasFav ? 'View' : null,
                      onAction: !wasFav
                          ? () {
                              _dismissPlayerToast();
                              _collapse();
                              widget.onOpenFavorites();
                            }
                          : null,
                    );
                  }
                },
              ),
            ],
          ),
          SizedBox(height: compact ? 1 : 3),
          SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: track.artist.trim().isNotEmpty
                        ? () => _navigateToArtist(track)
                        : null,
                    child: Text(
                      track.artist,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: subSize,
                        color: fgMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (track.album != null && track.album!.isNotEmpty) ...[
                    Text(
                      ' • ',
                      style: TextStyle(
                        fontSize: subSize,
                        color: fgMuted,
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () => _navigateToAlbum(track),
                      child: Text(
                        track.album!,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: subSize,
                          color: fgMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ] else ...[
          ValueListenableBuilder<PodcastAdSegment?>(
            valueListenable: handler.activeManualSkipAdNotifier,
            builder: (context, manualAd, _) {
              return AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: manualAd == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Material(
                            color: Colors.amber.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: handler.skipActiveManualAd,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.amber.withValues(alpha: 0.7),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.fast_forward_rounded,
                                      size: 15,
                                      color: Color(0xFFFFCA28),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Skip Ad',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFFFCA28),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              );
            },
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: track.kind == MediaKind.audiobook
                          ? () => _navigateToBook(track)
                          : null,
                      child: Text(
                        track.title,
                        maxLines: compact ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: titleSize,
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 2 : 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: track.kind == MediaKind.podcast
                          ? () => _navigateToPodcast(context, track)
                          : (track.kind == MediaKind.audiobook
                              ? () => _navigateToAuthor(track)
                              : (track.albumId != null
                                  ? () => _navigateToAlbum(track)
                                  : null)),
                      child: Text(
                        track.kind == MediaKind.audiobook &&
                                track.album != null &&
                                track.album != track.title
                            ? '${track.album} • ${track.artist}'
                            : track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 13 : 15,
                          color: fgMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (track.kind == MediaKind.podcast)
                Builder(
                  builder: (context) {
                    final epState =
                        ref.watch(episodeStatesProvider).value?[track.id];
                    final inInboxList = ref.watch(
                      podcastInboxProvider.select(
                        (async) =>
                            async.value?.any((e) => e.id == track.id) ?? false,
                      ),
                    );
                    final inInbox = epState?.inboxState == 1 ||
                        ((epState?.inboxState ?? 0) != -1 && inInboxList);
                    return IconButton(
                      iconSize: compact ? 22 : 26,
                      constraints: BoxConstraints(
                        minWidth: compact ? 38 : 44,
                        minHeight: compact ? 38 : 44,
                      ),
                      style: inInbox
                          ? IconButton.styleFrom(
                              backgroundColor: accent.withValues(alpha: 0.18),
                            )
                          : null,
                      icon: Icon(
                        inInbox ? Icons.inbox_rounded : Icons.inbox_outlined,
                        color: inInbox ? accent : fgMuted,
                      ),
                      tooltip: inInbox ? 'Remove from Inbox' : 'Add to Inbox',
                      onPressed: () async {
                        await setPodcastEpisodeInInbox(
                          ref,
                          track.id,
                          !inInbox,
                        );
                      },
                    );
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildActivePanelWidget(
    BuildContext context,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    AudioTrack track,
    _PlayerPanel activeTab,
    Color accent,
    Color fg,
    Color fgMuted,
  ) {
    return switch (activeTab) {
      _PlayerPanel.details => TrackDetailsPanel(
          key: ValueKey('details_${track.id}'),
          track: track,
          fg: fg,
          fgMuted: fgMuted,
          accent: accent,
          onOpenArtist: track.artist.trim().isNotEmpty
              ? () => _navigateToArtist(track)
              : null,
          onOpenAlbum: (track.album != null && track.album!.isNotEmpty)
              ? () => _navigateToAlbum(track)
              : null,
        ),
      _PlayerPanel.queue => UpNextPanel(
          key: const ValueKey('queue_panel'),
          playback: playback,
          accent: accent,
          fg: fg,
          fgMuted: fgMuted,
        ),
      _PlayerPanel.lyrics => LyricsPanel(
          key: ValueKey('lyrics_${track.id}'),
          track: track,
          fg: fg,
          fgMuted: fgMuted,
        ),
      _PlayerPanel.info => Column(
          key: ValueKey('info_${track.id}'),
          children: [
            if (track.kind == MediaKind.podcast)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: fg,
                          side: BorderSide(
                            color: fgMuted.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 10,
                          ),
                        ),
                        icon: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                        ),
                        label: const Text(
                          'Analyze for Ads',
                          style: TextStyle(fontSize: 12),
                        ),
                        onPressed: () async {
                          final adSkip = ref.read(adSkipServiceProvider);
                          if (adSkip == null) return;
                          _showPlayerToast('Analyzing episode for ads...');
                          final svc = ref.read(podcastServiceProvider);
                          var extras = svc.extrasForEpisode(track.id);
                          if (extras == null) {
                            final show = ref
                                .read(podcastsProvider)
                                .cast<PodcastShow?>()
                                .firstWhere(
                                  (s) =>
                                      s!.title.toLowerCase() ==
                                      track.artist.toLowerCase(),
                                  orElse: () => null,
                                );
                            if (show != null) {
                              extras = await svc.fetchEpisodeExtras(
                                show,
                                track.id,
                              );
                            }
                          }
                          final cues = await svc.fetchTranscript(extras);
                          final localPath = ref
                              .read(downloadManagerProvider)
                              .getLocalPath(track.id);
                          final report = await adSkip.analyzeEpisodeDetailed(
                            track,
                            localFilePath: localPath,
                            cues: cues,
                            description: track.description,
                            forceImmediate: true,
                          );
                          if (!mounted) return;
                          _showPlayerToast(
                            report.shortSummary,
                            actionLabel: 'Details',
                            onAction: () {
                              if (!context.mounted) return;
                              showDialog<void>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Ad Analysis Diagnostics'),
                                  content: SingleChildScrollView(
                                    child: SelectableText(
                                      report.toDiagnosticText(),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        height: 1.4,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: accent,
                          side: BorderSide(
                            color: accent.withValues(alpha: 0.55),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 10,
                          ),
                        ),
                        icon: const Icon(
                          Icons.flag_rounded,
                          size: 16,
                        ),
                        label: const Text(
                          'Mark as Ad (-45s)',
                          style: TextStyle(fontSize: 12),
                        ),
                        onPressed: () async {
                          await handler.markRecentPodcastWindowAsAd();
                          if (!mounted) return;
                          _showPlayerToast('Marked last 45s as ad');
                        },
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: LongFormInfoPanel(
                track: track,
                fg: fg,
                fgMuted: fgMuted,
                accent: accent,
              ),
            ),
          ],
        ),
      _PlayerPanel.chapters => ChaptersTranscriptPanel(
          key: ValueKey('chapters_${track.id}'),
          track: track,
          fg: fg,
          fgMuted: fgMuted,
          accent: accent,
        ),
      _PlayerPanel.bookmarks => BookmarksPanel(
          key: ValueKey('marks_${track.id}'),
          track: track,
          accent: accent,
          fg: fg,
          fgMuted: fgMuted,
        ),
    };
  }

  Widget _buildLandscapeExpandedPlayer(
    BuildContext context,
    PlaybackSnapshot playback,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted,
    AdaptiveLayout layout, {
    required Color topColor,
    required Color midColor,
    required Color botColor,
    required Color solidBase,
    required bool isLight,
    bool showArt = true,
  }) {
    final handler = ref.read(audioHandlerProvider);
    final isLongForm = track.kind.isLongForm;
    final compact = layout.isShortLandscape;
    final topInset = MediaQuery.paddingOf(context).top;
    final activeTab = switch ((isLongForm, _activeTab)) {
      (true, _PlayerPanel.details || _PlayerPanel.queue || _PlayerPanel.lyrics) =>
        _PlayerPanel.chapters,
      (false, _PlayerPanel.info || _PlayerPanel.chapters || _PlayerPanel.bookmarks) =>
        _PlayerPanel.queue,
      _ => _activeTab,
    };
    final tabs = isLongForm
        ? const [
            (_PlayerPanel.info, Icons.info_outline_rounded, 'INFO'),
            (_PlayerPanel.chapters, Icons.list_alt_rounded, 'CHAPTERS'),
            (_PlayerPanel.bookmarks, Icons.bookmark_border_rounded, 'MARKS'),
          ]
        : const [
            (_PlayerPanel.details, Icons.info_outline_rounded, 'DETAILS'),
            (_PlayerPanel.queue, Icons.queue_music_rounded, 'QUEUE'),
            (_PlayerPanel.lyrics, Icons.lyrics_outlined, 'LYRICS'),
          ];

    return Row(
      children: [
        Expanded(
          flex: 48,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (showArt)
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Colors.white, Colors.white, Colors.transparent],
                  stops: [0.0, 0.80, 1.0],
                ).createShader(bounds),
                child: ClipRect(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final artSide = math.min(c.maxWidth, c.maxHeight);
                      return (!isLongForm && playback.queue.length > 1)
                          ? _SyncedQueuePager(
                              key: ValueKey(
                                'land_pv_${Object.hashAll(playback.queue.map((t) => t.id))}_${playback.queue.length}',
                              ),
                              currentIndex: playback.currentIndex,
                              currentTrackId: playback.currentTrack?.id,
                              itemCount: playback.queue.length,
                              onUserPageSettled: handler.jumpToQueueIndex,
                              itemBuilder: (context, idx) {
                                final qTrack = playback.queue[idx];
                                return KeyedSubtree(
                                  key: ValueKey('land_art_${qTrack.id}_$idx'),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: SizedBox(
                                      width: artSide,
                                      height: artSide,
                                      child: GrayscaleIf(
                                        enabled: qTrack.isUnowned,
                                        child: ArtworkImage(
                                          url: highResArtworkUrl(
                                            qTrack.artworkUrl,
                                          ),
                                          size: artSide,
                                          radius: 0,
                                          kind: qTrack.kind,
                                          fadeInDuration: Duration.zero,
                                          cacheWidth: 1024,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )
                          : _SpokenWordSwipeWrapper(
                              enabled: isLongForm,
                              accent: accent,
                              fg: fg,
                              onBack10: () => _backTenSeconds(handler),
                              onForward30: () => _forwardThirtySeconds(handler),
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: SizedBox(
                                  width: artSide,
                                  height: artSide,
                                  child: GrayscaleIf(
                                    enabled: track.isUnowned,
                                    child: ArtworkImage(
                                      key: ValueKey('land_art_${track.id}'),
                                      url: highResArtworkUrl(track.artworkUrl),
                                      size: artSide,
                                      radius: 0,
                                      kind: track.kind,
                                      fadeInDuration: Duration.zero,
                                      cacheWidth: 1024,
                                    ),
                                  ),
                                ),
                              ),
                            );
                    },
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset + (compact ? 64 : 84),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          solidBase.withValues(alpha: 0.72),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: compact ? 230 : 320,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          midColor.withValues(alpha: 0.82),
                          botColor.withValues(alpha: 0.98),
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              if (isLongForm &&
                  playback.completedLongFormTrack?.id == track.id)
                _buildSuggestedNextOverlay(context, track, 0),
              SafeArea(
                right: false,
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 8 : 16,
                      ),
                      child: LayoutBuilder(
                        builder: (context, c) => _buildPlayerTopBarRow(
                          context,
                          track,
                          accent,
                          fg,
                          compact: compact || c.maxWidth < 220,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 14 : 24,
                        0,
                        compact ? 18 : 28,
                        compact ? 6 : 16,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildTrackMetadataBlock(
                            context,
                            handler,
                            track,
                            accent,
                            fg,
                            fgMuted,
                            compact: compact,
                          ),
                          SizedBox(height: compact ? 4 : 10),
                          FullPlayerSeekBar(fg: fg, fgMuted: fgMuted),
                          SizedBox(height: compact ? 4 : 12),
                          LayoutBuilder(
                            builder: (context, c) => FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minWidth: c.maxWidth,
                                ),
                                child: isLongForm
                                    ? _buildLongFormControls(
                                        context,
                                        playback,
                                        handler,
                                        accent,
                                        fg,
                                        compact: compact,
                                      )
                                    : _buildMusicControls(
                                        playback,
                                        handler,
                                        accent,
                                        fg,
                                        fgMuted,
                                        compact: compact,
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 52,
          child: SafeArea(
            left: false,
            child: Column(
              children: [
                Row(
                  children: [
                    for (final (tab, icon, label) in tabs)
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _activeTab = tab),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              vertical: compact ? 10 : 14,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: activeTab == tab
                                      ? accent
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  icon,
                                  size: 16,
                                  color: activeTab == tab ? accent : fgMuted,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                      color:
                                          activeTab == tab ? accent : fgMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Divider(height: 1, color: fg.withValues(alpha: 0.08)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 16, 4),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: _buildActivePanelWidget(
                        context,
                        playback,
                        handler,
                        track,
                        activeTab,
                        accent,
                        fg,
                        fgMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _animateDrawerTo(double target) {
    _drawerCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _onDrawerDragUpdate(DragUpdateDetails details, double drawerTravel) {
    if (drawerTravel <= 0) return;
    final delta = -details.primaryDelta! / drawerTravel;
    _drawerCtrl.value = (_drawerCtrl.value + delta).clamp(0.0, 1.0);
  }

  void _onDrawerDragEnd(DragEndDetails details) {
    final target = resolveDrawerSnapTarget(
      _drawerCtrl.value,
      details.primaryVelocity ?? 0,
    );
    _animateDrawerTo(target);
  }

  void _onDrawerDragCancel() {
    _animateDrawerTo(resolveDrawerSnapTarget(_drawerCtrl.value, 0));
  }

  void _onTabTapped(_PlayerPanel tab) {
    final d = _drawerCtrl.value;
    if (d < 0.1) {
      setState(() => _activeTab = tab);
      _animateDrawerTo(kDrawerMidStop);
    } else if (_activeTab == tab) {
      _animateDrawerTo(0.0);
    } else {
      setState(() => _activeTab = tab);
    }
  }

  Widget _buildSuggestedNextOverlay(
    BuildContext context,
    AudioTrack completed,
    double radius,
  ) {
    final next = _resolveSuggestedNextLongForm(completed);
    final handler = ref.read(audioHandlerProvider);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        color: Colors.black.withValues(alpha: 0.78),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              next != null
                  ? Icons.auto_awesome_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 32,
            ),
            const SizedBox(height: 10),
            Text(
              next != null ? 'UP NEXT' : 'FINISHED',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              next?.title ?? completed.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (next != null) ...[
              const SizedBox(height: 4),
              Text(
                next.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                  ),
                  onPressed: handler.dismissCompletedLongFormSuggestion,
                  child: const Text('Dismiss'),
                ),
                if (next != null) ...[
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: () {
                      handler.dismissCompletedLongFormSuggestion();
                      handler.playSingle(next);
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Play Next'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  double _portraitMidArtHeight(
    double screenWidth,
    double screenHeight,
    AdaptiveLayout layout,
  ) {
    final maxH = screenHeight * 0.64;
    if (layout.isTablet) {
      return (screenHeight * 0.60).clamp(math.min(460.0, maxH), maxH);
    }
    final phoneMax = screenHeight * 0.62;
    return (screenHeight * 0.56).clamp(math.min(screenWidth, phoneMax), phoneMax);
  }

  Widget _buildFullPlayer(
    BuildContext context,
    PlaybackSnapshot playback,
    AudioTrack track,
    Color accent,
    Color fg,
    Color fgMuted,
    Color solidBase,
    Color drawerTintBase,
    bool isLight,
    double fullArtSize,
    double maxTravel,
  ) {
    final handler = ref.read(audioHandlerProvider);
    final isLongForm = track.kind.isLongForm;
    final activeTab = switch ((isLongForm, _activeTab)) {
      (true, _PlayerPanel.details || _PlayerPanel.queue || _PlayerPanel.lyrics) =>
        _PlayerPanel.chapters,
      (false, _PlayerPanel.info || _PlayerPanel.chapters || _PlayerPanel.bookmarks) =>
        _PlayerPanel.queue,
      _ => _activeTab,
    };

    final mediaSize = MediaQuery.sizeOf(context);
    final screenHeight = mediaSize.height;
    final screenWidth = mediaSize.width;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final d = _drawerCtrl.value;
    final collapsedDrawerH = bottomInset + 72.0;
    final fullDrawerH = (screenHeight - topInset - 64.0)
        .clamp(collapsedDrawerH + 140.0, screenHeight);
    final midArtTarget = _portraitMidArtHeight(
      screenWidth,
      screenHeight,
      AdaptiveLayout(mediaSize),
    );
    final midDrawerH = (screenHeight - midArtTarget).clamp(
      collapsedDrawerH + 120.0,
      math.max(collapsedDrawerH + 120.0, fullDrawerH - 80.0),
    );
    final drawerTravel = d <= kDrawerMidStop
        ? ((midDrawerH - collapsedDrawerH) / kDrawerMidStop)
            .clamp(1.0, double.infinity)
        : ((fullDrawerH - midDrawerH) / (1.0 - kDrawerMidStop))
            .clamp(1.0, double.infinity);
    final drawerH = d <= kDrawerMidStop
        ? lerpDouble(collapsedDrawerH, midDrawerH, d / kDrawerMidStop)!
        : lerpDouble(
            midDrawerH,
            fullDrawerH,
            (d - kDrawerMidStop) / (1.0 - kDrawerMidStop),
          )!;

    final controlsOpacity = (1.0 - ((d - 0.5) / 0.28)).clamp(0.0, 1.0);
    final topMiniOpacity = ((d - 0.65) / 0.35).clamp(0.0, 1.0);
    final midProgress = (d / 0.5).clamp(0.0, 1.0);
    final controlsBottom =
        lerpDouble(collapsedDrawerH + 6, midDrawerH, midProgress)!;

    final drawerOpaqueColor = Color.alphaBlend(
      drawerTintBase.withValues(alpha: isLight ? 0.92 : 0.96),
      solidBase,
    );
    final drawerBgAlpha = (d / 0.12).clamp(0.0, 1.0);
    final drawerSurfaceColor = Color.lerp(
      Colors.transparent,
      drawerOpaqueColor,
      drawerBgAlpha,
    )!;

    final tabs = isLongForm
        ? const [
            (_PlayerPanel.info, Icons.info_outline_rounded, 'INFO'),
            (_PlayerPanel.chapters, Icons.list_alt_rounded, 'CHAPTERS'),
            (_PlayerPanel.bookmarks, Icons.bookmark_border_rounded, 'MARKS'),
          ]
        : const [
            (_PlayerPanel.details, Icons.info_outline_rounded, 'DETAILS'),
            (_PlayerPanel.queue, Icons.queue_music_rounded, 'QUEUE'),
            (_PlayerPanel.lyrics, Icons.lyrics_outlined, 'LYRICS'),
          ];

    return Stack(
      children: [
        // 1. Full-player Top Bar (Minimize | Download/Request, Open | Cast)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topInset + 56,
          child: IgnorePointer(
            ignoring: controlsOpacity < 0.1,
            child: Opacity(
              opacity: controlsOpacity,
              child: Container(
                padding: EdgeInsets.fromLTRB(20, topInset, 20, 0),
                decoration: midProgress > 0.02
                    ? BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            solidBase.withValues(alpha: 0.72 * midProgress),
                            solidBase.withValues(alpha: 0.0),
                          ],
                        ),
                      )
                    : null,
                child: _buildPlayerTopBarRow(context, track, accent, fg),
              ),
            ),
          ),
        ),

        // 2. Phase-2 Compact Top Mini-Bar (identical to bottom mini-player)
        Positioned(
          top: topInset,
          left: 0,
          right: 0,
          height: 64,
          child: IgnorePointer(
            ignoring: topMiniOpacity < 0.1,
            child: Opacity(
              opacity: topMiniOpacity,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (det) =>
                    _onDrawerDragUpdate(det, drawerTravel),
                onVerticalDragEnd: _onDrawerDragEnd,
                onVerticalDragCancel: _onDrawerDragCancel,
                child: _buildCompactPlayerBar(
                  context: context,
                  playback: playback,
                  track: track,
                  accent: accent,
                  fg: fg,
                  fgMuted: fgMuted,
                  usePager: d >= 0.995 &&
                      !track.kind.isLongForm &&
                      playback.queue.length > 1,
                  showLeadingArtWhenNotPager: d >= 0.995,
                  artSize: 46,
                  onTap: () => _animateDrawerTo(0.0),
                  pagerKeyPrefix: 'top_mini_pv',
                ),
              ),
            ),
          ),
        ),

        // 3. Controls Block (slides up into Mid phase over shifted artwork, fades out toward Full)
        Positioned(
          left: 0,
          right: 0,
          bottom: controlsBottom,
          child: IgnorePointer(
            ignoring: controlsOpacity < 0.1,
            child: Opacity(
              opacity: controlsOpacity,
              child: Container(
                decoration: midProgress > 0.02
                    ? BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            drawerOpaqueColor.withValues(alpha: 0.0),
                            drawerOpaqueColor.withValues(
                              alpha: 0.78 * midProgress,
                            ),
                            drawerOpaqueColor.withValues(
                              alpha: 1.0 * midProgress,
                            ),
                          ],
                          stops: const [0.0, 0.35, 1.0],
                        ),
                      )
                    : null,
                padding: EdgeInsets.fromLTRB(
                  20,
                  24,
                  20,
                  lerpDouble(4, 10, midProgress)!,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
            _buildTrackMetadataBlock(
              context,
              handler,
              track,
              accent,
              fg,
              fgMuted,
            ),

            const SizedBox(height: 10),

            FullPlayerSeekBar(fg: fg, fgMuted: fgMuted),

            const SizedBox(height: 12),

                  if (isLongForm)
                    _buildLongFormControls(context, playback, handler, accent, fg)
                  else
                    _buildMusicControls(playback, handler, accent, fg, fgMuted),
                ],
              ),
            ),
          ),
        ),
        ),

        // 4. 3-Phase Swipe-Up Bottom Tab Drawer (Closed -> Mid -> Full)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: drawerH,
          child: Container(
            decoration: BoxDecoration(
              color: drawerSurfaceColor,
              boxShadow: d > 0.05
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28 * drawerBgAlpha),
                        blurRadius: 20,
                        offset: const Offset(0, -4),
                      ),
                    ]
                  : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (details) {
                    final screenHeight = MediaQuery.sizeOf(context).height;
                    final bottomGuard =
                        math.max(MediaQuery.paddingOf(context).bottom, 24.0) +
                            20.0;
                    if (_drawerCtrl.value < 0.05 &&
                        details.globalPosition.dy >=
                            screenHeight - bottomGuard) {
                      _ignoreDrawerDrag = true;
                      return;
                    }
                    _ignoreDrawerDrag = false;
                    if (_drawerCtrl.value < 0.05) {
                      final third = screenWidth / 3;
                      final idx =
                          (details.localPosition.dx / third).floor().clamp(0, 2);
                      setState(() => _activeTab = tabs[idx].$1);
                    }
                  },
                  onVerticalDragUpdate: (det) {
                    if (_ignoreDrawerDrag) return;
                    _onDrawerDragUpdate(det, drawerTravel);
                  },
                  onVerticalDragEnd: (det) {
                    if (_ignoreDrawerDrag) {
                      _ignoreDrawerDrag = false;
                      return;
                    }
                    _onDrawerDragEnd(det);
                  },
                  onVerticalDragCancel: () {
                    if (_ignoreDrawerDrag) {
                      _ignoreDrawerDrag = false;
                      return;
                    }
                    _onDrawerDragCancel();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (d < 0.1) {
                              _animateDrawerTo(kDrawerMidStop);
                            } else {
                              _animateDrawerTo(0.0);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10, bottom: 4),
                            child: Center(
                              child: Container(
                                width: 38,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: fg.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (final tab in tabs)
                              Expanded(
                                child: TextButton.icon(
                                  onPressed: () => _onTabTapped(tab.$1),
                                  icon: Icon(tab.$2, size: 18),
                                  label: Text(tab.$3, maxLines: 1),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 44),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    foregroundColor:
                                        (d >= 0.1 && activeTab == tab.$1)
                                            ? accent
                                            : fgMuted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (d > 0.14) ...[
                  Divider(height: 1, color: fg.withValues(alpha: 0.08)),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomInset),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: _buildActivePanelWidget(
                          context,
                          playback,
                          handler,
                          track,
                          activeTab,
                          accent,
                          fg,
                          fgMuted,
                        ),
                      ),
                    ),
                  ),
                ] else
                  SizedBox(height: bottomInset + 4),
              ],
            ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMusicControls(
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg,
    Color fgMuted, {
    bool compact = false,
  }) {
    final skipSize = compact ? 28.0 : 36.0;
    final density = compact ? VisualDensity.compact : null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          visualDensity: density,
          icon: Icon(
            Icons.shuffle_rounded,
            color: playback.shuffleEnabled ? accent : fgMuted,
          ),
          onPressed: handler.toggleShuffle,
        ),
        IconButton(
          visualDensity: density,
          icon: Icon(Icons.skip_previous_rounded, size: skipSize, color: fg),
          onPressed: handler.skipToPrevious,
        ),
        _PlayPauseButton(
          isPlaying: playback.isPlaying,
          isBuffering: playback.isBuffering,
          onTap: playback.isPlaying ? handler.pause : handler.play,
          size: compact ? 50 : 68,
        ),
        IconButton(
          visualDensity: density,
          icon: Icon(Icons.skip_next_rounded, size: skipSize, color: fg),
          onPressed: handler.skipToNext,
        ),
        IconButton(
          visualDensity: density,
          icon: Icon(
            playback.repeatMode == LoopMode.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            color: playback.repeatMode != LoopMode.off ? accent : fgMuted,
          ),
          onPressed: handler.cycleRepeatMode,
        ),
      ],
    );
  }

  Widget _buildLongFormControls(
    BuildContext context,
    PlaybackSnapshot playback,
    AppAudioHandler handler,
    Color accent,
    Color fg, {
    bool compact = false,
  }) {
    final skipSize = compact ? 28.0 : 34.0;
    final density = compact ? VisualDensity.compact : null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextButton(
          onPressed: () => _showSpeedSheet(context, handler, playback.speed),
          style: TextButton.styleFrom(
            foregroundColor: accent,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: const Size(0, 36),
            visualDensity: density,
          ),
          child: Text(
            '${playback.speed.toStringAsFixed(playback.speed % 1 == 0 ? 1 : 2)}x',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
        IconButton(
          visualDensity: density,
          icon: Icon(Icons.replay_10_rounded, size: skipSize, color: fg),
          tooltip: 'Back 10 seconds',
          onPressed: () => _backTenSeconds(handler),
        ),
        _PlayPauseButton(
          isPlaying: playback.isPlaying,
          isBuffering: playback.isBuffering,
          onTap: playback.isPlaying ? handler.pause : handler.play,
          size: compact ? 50 : 68,
        ),
        IconButton(
          visualDensity: density,
          icon: Icon(Icons.forward_30_rounded, size: skipSize, color: fg),
          tooltip: 'Forward 30 seconds',
          onPressed: () => _forwardThirtySeconds(handler),
        ),
        IconButton(
          visualDensity: density,
          icon: Icon(
            playback.hasSleepTimer
                ? Icons.bedtime_rounded
                : Icons.bedtime_outlined,
            size: compact ? 22 : 26,
            color: playback.hasSleepTimer ? accent : fg,
          ),
          tooltip: 'Sleep Timer',
          onPressed: () => showSleepTimerSheet(context, handler, playback),
        ),
      ],
    );
  }

  void _showSpeedSheet(
    BuildContext context,
    AppAudioHandler handler,
    double currentSpeed,
  ) {
    const presets = [1.0, 1.25, 1.5, 1.75, 2.0];
    var speed = currentSpeed.clamp(0.5, 3.0);
    String formatSpeed(double v) {
      final s = v.toStringAsFixed(2);
      if (s.endsWith('0')) return v.toStringAsFixed(1);
      return s;
    }

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      constraints: modalSheetConstraints(context),
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final accent = Theme.of(ctx).colorScheme.primary;
          final fraction = ((speed - 0.5) / 2.5).clamp(0.0, 1.0);
          return MediaQuery.removePadding(
            context: ctx,
            removeLeft: true,
            removeRight: true,
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Playback Speed',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 22),
                  LayoutBuilder(
                    builder: (_, constraints) {
                      const labelWidth = 68.0;
                      const sidePad = 14.0;
                      final trackWidth =
                          (constraints.maxWidth - sidePad * 2).clamp(1.0, 9999.0);
                      final targetCenter = sidePad + trackWidth * fraction;
                      final left = (targetCenter - labelWidth / 2).clamp(
                        0.0,
                        (constraints.maxWidth - labelWidth).clamp(0.0, 9999.0),
                      );
                      return SizedBox(
                        height: 36,
                        width: double.infinity,
                        child: Stack(
                          children: [
                            Positioned(
                              left: left,
                              width: labelWidth,
                              child: Text(
                                formatSpeed(speed),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  SliderTheme(
                    data: SliderTheme.of(ctx).copyWith(
                      activeTrackColor: accent,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                      overlayColor: accent.withValues(alpha: 0.2),
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 8,
                      ),
                    ),
                    child: Slider(
                      value: ((speed.clamp(0.5, 3.0) * 4).round() / 4.0)
                          .clamp(0.5, 3.0),
                      min: 0.5,
                      max: 3.0,
                      divisions: 10,
                      onChanged: (v) {
                        final rounded = (v * 4).round() / 4.0;
                        setModalState(() => speed = rounded);
                        handler.setPlaybackSpeed(rounded);
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (var i = 0; i < presets.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setModalState(() => speed = presets[i]);
                              handler.setPlaybackSpeed(presets[i]);
                            },
                            child: Container(
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: (speed - presets[i]).abs() < 0.01
                                    ? accent.withValues(alpha: 0.22)
                                    : const Color(0xFF1F1F1F),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: (speed - presets[i]).abs() < 0.01
                                      ? accent
                                      : Colors.white12,
                                ),
                              ),
                              child: Text(
                                formatSpeed(presets[i]),
                                style: TextStyle(
                                  color: (speed - presets[i]).abs() < 0.01
                                      ? accent
                                      : Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            ),
          );
        },
      ),
    );
  }

}

void showSleepTimerSheet(
  BuildContext context,
  AppAudioHandler handler,
  PlaybackSnapshot playback,
) {
  const options = [15, 30, 45, 60];
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    constraints: modalSheetConstraints(context),
    builder: (ctx) => MediaQuery.removePadding(
      context: ctx,
      removeLeft: true,
      removeRight: true,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text(
              'Sleep Timer',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.skip_next_rounded),
            title: const Text('End of current track / chapter'),
            trailing: playback.sleepAtEndOfTrack
                ? const Icon(Icons.check_rounded)
                : null,
            onTap: () {
              handler.setSleepAtEndOfTrack(true);
              Navigator.pop(ctx);
            },
          ),
          for (final mins in options)
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text('$mins minutes'),
              onTap: () {
                handler.setSleepTimer(Duration(minutes: mins));
                Navigator.pop(ctx);
              },
            ),
          if (playback.hasSleepTimer)
            ListTile(
              leading: const Icon(Icons.cancel_outlined),
              title: const Text('Cancel timer'),
              onTap: () {
                handler.setSleepTimer(null);
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    ),
    ),
  );
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({
    required this.isPlaying,
    required this.isBuffering,
    required this.onTap,
    this.size = 68,
  });

  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.onSurface,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: isBuffering
                ? SizedBox(
                    width: size * 0.38,
                    height: size * 0.38,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: scheme.surface,
                    ),
                  )
                : Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: scheme.surface,
                    size: size * 0.56,
                  ),
          ),
        ),
      ),
    );
  }
}


class _SyncedQueuePager extends StatefulWidget {
  const _SyncedQueuePager({
    super.key,
    required this.currentIndex,
    required this.itemCount,
    required this.itemBuilder,
    required this.onUserPageSettled,
    this.currentTrackId,
    this.physics,
  });

  final int currentIndex;
  final String? currentTrackId;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ValueChanged<int> onUserPageSettled;
  final ScrollPhysics? physics;

  @override
  State<_SyncedQueuePager> createState() => _SyncedQueuePagerState();
}

class _SyncedQueuePagerState extends State<_SyncedQueuePager> {
  late final PageController _ctrl;
  bool _userDragged = false;
  bool _isProgrammatic = false;

  int get _safeInitialPage {
    if (widget.itemCount <= 0) return 0;
    return widget.currentIndex.clamp(0, widget.itemCount - 1);
  }

  @override
  void initState() {
    super.initState();
    _ctrl = PageController(initialPage: _safeInitialPage, keepPage: false);
  }

  @override
  void didUpdateWidget(covariant _SyncedQueuePager oldWidget) {
    super.didUpdateWidget(oldWidget);
    final indexChanged = widget.currentIndex != oldWidget.currentIndex;
    final trackChanged = widget.currentTrackId != oldWidget.currentTrackId;
    if ((indexChanged || trackChanged) &&
        widget.currentIndex >= 0 &&
        widget.currentIndex < widget.itemCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_ctrl.hasClients ||
            _ctrl.position.isScrollingNotifier.value) {
          return;
        }
        final currentPage = _ctrl.page?.round() ?? -1;
        if (currentPage != widget.currentIndex) {
          if (!indexChanged || (currentPage - widget.currentIndex).abs() > 1) {
            _isProgrammatic = true;
            _ctrl.jumpToPage(widget.currentIndex);
            _isProgrammatic = false;
          } else {
            _isProgrammatic = true;
            _ctrl
                .animateToPage(
                  widget.currentIndex,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                )
                .whenComplete(() => _isProgrammatic = false);
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth != 0 || n.metrics.axis != Axis.horizontal) {
          return false;
        }
        if (n is UserScrollNotification && n.direction.name != 'idle') {
          _userDragged = true;
          return false;
        }
        if (n is ScrollEndNotification) {
          final wasUser = _userDragged;
          _userDragged = false;
          if (!wasUser || _isProgrammatic || !_ctrl.hasClients) {
            return false;
          }
          final settled = _ctrl.page?.round() ?? -1;
          if (settled >= 0 &&
              settled < widget.itemCount &&
              settled != widget.currentIndex) {
            widget.onUserPageSettled(settled);
          }
        }
        return false;
      },
      child: PageView.builder(
        controller: _ctrl,
        physics: widget.physics,
        itemCount: widget.itemCount,
        itemBuilder: widget.itemBuilder,
      ),
    );
  }
}

/// Interactive list-style swipe wrapper for spoken-word artwork & mini-player:
/// - Swipe LEFT (`dx < 0`): shifts content left, reveals `+30s` on right, seeks forward 30s.
/// - Swipe RIGHT (`dx > 0`): shifts content right, reveals `-10s` on left, seeks back 10s.
class _SpokenWordSwipeWrapper extends StatefulWidget {
  const _SpokenWordSwipeWrapper({
    required this.enabled,
    required this.accent,
    required this.fg,
    required this.onBack10,
    required this.onForward30,
    required this.child,
    this.compact = false,
  });

  final bool enabled;
  final Color accent;
  final Color fg;
  final VoidCallback onBack10;
  final VoidCallback onForward30;
  final Widget child;
  final bool compact;

  @override
  State<_SpokenWordSwipeWrapper> createState() =>
      _SpokenWordSwipeWrapperState();
}

class _SpokenWordSwipeWrapperState extends State<_SpokenWordSwipeWrapper>
    with SingleTickerProviderStateMixin {
  static const double _maxOffset = 88.0;
  static const double _threshold = 52.0;

  double _offset = 0.0;
  bool _passedThreshold = false;
  late final AnimationController _bounceCtrl;
  double _bounceStart = 0.0;

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        final v = Curves.easeOutCubic.transform(_bounceCtrl.value);
        setState(() => _offset = lerpDouble(_bounceStart, 0.0, v)!);
      });
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _bounceCtrl.stop();
    final delta = details.primaryDelta ?? 0.0;
    // Slight rubber-band resistance once past the trigger threshold.
    final resistance = _offset.abs() >= _threshold ? 0.45 : 1.0;
    final next = (_offset + delta * resistance).clamp(-_maxOffset, _maxOffset);
    final crossed = next.abs() >= _threshold;
    if (crossed && !_passedThreshold) {
      unawaited(HapticFeedback.lightImpact());
    }
    setState(() {
      _offset = next;
      _passedThreshold = crossed;
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final v = details.primaryVelocity ?? 0.0;
    // Preserve the player convention: left advances, right rewinds.
    final shouldForward30 = _offset <= -_threshold || v < -300;
    final shouldBack10 = _offset >= _threshold || v > 300;

    if (shouldForward30) {
      if (!_passedThreshold) unawaited(HapticFeedback.lightImpact());
      widget.onForward30();
    } else if (shouldBack10) {
      if (!_passedThreshold) unawaited(HapticFeedback.lightImpact());
      widget.onBack10();
    }

    _bounceStart = _offset;
    _passedThreshold = false;
    _bounceCtrl.forward(from: 0.0);
  }

  void _onDragCancel() {
    _bounceStart = _offset;
    _passedThreshold = false;
    _bounceCtrl.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    final progress = (_offset.abs() / _threshold).clamp(0.0, 1.0);
    final active = _offset.abs() >= _threshold;
    final iconColor = active ? widget.accent : widget.fg.withValues(alpha: 0.72);
    final iconSize = widget.compact ? 22.0 : 30.0;
    final labelSize = widget.compact ? 11.0 : 13.0;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      onHorizontalDragCancel: _onDragCancel,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (_offset > 2)
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Opacity(
                    opacity: progress,
                    child: Transform.scale(
                      scale: 0.75 + 0.25 * progress,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.replay_10_rounded,
                            size: iconSize,
                            color: iconColor,
                          ),
                          Text(
                            '-10s',
                            style: TextStyle(
                              fontSize: labelSize,
                              fontWeight: FontWeight.w700,
                              color: iconColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_offset < -2)
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Opacity(
                    opacity: progress,
                    child: Transform.scale(
                      scale: 0.75 + 0.25 * progress,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.forward_30_rounded,
                            size: iconSize,
                            color: iconColor,
                          ),
                          Text(
                            '+30s',
                            style: TextStyle(
                              fontSize: labelSize,
                              fontWeight: FontWeight.w700,
                              color: iconColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Transform.translate(
            offset: Offset(_offset, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
