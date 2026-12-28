import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/discovery/discovery_service.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/adaptive_layout.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_routes.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/detail_shared_widgets.dart';
import '../../widgets/external_links.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/media_track_tile.dart';
import 'album_detail_screen.dart';

class ArtistDetailScreen extends ConsumerStatefulWidget {
  const ArtistDetailScreen({super.key, required this.artist});

  final ArtistItem artist;

  @override
  ConsumerState<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends ConsumerState<ArtistDetailScreen> {
  List<AudioTrack> _tracks = const [];
  List<AlbumItem> _ownedAlbums = const [];
  List<ArtistItem> _jfSimilar = const [];
  List<AlbumItem> _discoveredAlbums = const [];
  List<ArtistItem> _discSimilar = const [];
  List<ConcertEvent> _concerts = const [];
  PageController? _songsPageCtrl;
  double _songsFraction = 0.90;
  bool _loadingPrimary = true;

  PageController _ensureSongsController(AdaptiveLayout layout) {
    final target = layout.isTabletLandscape
        ? 0.33
        : (layout.isWidePortrait || layout.isShortLandscape ? 0.48 : 0.90);
    if (_songsPageCtrl == null || (_songsFraction - target).abs() > 0.01) {
      final oldPage = _songsPageCtrl?.hasClients == true
          ? (_songsPageCtrl!.page?.round() ?? 0)
          : 0;
      _songsPageCtrl?.dispose();
      _songsFraction = target;
      _songsPageCtrl = PageController(
        initialPage: oldPage,
        viewportFraction: target,
      );
    }
    return _songsPageCtrl!;
  }

  @override
  void dispose() {
    _songsPageCtrl?.dispose();
    super.dispose();
  }

  bool get _isUnowned =>
      widget.artist.isUnowned || widget.artist.id.startsWith('unowned_');

  @override
  void initState() {
    super.initState();
    unawaited(_loadPrimary());
    unawaited(_loadDiscovery());
  }

  Future<void> _loadPrimary() async {
    final jf = ref.read(jellyfinClientProvider);
    final disc = ref.read(discoveryServiceProvider);
    try {
      if (_isUnowned) {
        final tracksFuture = disc.getUnownedArtistTopTracks(widget.artist);
        final simFuture = disc.getUnownedRelatedArtists(widget.artist);
        final tracks = await tracksFuture;
        final sim = await simFuture;
        if (!mounted) return;
        setState(() {
          _tracks = tracks;
          _jfSimilar = sim;
          _loadingPrimary = false;
        });
      } else {
        final tracksFuture = jf.getArtistTopTracks(widget.artist.id);
        final albumsFuture = jf.getArtistAlbums(widget.artist.id);
        final simFuture = jf.getSimilarArtists(widget.artist.id);
        final tracks = await tracksFuture;
        final albums = await albumsFuture;
        final sim = await simFuture;
        if (!mounted) return;
        setState(() {
          _tracks = tracks;
          _ownedAlbums = albums;
          _jfSimilar = sim;
          _loadingPrimary = false;
        });
      }
    } catch (e) {
      AppLogger.instance.log('Artist primary load failed: $e', level: 'W');
      if (mounted) setState(() => _loadingPrimary = false);
    }
  }

  Future<void> _loadDiscovery() async {
    final disc = ref.read(discoveryServiceProvider);
    try {
      if (_isUnowned) {
        final albumsFuture = disc.searchAlbumsForArtist(
          widget.artist.name,
          unownedArtistId: widget.artist.id,
        );
        final concertsFuture = disc.fetchUpcomingConcerts(widget.artist.name);
        final albums = await albumsFuture;
        final concerts = await concertsFuture;
        if (!mounted) return;
        setState(() {
          _discoveredAlbums = albums;
          _concerts = concerts;
        });
      } else {
        final albumsFuture = disc.searchAlbumsForArtist(widget.artist.name);
        final simFuture = disc.getRelatedArtistsForName(widget.artist.name);
        final concertsFuture = disc.fetchUpcomingConcerts(widget.artist.name);
        final albums = await albumsFuture;
        final sim = await simFuture;
        final concerts = await concertsFuture;
        if (!mounted) return;
        setState(() {
          _discoveredAlbums = albums;
          _discSimilar = sim;
          _concerts = concerts;
        });
      }
    } catch (e) {
      AppLogger.instance.log('Artist discovery load failed: $e', level: 'D');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final ownedArtists =
        ref.watch(artistsProvider).value ?? const <ArtistItem>[];
    final scheme = Theme.of(context).colorScheme;
    final artScheme = ref
        .watch(
          albumArtSchemeProvider((
            url: widget.artist.artworkUrl,
            brightness: Theme.of(context).brightness,
          )),
        )
        .value;
    final headerTint =
        artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        scheme.primaryContainer.withValues(alpha: 0.35);

    final seenSimNames = <String>{widget.artist.name.toLowerCase()};
    final similarArtists = <ArtistItem>[];
    for (final a in [..._jfSimilar, ..._discSimilar]) {
      if (seenSimNames.add(a.name.toLowerCase())) {
        similarArtists.add(a);
      }
    }

    final discoveredByTitle = <String, AlbumItem>{
      for (final a in _discoveredAlbums) a.title.toLowerCase(): a,
    };
    final taggedOwned = _ownedAlbums.map((a) {
      final discMatch = discoveredByTitle[a.title.toLowerCase()];
      final inferredType =
          discMatch?.recordType ?? (a.trackCount == 1 ? 'single' : null);
      return inferredType != null ? a.copyWith(recordType: inferredType) : a;
    }).toList();
    final ownedTitles = taggedOwned.map((a) => a.title.toLowerCase()).toSet();
    final unownedAlbums = _discoveredAlbums
        .where((a) => !ownedTitles.contains(a.title.toLowerCase()))
        .toList();
    final allReleases = [...taggedOwned, ...unownedAlbums];
    final albums = allReleases.where((a) => !a.isSingleOrEp).toList();
    final singlesAndEps = allReleases.where((a) => a.isSingleOrEp).toList();

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    final scrollView = CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 248 + 80 * (textScale - 1.0),
            pinned: true,
            backgroundColor: liquidGlass ? AppTheme.transparent : null,
            surfaceTintColor: liquidGlass ? AppTheme.transparent : null,
            leading: LiquidGlassBackButton(enabled: liquidGlass),
            actions: [
              LiquidGlassIconButton(
                enabled: liquidGlass,
                icon: Icons.open_in_new_rounded,
                tooltip: l10n.commonOpenInAnotherApp,
                onPressed: () =>
                    showOpenInAnotherAppSheet(context, widget.artist.name),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: liquidGlass
                    ? null
                    : BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [headerTint, scheme.surface],
                        ),
                      ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 44, 20, 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          button: true,
                          label: l10n.artistViewImageSemantics,
                          child: GestureDetector(
                            onTap: () => showFullScreenArtwork(
                              context,
                              url: widget.artist.artworkUrl,
                              title: widget.artist.name,
                            ),
                            child: GrayscaleIf(
                              enabled: _isUnowned,
                              child: ArtworkImage(
                                url: highResArtworkUrl(
                                  widget.artist.artworkUrl,
                                ),
                                size: 112,
                                circular: true,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.artist.name,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: _isUnowned
                  ? Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _FollowArtistButton(
                          artistName: widget.artist.name,
                          artistId: _isUnowned ? null : widget.artist.id,
                        ),
                        MediaRequestButton(
                          title: widget.artist.name,
                          artist: widget.artist.name,
                          kind: 'artist',
                          externalId: widget.artist.id,
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: LiquidGlassButton(
                            enabled: liquidGlass,
                            expand: true,
                            onPressed: _tracks.isEmpty
                                ? null
                                : () => unawaited(
                                    ref
                                        .read(audioHandlerProvider)
                                        .playQueue(_tracks),
                                  ),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(l10n.artistPlayTopSongs),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _FollowArtistButton(
                          artistName: widget.artist.name,
                          artistId: _isUnowned ? null : widget.artist.id,
                        ),
                      ],
                    ),
            ),
          ),
          if (_loadingPrimary &&
              _tracks.isEmpty &&
              albums.isEmpty &&
              singlesAndEps.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else
            SliverPadding(
              padding: EdgeInsets.only(
                bottom:
                    AppSpacing.playerBottomClearance +
                    MediaQuery.paddingOf(context).bottom,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (_tracks.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(
                        l10n.commonSongs,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 224 + 84 * (textScale - 1.0),
                      child: PageView.builder(
                        controller: _ensureSongsController(
                          AdaptiveLayout.of(context),
                        ),
                        padEnds: false,
                        itemCount: (_tracks.length / 3).ceil(),
                        itemBuilder: (context, pageIdx) {
                          final start = pageIdx * 3;
                          final end = (start + 3).clamp(0, _tracks.length);
                          final pageTracks = _tracks.sublist(start, end);
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Column(
                              children: [
                                for (final t in pageTracks)
                                  MediaTrackTile(
                                    track: t,
                                    subtitle: t.album ?? t.artist,
                                    enableSwipeActions: false,
                                    onTap: () =>
                                        unawaited(playTrackWithRadio(ref, t)),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  if (albums.isNotEmpty)
                    _ArtistReleaseCarousel(
                      title: l10n.commonAlbums,
                      releases: albums,
                    ),
                  if (singlesAndEps.isNotEmpty)
                    _ArtistReleaseCarousel(
                      title: l10n.artistSinglesAndEps,
                      releases: singlesAndEps,
                    ),
                  _ArtistConcertsSection(
                    artistName: widget.artist.name,
                    concerts: _concerts,
                    liquidGlass: liquidGlass,
                  ),
                  if (similarArtists.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                      child: Text(
                        l10n.artistSimilarArtists,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 98 + 52 * textScale,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: similarArtists.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 14),
                        itemBuilder: (context, i) {
                          final sim = similarArtists[i];
                          final ownedMatch = ownedArtists
                              .where(
                                (a) =>
                                    a.id == sim.id ||
                                    a.name.toLowerCase() ==
                                        sim.name.toLowerCase(),
                              )
                              .firstOrNull;
                          final hasMusic =
                              ownedMatch != null ||
                              (ownedArtists.isEmpty && sim.isOwned);
                          final targetArtist = ownedMatch ?? sim;
                          return GrayscaleIf(
                            enabled: !hasMusic,
                            child: Semantics(
                              button: true,
                              label: sim.name,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => unawaited(
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => ArtistDetailScreen(
                                        artist: targetArtist,
                                      ),
                                    ),
                                  ),
                                ),
                                child: SizedBox(
                                  width: 108,
                                  child: Column(
                                    children: [
                                      ArtworkImage(
                                        url: sim.artworkUrl,
                                        size: 98,
                                        circular: true,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        sim.name,
                                        maxLines: 2,
                                        textAlign: TextAlign.center,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ]),
              ),
            ),
        ],
      );
    return Scaffold(
      body: liquidGlass
          ? DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.45, 0.80, 1.0],
                  colors: [
                    headerTint,
                    headerTint.withValues(alpha: 0.35),
                    scheme.surface.withValues(alpha: 0.94),
                    scheme.surface,
                  ],
                ),
              ),
              child: scrollView,
            )
          : scrollView,
    );
  }
}

class _ArtistReleaseCarousel extends StatelessWidget {
  const _ArtistReleaseCarousel({required this.title, required this.releases});

  final String title;
  final List<AlbumItem> releases;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        SizedBox(
          height: 144 + 61 * textScale,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: releases.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final album = releases[i];
              final isUnowned = album.isUnownedAlbum;
              final tag = 'artist_album_${album.id}';
              final metaParts = <String>[
                if (album.year != null) '${album.year}',
                if (album.isSingleOrEp && album.releaseTypeLabel != null)
                  album.releaseTypeLabel!,
                if (isUnowned) l10nOf(context).artistNotInLibrary,
              ];
              return GrayscaleIf(
                enabled: isUnowned,
                child: Semantics(
                  button: true,
                  label: album.title,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => unawaited(
                      Navigator.push(
                        context,
                        buildZoomFadeRoute(
                          AlbumDetailScreen(album: album, heroTag: tag),
                        ),
                      ),
                    ),
                    child: SizedBox(
                      width: 144,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Hero(
                            tag: tag,
                            child: ArtworkImage(
                              url: album.artworkUrl,
                              size: 144,
                              radius: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            album.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (metaParts.isNotEmpty)
                            Text(
                              metaParts.join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FollowArtistButton extends ConsumerWidget {
  const _FollowArtistButton({required this.artistName, this.artistId});
  final String artistName;
  final String? artistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final followed = ref.watch(followedArtistsProvider);
    final lower = artistName.trim().toLowerCase();
    final isFollowing = followed.any((a) => a.trim().toLowerCase() == lower);
    if (isFollowing) {
      return LiquidGlassButton(
        enabled: liquidGlass,
        style: LiquidGlassButtonStyle.tonal,
        onPressed: () => unawaited(
          ref
              .read(followedArtistsProvider.notifier)
              .toggle(artistName, artistId: artistId),
        ),
        icon: const Icon(Icons.favorite_rounded, size: 18),
        label: Text(l10n.artistFavorited),
      );
    }
    return LiquidGlassButton(
      enabled: liquidGlass,
      style: LiquidGlassButtonStyle.outlined,
      onPressed: () => unawaited(
        ref
            .read(followedArtistsProvider.notifier)
            .toggle(artistName, artistId: artistId),
      ),
      icon: const Icon(Icons.favorite_border_rounded, size: 18),
      label: Text(l10n.playerFavorite),
    );
  }
}

class _ArtistConcertsSection extends StatelessWidget {
  const _ArtistConcertsSection({
    required this.artistName,
    required this.concerts,
    required this.liquidGlass,
  });

  final String artistName;
  final List<ConcertEvent> concerts;
  final bool liquidGlass;

  static const _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final q = Uri.encodeQueryComponent(artistName);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.artistUpcomingConcerts,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (concerts.isNotEmpty) ...[
            for (final ev in concerts)
              LiquidGlassCard(
                enabled: liquidGlass,
                enableBlur: false,
                radius: 14,
                fallbackColor: Theme.of(context).cardTheme.color,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _months[(ev.date.month - 1).clamp(0, 11)],
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        Text(
                          '${ev.date.day}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  title: Text(
                    ev.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    [
                      if (ev.venue != null && ev.venue!.isNotEmpty) ev.venue!,
                      if (ev.city != null && ev.city!.isNotEmpty) ev.city!,
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => unawaited(
                    ExternalLinks.launch(
                      ev.url ??
                          'https://www.google.com/search?q=${Uri.encodeQueryComponent('$artistName ${ev.title} tickets')}',
                    ),
                  ),
                ),
              ),
          ] else
            Text(
              l10n.artistCheckTourDates(artistName),
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (liquidGlass)
                LiquidGlassPill(
                  label: 'Bandsintown',
                  icon: Icons.confirmation_number_outlined,
                  selected: false,
                  enableBlur: false,
                  onTap: () {
                    final slug = artistName
                        .toLowerCase()
                        .trim()
                        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
                        .replaceAll(RegExp(r'^-|-$'), '');
                    unawaited(
                      ExternalLinks.launch(
                        slug.isNotEmpty
                            ? 'https://www.bandsintown.com/$slug'
                            : 'https://www.bandsintown.com/',
                      ),
                    );
                  },
                )
              else
                ActionChip(
                  avatar: const Icon(
                    Icons.confirmation_number_outlined,
                    size: 17,
                  ),
                  label: const Text('Bandsintown'),
                  onPressed: () {
                    final slug = artistName
                        .toLowerCase()
                        .trim()
                        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
                        .replaceAll(RegExp(r'^-|-$'), '');
                    unawaited(
                      ExternalLinks.launch(
                        slug.isNotEmpty
                            ? 'https://www.bandsintown.com/$slug'
                            : 'https://www.bandsintown.com/',
                      ),
                    );
                  },
                ),
              if (liquidGlass)
                LiquidGlassPill(
                  label: 'Songkick',
                  icon: Icons.music_note_rounded,
                  selected: false,
                  enableBlur: false,
                  onTap: () => unawaited(
                    ExternalLinks.launch(
                      'https://www.songkick.com/search?query=$q',
                    ),
                  ),
                )
              else
                ActionChip(
                  avatar: const Icon(Icons.music_note_rounded, size: 17),
                  label: const Text('Songkick'),
                  onPressed: () => unawaited(
                    ExternalLinks.launch(
                      'https://www.songkick.com/search?query=$q',
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
