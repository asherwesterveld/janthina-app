import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/media_track_tile.dart';

class PlaylistDetailScreen extends ConsumerStatefulWidget {
  const PlaylistDetailScreen({super.key, required this.playlist});

  final PlaylistItem playlist;

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  late Future<List<AudioTrack>> _tracksFuture;

  @override
  void initState() {
    super.initState();
    _tracksFuture =
        ref.read(jellyfinClientProvider).getPlaylistTracks(widget.playlist.id);
  }

  List<String> _collageUrls(List<AudioTrack> tracks) {
    final seenAlbums = <String>{};
    final urls = <String>[];
    for (final t in tracks) {
      final url = t.artworkUrl;
      if (url == null || url.isEmpty) continue;
      final key = (t.albumId?.isNotEmpty == true ? t.albumId! : url);
      if (seenAlbums.add(key)) {
        urls.add(url);
        if (urls.length == 4) break;
      }
    }
    return urls;
  }

  String _formatRuntime(List<AudioTrack> tracks) {
    final total = tracks.fold<Duration>(
      Duration.zero,
      (sum, t) => sum + t.duration,
    );
    if (total <= Duration.zero) return '';
    final h = total.inHours;
    final m = total.inMinutes.remainder(60);
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final currentTrackId =
        ref.watch(playbackProvider.select((s) => s.currentTrack?.id));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
    final scheme = Theme.of(context).colorScheme;

    return FutureBuilder<List<AudioTrack>>(
      future: _tracksFuture,
      builder: (context, snap) {
        final tracks = snap.data ?? const <AudioTrack>[];
        final isLoading = snap.connectionState == ConnectionState.waiting;
        final collage = _collageUrls(tracks);
        final tintSource = (widget.playlist.artworkUrl?.isNotEmpty == true)
            ? widget.playlist.artworkUrl
            : (collage.isNotEmpty ? collage.first : null);
        final artScheme = ref.watch(albumArtSchemeProvider(tintSource)).value;
        final headerTint = artScheme?.primaryContainer.withValues(alpha: 0.55) ??
            scheme.primaryContainer.withValues(alpha: 0.35);

        final allDownloaded = tracks.isNotEmpty &&
            ref.watch(
              downloadsProvider.select(
                (s) => tracks.every((t) => s.isDownloaded(t.id)),
              ),
            );
        final anyDownloading = tracks.isNotEmpty &&
            ref.watch(
              downloadProgressProvider.select(
                (m) => tracks.any((t) => m.containsKey(t.id)),
              ),
            );

        final runtime = _formatRuntime(tracks);
        final count = tracks.isNotEmpty
            ? tracks.length
            : (widget.playlist.trackCount ?? 0);
        final subtitle = [
          if (count > 0) '$count ${count == 1 ? 'track' : 'tracks'}',
          if (runtime.isNotEmpty) runtime,
        ].join(' • ');

        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 310,
                pinned: true,
                actions: [
                  if (tracks.isNotEmpty)
                    IconButton(
                      icon: anyDownloading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              allDownloaded
                                  ? Icons.download_done_rounded
                                  : Icons.download_for_offline_outlined,
                              color: allDownloaded ? scheme.primary : null,
                            ),
                      style: allDownloaded
                          ? IconButton.styleFrom(
                              backgroundColor:
                                  scheme.primary.withValues(alpha: 0.18),
                            )
                          : null,
                      tooltip:
                          allDownloaded ? 'Downloaded' : 'Download playlist',
                      onPressed: allDownloaded || anyDownloading
                          ? null
                          : () {
                              final cap =
                                  ref.read(settingsProvider).smartDownloadCapMb;
                              unawaited(
                                ref
                                    .read(downloadManagerProvider)
                                    .downloadTracks(tracks, maxCapMb: cap),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Downloading ${tracks.length} tracks...',
                                  ),
                                ),
                              );
                            },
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
                            if (widget.playlist.artworkUrl != null &&
                                widget.playlist.artworkUrl!.isNotEmpty)
                              GestureDetector(
                                onTap: () => showFullScreenArtwork(
                                  context,
                                  url: widget.playlist.artworkUrl,
                                  title: widget.playlist.name,
                                ),
                                child: ArtworkImage(
                                  url: highResArtworkUrl(
                                    widget.playlist.artworkUrl,
                                  ),
                                  size: 152,
                                  radius: 12,
                                ),
                              )
                            else if (collage.length >= 4)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 152,
                                  height: 152,
                                  child: GridView.count(
                                    crossAxisCount: 2,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    padding: EdgeInsets.zero,
                                    children: [
                                      for (final u in collage.take(4))
                                        ArtworkImage(
                                          url: u,
                                          size: 76,
                                          radius: 0,
                                        ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              ArtworkImage(
                                url: collage.isNotEmpty ? collage.first : null,
                                size: 152,
                                radius: 12,
                              ),
                            const SizedBox(height: 12),
                            Text(
                              widget.playlist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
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
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: tracks.isEmpty
                              ? null
                              : () => ref
                                  .read(audioHandlerProvider)
                                  .playQueue(tracks),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Play'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: tracks.isEmpty
                              ? null
                              : () {
                                  final shuffled = List<AudioTrack>.from(tracks)
                                    ..shuffle();
                                  ref
                                      .read(audioHandlerProvider)
                                      .playQueue(shuffled);
                                },
                          icon: const Icon(Icons.shuffle_rounded),
                          label: const Text('Shuffle'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (isLoading && tracks.isEmpty)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (tracks.isEmpty)
                SliverFillRemaining(
                  child: Center(
                    child: Text(
                      'This playlist is empty.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 150),
                  sliver: SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, i) {
                      final track = tracks[i];
                      return MediaTrackTile(
                        track: track,
                        isCurrent: currentTrackId == track.id,
                        isPlaying: isPlaying,
                        onTap: () => ref
                            .read(audioHandlerProvider)
                            .playQueue(tracks, initialIndex: i),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
