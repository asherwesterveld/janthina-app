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
import '../../core/storage/library_db.dart' show EpisodeStateRecord;
import '../../l10n/l10n.dart';
import '../screens/dislikes_screen.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/cast_sheet.dart';
import '../widgets/detail_shared_widgets.dart';
import '../widgets/external_links.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/marquee_text.dart';
import 'bookmarks_panel.dart';
import 'chapters_transcript_panel.dart';
import 'long_form_info_panel.dart';
import 'lyrics_panel.dart';
import 'player_seek_bar.dart';
import 'track_details_panel.dart';
import 'up_next_panel.dart';

part 'now_playing_mini_player.dart';
part 'now_playing_artwork.dart';
part 'now_playing_controls.dart';
part 'now_playing_panels.dart';

enum _PlayerPanel { details, queue, lyrics, info, chapters, bookmarks }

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

  final sameShow = eligible.where(isSameShow).toList()
    ..sort(compareOldestFirst);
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
  bool _drawerResetScheduled = false;
  late final AnimationController _drawerCtrl;
  late final ValueNotifier<SkippedAdNotice?> _skippedAdNotifier;
  String? _playerToastText;
  String? _playerToastActionLabel;
  VoidCallback? _playerToastAction;
  Timer? _playerToastTimer;

  void _setActiveTab(_PlayerPanel tab) {
    setState(() => _activeTab = tab);
  }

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
    final l10n = l10nOf(context);
    _showPlayerToast(
      l10n.playerSkippedAd,
      actionLabel: l10n.commonUndo,
      onAction: () =>
          unawaited(ref.read(audioHandlerProvider).undoLastSkippedAd()),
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
          ref.read(episodeStatesProvider).value ??
          const <String, EpisodeStateRecord>{};
      final inbox =
          ref.read(podcastInboxProvider).value ?? const <AudioTrack>[];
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
    unawaited(
      widget.controller.animateTo(
        1.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _collapse() {
    if (_drawerCtrl.value > 0) {
      unawaited(
        _drawerCtrl.animateTo(
          0.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        ),
      );
    }
    unawaited(
      widget.controller.animateTo(
        0.0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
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

  void _animateDrawerTo(double target) {
    unawaited(
      _drawerCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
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

  void _navigateToAlbum(AudioTrack track) {
    final albumTitle = (track.album ?? '').trim();
    if (albumTitle.isEmpty &&
        (track.albumId == null || track.albumId!.isEmpty)) {
      return;
    }
    _collapse();
    final ownedAlbums = ref.read(albumsProvider).value ?? const <AlbumItem>[];
    final ownedMatch = ownedAlbums
        .where(
          (a) =>
              (track.albumId != null && a.id == track.albumId) ||
              (albumTitle.isNotEmpty &&
                  a.title.toLowerCase() == albumTitle.toLowerCase()),
        )
        .firstOrNull;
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
    final ownedMatch = ownedArtists
        .where((a) => a.name.toLowerCase() == artistName.toLowerCase())
        .firstOrNull;
    widget.onOpenArtist(
      ownedMatch ??
          ArtistItem(
            id: (track.artistId != null && track.artistId!.isNotEmpty)
                ? track.artistId!
                : 'unowned_artist_name:$artistName',
            name: artistName,
            source:
                (track.artistId != null &&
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
    final match = ownedBooks
        .where(
          (b) =>
              b.id == targetId ||
              (track.album != null &&
                  track.album!.isNotEmpty &&
                  b.title.toLowerCase() == track.album!.toLowerCase()),
        )
        .firstOrNull;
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
    final match = shows
        .where((s) => s.title.toLowerCase() == track.artist.toLowerCase())
        .firstOrNull;
    if (match == null) return;
    _collapse();
    widget.onOpenPodcastShow(match);
  }

  @override
  Widget build(BuildContext context) {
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
    final rawAccent = artScheme?.primary ?? themeScheme.primary;
    final accent = isLight
        ? liquidGlassPrimaryForeground(context, accentColor: rawAccent)
        : rawAccent;
    final tintAccent = isLight
        ? () {
            final hsl = HSLColor.fromColor(rawAccent);
            return hsl
                .withSaturation(
                  (hsl.saturation < 0.45 ? 0.55 : hsl.saturation).clamp(
                    0.45,
                    0.78,
                  ),
                )
                .withLightness(hsl.lightness.clamp(0.42, 0.56))
                .toColor();
          }()
        : rawAccent;
    final fg = themeScheme.onSurface;
    final fgMuted = themeScheme.onSurfaceVariant;

    final solidBase = themeScheme.surface;
    final miniSolid = themeScheme.surfaceContainerLow;
    final liquidGlass = watchLiquidGlassUi(ref);
    final tintAlpha = isLight ? 0.16 : 0.62;
    final fullTop = Color.alphaBlend(
      (isLight
              ? rawAccent
              : (artScheme?.primaryContainer ?? themeScheme.primaryContainer))
          .withValues(alpha: tintAlpha),
      solidBase,
    );
    final fullMid = Color.alphaBlend(
      (isLight
              ? accent
              : (artScheme?.surfaceContainerLow ??
                    themeScheme.surfaceContainerLow))
          .withValues(alpha: isLight ? 0.08 : 0.85),
      solidBase,
    );
    final drawerTintBase = isLight
        ? Color.alphaBlend(
            accent.withValues(alpha: 0.08),
            themeScheme.surfaceContainerHigh,
          )
        : (artScheme?.surfaceContainerHigh ?? themeScheme.surfaceContainerHigh);

    final size = MediaQuery.sizeOf(context);
    final screenHeight = size.height;
    final screenWidth = size.width;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final layout = AdaptiveLayout.of(context);
    final isLandscape = layout.isLandscape;
    if (isLandscape && _drawerCtrl.value > 0.0 && !_drawerResetScheduled) {
      _drawerResetScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _drawerResetScheduled = false;
        if (mounted && _drawerCtrl.value > 0.0) {
          _drawerCtrl.value = 0.0;
        }
      });
    }
    final hasBottomNav = widget.bottomNavHeight > 0;
    final collapsedInset = (liquidGlass || hasBottomNav) ? 0.0 : bottomInset;
    final effectiveMinHeight = widget.minHeight + collapsedInset;
    final targetCollapsedBottom = liquidGlass
        ? (hasBottomNav
              ? widget.bottomNavHeight + bottomInset + 8.0
              : math.max(bottomInset, 10.0))
        : (hasBottomNav ? widget.bottomNavHeight + bottomInset : 0.0);
    final maxTravel =
        (screenHeight - effectiveMinHeight - targetCollapsedBottom).clamp(
          1.0,
          double.infinity,
        );

    final topBarBottom = topInset + 42.0;
    final controlsTop = screenHeight - bottomInset - 286.0;
    final availableArtHeight = (controlsTop - topBarBottom).clamp(120.0, 920.0);
    final useFullBleedArt = liquidGlass && !isLandscape;
    final maxArtSize = (availableArtHeight - 16).clamp(80.0, 820.0);
    final fullArtSize = useFullBleedArt
        ? math.min(screenWidth, availableArtHeight).clamp(80.0, 820.0)
        : (screenWidth - 20).clamp(80.0, maxArtSize);
    final fullArtLeft = (screenWidth - fullArtSize) / 2;
    final fullArtTop =
        topBarBottom + math.max(8.0, (availableArtHeight - fullArtSize) * 0.5);

    final isLongForm = track.kind.isLongForm;
    final activeTab = switch ((isLongForm, _activeTab)) {
      (
        true,
        _PlayerPanel.details || _PlayerPanel.queue || _PlayerPanel.lyrics,
      ) =>
        _PlayerPanel.chapters,
      (
        false,
        _PlayerPanel.info || _PlayerPanel.chapters || _PlayerPanel.bookmarks,
      ) =>
        _PlayerPanel.queue,
      _ => _activeTab,
    };
    final staticPanelChild = RepaintBoundary(
      child: AnimatedSwitcher(
        duration: AppSpacing.animFast,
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
    );

    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, _drawerCtrl]),
      child: staticPanelChild,
      builder: (context, panelChild) {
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
        final miniArtTop = ((widget.minHeight - 2.5 - miniArtSize) / 2).clamp(
          2.0,
          20.0,
        );

        final collapsedDrawerH = bottomInset + 72.0;
        final fullDrawerH = (screenHeight - topInset - 64.0).clamp(
          collapsedDrawerH + 140.0,
          screenHeight,
        );
        final midArtW = screenWidth;
        final baseMidArtH = _portraitMidArtHeight(
          screenWidth,
          screenHeight,
          layout,
        );
        final midArtH = math.min(screenHeight, baseMidArtH + 28.0);
        final midDrawerH = (screenHeight - baseMidArtH).clamp(
          collapsedDrawerH + 120.0,
          math.max(collapsedDrawerH + 120.0, fullDrawerH - 80.0),
        );

        final midProgress = (d / kDrawerMidStop).clamp(0.0, 1.0);
        final fullProgress = ((d - kDrawerMidStop) / (1.0 - kDrawerMidStop))
            .clamp(0.0, 1.0);

        final midArtWidth = lerpDouble(fullArtSize, midArtW, midProgress)!;
        final midArtHeight = lerpDouble(fullArtSize, midArtH, midProgress)!;
        final midArtLeft = lerpDouble(fullArtLeft, 0.0, midProgress)!;
        final midArtTop = lerpDouble(fullArtTop, 0.0, midProgress)!;
        final midArtRadius = useFullBleedArt
            ? 0.0
            : lerpDouble(14.0, 0.0, midProgress)!;

        const topMiniArtSize = 46.0;
        const topMiniArtLeft = 12.0;
        final topMiniArtTop = topInset + 9.0;
        const topMiniArtRadius = 4.0;

        final drawerArtW = lerpDouble(
          midArtWidth,
          topMiniArtSize,
          fullProgress,
        )!;
        final drawerArtH = lerpDouble(
          midArtHeight,
          topMiniArtSize,
          fullProgress,
        )!;
        final drawerArtLeft = lerpDouble(
          midArtLeft,
          topMiniArtLeft,
          fullProgress,
        )!;
        final drawerArtTop = lerpDouble(
          midArtTop,
          topMiniArtTop,
          fullProgress,
        )!;
        final drawerArtRadius = lerpDouble(
          midArtRadius,
          topMiniArtRadius,
          fullProgress,
        )!;

        final artW = lerpDouble(miniArtSize, drawerArtW, t)!;
        final artH = lerpDouble(miniArtSize, drawerArtH, t)!;
        final artLeft = lerpDouble(miniArtLeft, drawerArtLeft, t)!;
        final artTop = lerpDouble(miniArtTop, drawerArtTop, t)!;
        final artRadius = lerpDouble(
          liquidGlass ? 12.0 : 4.0,
          drawerArtRadius,
          t,
        )!;
        final miniUsesPager =
            t <= 0.001 && !track.kind.isLongForm && playback.queue.length > 1;
        final useFullPager =
            !isLandscape &&
            !miniUsesPager &&
            !track.kind.isLongForm &&
            t >= 0.99 &&
            d < 0.995 &&
            playback.queue.length > 1;
        final showMorphArt =
            !miniUsesPager &&
            !useFullPager &&
            (isLandscape ? (t > 0.001 && t < 0.98) : (t < 0.99 || d < 0.995));

        final fullUiOpacity = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
        final miniUiOpacity = (1.0 - (t / 0.25)).clamp(0.0, 1.0);

        final glassCollapse = liquidGlass
            ? (1.0 - (t / 0.15).clamp(0.0, 1.0))
            : 0.0;
        final glassRadius = (effectiveMinHeight / 2) * glassCollapse;
        final glassHPad = 12.0 * glassCollapse;

        Widget buildPositionedSheet(double effectiveBottomPadding) {
          return Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                glassHPad,
                0,
                glassHPad,
                effectiveBottomPadding,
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
                child: LiquidGlassSurface(
                  enabled: t < 0.15 && liquidGlass,
                  radius: glassRadius,
                  tintColor: tintAccent,
                  tintOpacity: 0.22 * glassCollapse,
                  enableShadow: glassCollapse > 0.02,
                  child: Material(
                    color: (t < 0.15 && liquidGlass)
                        ? AppTheme.transparent
                        : solidBase,
                    borderRadius: BorderRadius.circular(glassRadius),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(glassRadius),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(glassRadius),
                          gradient: t < 0.02
                              ? null
                              : LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [topColor, midColor, botColor],
                                ),
                          color: t < 0.02
                              ? (liquidGlass ? AppTheme.transparent : miniSolid)
                              : null,
                        ),
                        child: Stack(
                          children: [
                            if (useFullBleedArt && t > 0.05)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: Opacity(
                                    opacity: (((t - 0.05) / 0.35).clamp(
                                              0.0,
                                              1.0,
                                            ) *
                                            (1.0 - midProgress))
                                        .clamp(0.0, 1.0),
                                    child: Builder(
                                      builder: (_) {
                                        final baseCover = ArtworkImage(
                                          url: highResArtworkUrl(
                                            track.artworkUrl,
                                          ),
                                          size: 256,
                                          radius: 0,
                                          kind: track.kind,
                                          fadeInDuration: Duration.zero,
                                          cacheWidth: 256,
                                        );
                                        Widget buildEdgeExtension({
                                          required Alignment align,
                                          required bool upward,
                                          required double maxFadeAlpha,
                                        }) {
                                          final stretched = SizedBox.expand(
                                            child: FittedBox(
                                              fit: BoxFit.fill,
                                              child: ClipRect(
                                                child: Align(
                                                  alignment: align,
                                                  heightFactor: 0.01,
                                                  child: baseCover,
                                                ),
                                              ),
                                            ),
                                          );
                                          return Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              ImageFiltered(
                                                imageFilter: ImageFilter.blur(
                                                  sigmaX: 5,
                                                  sigmaY: 5,
                                                  tileMode: TileMode.clamp,
                                                ),
                                                child: stretched,
                                              ),
                                              ShaderMask(
                                                blendMode: BlendMode.dstIn,
                                                shaderCallback: (rect) =>
                                                    LinearGradient(
                                                      begin: upward
                                                          ? Alignment
                                                                .bottomCenter
                                                          : Alignment.topCenter,
                                                      end: upward
                                                          ? Alignment.topCenter
                                                          : Alignment
                                                                .bottomCenter,
                                                      colors: const [
                                                        Colors.transparent,
                                                        Colors.black,
                                                      ],
                                                      stops: const [0.0, 0.55],
                                                    ).createShader(rect),
                                                child: ImageFiltered(
                                                  imageFilter: ImageFilter.blur(
                                                    sigmaX: 34,
                                                    sigmaY: 22,
                                                    tileMode: TileMode.clamp,
                                                  ),
                                                  child: stretched,
                                                ),
                                              ),
                                              DecoratedBox(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: upward
                                                        ? Alignment.bottomCenter
                                                        : Alignment.topCenter,
                                                    end: upward
                                                        ? Alignment.topCenter
                                                        : Alignment
                                                              .bottomCenter,
                                                    stops: const [
                                                      0.0,
                                                      0.45,
                                                      1.0,
                                                    ],
                                                    colors: [
                                                      solidBase.withValues(
                                                        alpha: 0.0,
                                                      ),
                                                      solidBase.withValues(
                                                        alpha:
                                                            maxFadeAlpha * 0.52,
                                                      ),
                                                      solidBase.withValues(
                                                        alpha: maxFadeAlpha,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        }

                                        final topExtH = (fullArtTop + 2).clamp(
                                          2.0,
                                          screenHeight,
                                        );
                                        final botExtTop =
                                            (fullArtTop + fullArtSize - 2)
                                                .clamp(0.0, screenHeight);
                                        return Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Positioned(
                                              top: 0,
                                              left: 0,
                                              right: 0,
                                              height: topExtH,
                                              child: buildEdgeExtension(
                                                align: Alignment.topCenter,
                                                upward: true,
                                                maxFadeAlpha: isLight
                                                    ? 0.62
                                                    : 0.35,
                                              ),
                                            ),
                                            Positioned(
                                              top: botExtTop,
                                              left: 0,
                                              right: 0,
                                              bottom: 0,
                                              child: buildEdgeExtension(
                                                align: Alignment.bottomCenter,
                                                upward: false,
                                                maxFadeAlpha: isLight
                                                    ? 0.96
                                                    : 0.88,
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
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
                            if (miniUiOpacity > 0.01)
                              Opacity(
                                opacity: miniUiOpacity,
                                child: RepaintBoundary(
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
                                    progressAccent: tintAccent,
                                  ),
                                  ),
                                ),
                              if (useFullPager)
                                _buildQueueArtworkPager(
                                  qKey: qKey,
                                  playback: playback,
                                  handler: handler,
                                  d: d,
                                  drawerArtLeft: drawerArtLeft,
                                  drawerArtTop: drawerArtTop,
                                  drawerArtW: drawerArtW,
                                  drawerArtH: drawerArtH,
                                  drawerArtRadius: drawerArtRadius,
                                  midProgress: midProgress,
                                )
                              else if (showMorphArt)
                                _buildMorphArtwork(
                                  context: context,
                                  playback: playback,
                                  handler: handler,
                                  track: track,
                                  accent: accent,
                                  fg: fg,
                                  isLandscape: isLandscape,
                                  t: t,
                                  d: d,
                                  screenWidth: screenWidth,
                                  screenHeight: screenHeight,
                                  miniArtSize: miniArtSize,
                                  miniArtLeft: miniArtLeft,
                                  miniArtTop: miniArtTop,
                                  artLeft: artLeft,
                                  artTop: artTop,
                                  artW: artW,
                                  artH: artH,
                                  artRadius: artRadius,
                                  midProgress: midProgress,
                                ),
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
                                          activeTab: activeTab,
                                          panelChild: panelChild!,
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
                                          drawerTintBase,
                                          isLight,
                                          fullArtSize,
                                          maxTravel,
                                          activeTab: activeTab,
                                          panelChild: panelChild!,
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
          );
        }

        if (!liquidGlass) {
          return buildPositionedSheet(bottomOffset);
        }

        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: targetCollapsedBottom),
          duration: t < 0.05 ? const Duration(milliseconds: 260) : Duration.zero,
          curve: Curves.easeOutCubic,
          builder: (context, animatedCollapsedBottom, _) {
            final effectiveBottom = lerpDouble(
              animatedCollapsedBottom,
              0.0,
              t,
            )!;
            return buildPositionedSheet(effectiveBottom);
          },
        );
      },
    );
  }
}
