import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/discovery/discovery_service.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../theme/adaptive_layout.dart';
import '../../widgets/app_routes.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/external_links.dart';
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
        final results = await Future.wait([
          disc.getUnownedArtistTopTracks(widget.artist),
          disc.getUnownedRelatedArtists(widget.artist),
        ]);
        if (!mounted) return;
        setState(() {
          _tracks = results[0] as List<AudioTrack>;
          _jfSimilar = results[1] as List<ArtistItem>;
          _loadingPrimary = false;
        });
      } else {
        final results = await Future.wait([
          jf.getArtistTopTracks(widget.artist.id),
          jf.getArtistAlbums(widget.artist.id),
          jf.getSimilarArtists(widget.artist.id),
        ]);
        if (!mounted) return;
        setState(() {
          _tracks = results[0] as List<AudioTrack>;
          _ownedAlbums = results[1] as List<AlbumItem>;
          _jfSimilar = results[2] as List<ArtistItem>;
          _loadingPrimary = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingPrimary = false);
    }
  }

  Future<void> _loadDiscovery() async {
    final disc = ref.read(discoveryServiceProvider);
    try {
      if (_isUnowned) {
        final results = await Future.wait([
          disc.searchAlbumsForArtist(
            widget.artist.name,
            unownedArtistId: widget.artist.id,
          ),
          disc.fetchUpcomingConcerts(widget.artist.name),
        ]);
        if (!mounted) return;
        setState(() {
          _discoveredAlbums = results[0] as List<AlbumItem>;
          _concerts = results[1] as List<ConcertEvent>;
        });
      } else {
        final results = await Future.wait([
          disc.searchAlbumsForArtist(widget.artist.name),
          disc.getRelatedArtistsForName(widget.artist.name),
          disc.fetchUpcomingConcerts(widget.artist.name),
        ]);
        if (!mounted) return;
        setState(() {
          _discoveredAlbums = results[0] as List<AlbumItem>;
          _discSimilar = results[1] as List<ArtistItem>;
          _concerts = results[2] as List<ConcertEvent>;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final ownedArtists =
        ref.watch(artistsProvider).value ?? const <ArtistItem>[];
    final scheme = Theme.of(context).colorScheme;
    final artScheme =
        ref.watch(albumArtSchemeProvider(widget.artist.artworkUrl)).value;
    final headerTint = artScheme?.primaryContainer.withValues(alpha: 0.55) ??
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

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 248,
            pinned: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.open_in_new_rounded),
                tooltip: 'Open in another app',
                onPressed: () => showOpenInAnotherAppSheet(
                  context,
                  widget.artist.name,
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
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
                        GestureDetector(
                          onTap: () => showFullScreenArtwork(
                            context,
                            url: widget.artist.artworkUrl,
                            title: widget.artist.name,
                          ),
                          child: GrayscaleIf(
                            enabled: _isUnowned,
                            child: ArtworkImage(
                              url: highResArtworkUrl(widget.artist.artworkUrl),
                              size: 112,
                              circular: true,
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
                        Builder(
                          builder: (context) {
                            ref.watch(mediaRequestsProvider);
                            final isRequested = ref
                                    .read(mediaRequestsProvider.notifier)
                                    .findMatch(
                                      externalId: widget.artist.id,
                                      title: widget.artist.name,
                                      artist: widget.artist.name,
                                    ) !=
                                null;
                            void onTap() => toggleMediaRequest(
                                  context,
                                  ref,
                                  title: widget.artist.name,
                                  artist: widget.artist.name,
                                  kind: 'artist',
                                  externalId: widget.artist.id,
                                );
                            if (isRequested) {
                              return FilledButton.tonalIcon(
                                onPressed: onTap,
                                icon: const Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                ),
                                label: const Text('Requested'),
                              );
                            }
                            return FilledButton.icon(
                              onPressed: onTap,
                              icon: const Icon(
                                Icons.add_circle_outline_rounded,
                                size: 18,
                              ),
                              label: const Text('Request'),
                            );
                          },
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _tracks.isEmpty
                                ? null
                                : () => ref
                                    .read(audioHandlerProvider)
                                    .playQueue(_tracks),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play Top Songs'),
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
              padding: const EdgeInsets.only(bottom: 150),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (_tracks.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(
                        'Songs',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 224,
                      child: PageView.builder(
                        controller:
                            _ensureSongsController(AdaptiveLayout.of(context)),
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
                                    onTap: () => unawaited(
                                      playTrackWithRadio(ref, t),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  if (albums.isNotEmpty)
                    _ArtistReleaseCarousel(title: 'Albums', releases: albums),
                  if (singlesAndEps.isNotEmpty)
                    _ArtistReleaseCarousel(
                      title: 'Singles & EPs',
                      releases: singlesAndEps,
                    ),
                  _ArtistConcertsSection(
                    artistName: widget.artist.name,
                    concerts: _concerts,
                  ),
                  if (similarArtists.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 20, 16, 10),
                      child: Text(
                        'Similar Artists',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 150,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: similarArtists.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 14),
                        itemBuilder: (context, i) {
                          final sim = similarArtists[i];
                          final ownedMatch =
                              ownedArtists.cast<ArtistItem?>().firstWhere(
                                    (a) =>
                                        a!.id == sim.id ||
                                        a.name.toLowerCase() ==
                                            sim.name.toLowerCase(),
                                    orElse: () => null,
                                  );
                          final hasMusic = ownedMatch != null ||
                              (ownedArtists.isEmpty && sim.isOwned);
                          final targetArtist = ownedMatch ?? sim;
                          return GrayscaleIf(
                            enabled: !hasMusic,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      ArtistDetailScreen(artist: targetArtist),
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
                          );
                        },
                      ),
                    ),
                  ],
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class _ArtistReleaseCarousel extends StatelessWidget {
  const _ArtistReleaseCarousel({
    required this.title,
    required this.releases,
  });

  final String title;
  final List<AlbumItem> releases;

  @override
  Widget build(BuildContext context) {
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
          height: 205,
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
                if (isUnowned) 'Not in library',
              ];
              return GrayscaleIf(
                enabled: isUnowned,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.push(
                    context,
                    buildZoomFadeRoute(
                      AlbumDetailScreen(album: album, heroTag: tag),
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
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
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
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FollowArtistButton extends ConsumerWidget {
  const _FollowArtistButton({
    required this.artistName,
    this.artistId,
  });
  final String artistName;
  final String? artistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followed = ref.watch(followedArtistsProvider);
    final lower = artistName.trim().toLowerCase();
    final isFollowing = followed.any((a) => a.trim().toLowerCase() == lower);
    if (isFollowing) {
      return FilledButton.tonalIcon(
        onPressed: () => ref
            .read(followedArtistsProvider.notifier)
            .toggle(artistName, artistId: artistId),
        icon: const Icon(Icons.favorite_rounded, size: 18),
        label: const Text('Favorited'),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => ref
          .read(followedArtistsProvider.notifier)
          .toggle(artistName, artistId: artistId),
      icon: const Icon(Icons.favorite_border_rounded, size: 18),
      label: const Text('Favorite'),
    );
  }
}


class _ArtistConcertsSection extends StatelessWidget {
  const _ArtistConcertsSection({
    required this.artistName,
    required this.concerts,
  });

  final String artistName;
  final List<ConcertEvent> concerts;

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
    final scheme = Theme.of(context).colorScheme;
    final q = Uri.encodeQueryComponent(artistName);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Upcoming Concerts',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (concerts.isNotEmpty) ...[
            for (final ev in concerts)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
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
                  onTap: () => ExternalLinks.launch(
                    ev.url ??
                        'https://www.google.com/search?q=${Uri.encodeQueryComponent('$artistName ${ev.title} tickets')}',
                  ),
                ),
              ),
          ] else
            Text(
              'Check tour dates for $artistName:',
              style: TextStyle(
                fontSize: 13,
                color: scheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.confirmation_number_outlined, size: 17),
                label: const Text('Bandsintown'),
                onPressed: () {
                  final slug = artistName
                      .toLowerCase()
                      .trim()
                      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
                      .replaceAll(RegExp(r'^-|-$'), '');
                  ExternalLinks.launch(
                    slug.isNotEmpty
                        ? 'https://www.bandsintown.com/$slug'
                        : 'https://www.bandsintown.com/',
                  );
                },
              ),
              ActionChip(
                avatar: const Icon(Icons.music_note_rounded, size: 17),
                label: const Text('Songkick'),
                onPressed: () => ExternalLinks.launch(
                  'https://www.songkick.com/search?query=$q',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
