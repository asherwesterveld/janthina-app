import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/external_links.dart';
import 'author_detail_screen.dart';

class AudiobookDetailView extends ConsumerStatefulWidget {
  const AudiobookDetailView({super.key, required this.book, this.heroTag});

  final AlbumItem book;
  final String? heroTag;

  @override
  ConsumerState<AudiobookDetailView> createState() =>
      _AudiobookDetailViewState();
}

class _AudiobookDetailViewState extends ConsumerState<AudiobookDetailView> {
  AudiobookDetails? _details;
  List<Map<String, dynamic>> _bookmarks = const [];
  bool _loading = true;
  bool _overviewExpanded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDetails());
    unawaited(_loadBookmarks());
  }

  Future<void> _loadBookmarks() async {
    try {
      final rows = await ref
          .read(libraryDbProvider)
          .getBookmarks(widget.book.id);
      if (mounted) setState(() => _bookmarks = rows);
    } catch (e) {
      AppLogger.instance.log('Load audiobook bookmarks failed: $e', level: 'W');
    }
  }

  Future<void> _loadDetails() async {
    final dlState = ref.read(downloadsProvider);
    final dlTracks = dlState.items.values
        .where(
          (d) =>
              d.kind == MediaKind.audiobook &&
              (d.albumId == widget.book.id || d.trackId == widget.book.id),
        )
        .map((d) => d.toAudioTrack())
        .toList();

    if (ref.read(settingsProvider).offlineMode) {
      if (mounted) {
        setState(() {
          _details = AudiobookDetails(
            book: widget.book,
            tracks: dlTracks,
            resumePosition: widget.book.resumePosition,
            totalDuration: widget.book.duration,
          );
          _loading = false;
        });
      }
      return;
    }

    try {
      final fetched = await ref
          .read(jellyfinClientProvider)
          .getAudiobookDetails(widget.book);
      if (fetched.tracks.isNotEmpty) {
        unawaited(ref.read(libraryDbProvider).upsertTracks(fetched.tracks));
      }
      if (mounted) {
        setState(() {
          _details = fetched;
          _loading = false;
        });
      }
    } catch (e) {
      AppLogger.instance.log('Load audiobook details failed: $e', level: 'W');
      if (mounted) {
        setState(() {
          _details = AudiobookDetails(
            book: widget.book,
            tracks: dlTracks,
            resumePosition: widget.book.resumePosition,
            totalDuration: widget.book.duration,
          );
          _loading = false;
        });
      }
    }
  }

  String _formatHumanDuration(Duration d) {
    if (d <= Duration.zero) return '';
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60);
    if (hours > 0 && mins > 0) return '$hours hr $mins min';
    if (hours > 0) return '$hours hr';
    if (mins > 0) return '$mins min';
    return '${d.inSeconds} sec';
  }

  String _formatSize(int bytes) {
    if (bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1024) {
      return '${(mb / 1024).toStringAsFixed(2)} GB';
    }
    return '${mb.toStringAsFixed(2)} MB';
  }

  Future<void> _playBook(
    List<AudioTrack> tracks, {
    bool fromStart = false,
  }) async {
    if (tracks.isEmpty) return;
    if (fromStart) {
      final db = ref.read(libraryDbProvider);
      await db.saveResumePosition(tracks.first.id, Duration.zero);
      if (tracks.first.id != widget.book.id) {
        await db.saveResumePosition(widget.book.id, Duration.zero);
      }
    }
    await ref
        .read(audioHandlerProvider)
        .playQueue(tracks, startPosition: fromStart ? Duration.zero : null);
  }

  Future<void> _playChapter(
    List<AudioTrack> tracks,
    AudiobookChapter chapter,
  ) async {
    if (tracks.isEmpty) return;
    final handler = ref.read(audioHandlerProvider);
    if (chapter.trackIndex != null) {
      await handler.playQueue(tracks, initialIndex: chapter.trackIndex!);
      return;
    }
    final currentId = ref.read(playbackProvider).currentTrack?.id;
    if (currentId != tracks.first.id) {
      await handler.playQueue(tracks);
    }
    await handler.seek(chapter.start);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final artScheme = ref
        .watch(albumArtSchemeProvider(widget.book.artworkUrl))
        .value;
    final headerTint =
        artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        scheme.primaryContainer.withValues(alpha: 0.35);

    final details =
        _details ??
        AudiobookDetails(
          book: widget.book,
          resumePosition: widget.book.resumePosition,
          totalDuration: widget.book.duration,
        );
    final book = details.book;
    final tracks = details.tracks;
    final allDownloaded =
        tracks.isNotEmpty &&
        ref.watch(
          downloadsProvider.select(
            (s) => tracks.every((t) => s.isDownloaded(t.id)),
          ),
        );
    final anyDownloading = ref.watch(
      downloadProgressProvider.select(
        (m) => tracks.any((t) => m.containsKey(t.id)),
      ),
    );

    final totalMs = details.totalDuration.inMilliseconds;
    final resumeMs = details.resumePosition.inMilliseconds;
    final hasProgress = totalMs > 0 && resumeMs > 0;
    final progress = hasProgress ? (resumeMs / totalMs).clamp(0.0, 1.0) : 0.0;
    final remaining = details.totalDuration - details.resumePosition;

    void startDownload() {
      if (tracks.isEmpty) return;
      final cap = ref.read(settingsProvider).smartDownloadCapMb;
      unawaited(
        ref.read(downloadManagerProvider).downloadTracks(tracks, maxCapMb: cap),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.downloadingBookToast(book.title))),
      );
    }

    final metadataRows = <(String, String)>[
      if (details.narrators.isNotEmpty)
        (l10n.infoNarratorsLabel, details.narrators.join(', ')),
      if (book.year != null) (l10n.bookPublishYear, '${book.year}'),
      if (details.publisher != null && details.publisher!.isNotEmpty)
        (l10n.infoPublisherLabel, details.publisher!),
      if (details.genres.isNotEmpty)
        (l10n.detailsGenresLabel, details.genres.join(', ')),
      if (details.tags.isNotEmpty)
        (l10n.bookTagsLabel, details.tags.join(', ')),
      if (details.language != null && details.language!.isNotEmpty)
        (l10n.infoLanguageLabel, details.language!),
      if (details.totalDuration > Duration.zero)
        (l10n.infoDurationLabel, _formatHumanDuration(details.totalDuration)),
      if (details.sizeBytes > 0)
        (l10n.infoSizeLabel, _formatSize(details.sizeBytes)),
    ];

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340 + 96 * (textScale - 1.0),
            pinned: true,
            actions: [
              if (tracks.isNotEmpty)
                IconButton(
                  icon: anyDownloading
                      ? const Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            Icon(Icons.close_rounded, size: 12),
                          ],
                        )
                      : Icon(
                          allDownloaded
                              ? Icons.download_done_rounded
                              : Icons.download_for_offline_outlined,
                          color: allDownloaded ? scheme.primary : null,
                        ),
                  style: allDownloaded
                      ? IconButton.styleFrom(
                          backgroundColor: scheme.primary.withValues(
                            alpha: 0.18,
                          ),
                        )
                      : null,
                  tooltip: anyDownloading
                      ? l10n.downloadCancelTooltip
                      : (allDownloaded
                            ? l10n.downloadedLabel
                            : l10n.downloadBookTooltip),
                  onPressed: allDownloaded
                      ? null
                      : anyDownloading
                      ? () {
                          unawaited(
                            ref
                                .read(downloadManagerProvider)
                                .cancelDownloads(tracks.map((t) => t.id)),
                          );
                          showAppToast(
                            context,
                            ref,
                            l10n.downloadCancelledToast,
                          );
                        }
                      : startDownload,
                ),
              IconButton(
                icon: const Icon(Icons.open_in_new_rounded),
                tooltip: l10n.commonOpenInAnotherApp,
                onPressed: () => showOpenInAnotherAppSheet(
                  context,
                  '${book.title} ${book.artist}',
                  kind: MediaKind.audiobook,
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
                        Hero(
                          tag: widget.heroTag ?? 'album_art_${book.id}',
                          child: Semantics(
                            button: true,
                            label: l10n.bookViewCoverSemantics,
                            child: GestureDetector(
                              onTap: () => showFullScreenArtwork(
                                context,
                                url: book.artworkUrl,
                                title: book.title,
                                kind: MediaKind.audiobook,
                              ),
                              child: ArtworkImage(
                                url: highResArtworkUrl(book.artworkUrl),
                                size: 164,
                                radius: 12,
                                kind: MediaKind.audiobook,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          book.title,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Semantics(
                          button: book.artist.trim().isNotEmpty,
                          label: l10n.audiobookByAuthor(book.artist),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: book.artist.trim().isNotEmpty
                                ? () => unawaited(
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => AuthorDetailScreen(
                                          authorName: book.artist,
                                          authorId: book.artistId,
                                        ),
                                      ),
                                    ),
                                  )
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Text(
                                l10n.audiobookByAuthor(book.artist),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 160),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (hasProgress) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                l10n.bookYourProgress((progress * 100).round()),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            if (remaining > Duration.zero) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  l10n.bookRemainingDuration(
                                    _formatHumanDuration(remaining),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Row(
                  children: [
                    if (hasProgress) ...[
                      Expanded(
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: tracks.isEmpty
                              ? null
                              : () => _playBook(tracks, fromStart: true),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.replay_rounded, size: 17),
                                const SizedBox(width: 4),
                                Text(l10n.bookStartFromBeginning),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      flex: hasProgress ? 2 : 3,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: tracks.isEmpty
                            ? null
                            : () => _playBook(tracks),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          hasProgress
                              ? (remaining > Duration.zero
                                    ? l10n.bookResumeWithRemaining(
                                        _formatHumanDuration(remaining),
                                      )
                                    : l10n.bookResume)
                              : l10n.commonListen,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: () async {
                          final isFinished =
                              totalMs > 0 && resumeMs >= totalMs - 5000;
                          final targetPos = isFinished
                              ? Duration.zero
                              : details.totalDuration;
                          final targetId = tracks.isNotEmpty
                              ? tracks.first.id
                              : book.id;
                          await ref
                              .read(libraryDbProvider)
                              .saveResumePosition(targetId, targetPos);
                          if (targetId != book.id) {
                            await ref
                                .read(libraryDbProvider)
                                .saveResumePosition(book.id, targetPos);
                          }
                          if (mounted) {
                            setState(() {
                              _details = AudiobookDetails(
                                book: book,
                                tracks: tracks,
                                chapters: details.chapters,
                                overview: details.overview,
                                narrators: details.narrators,
                                publisher: details.publisher,
                                genres: details.genres,
                                tags: details.tags,
                                language: details.language,
                                sizeBytes: details.sizeBytes,
                                resumePosition: targetPos,
                                totalDuration: details.totalDuration,
                              );
                            });
                          }
                        },
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                (totalMs > 0 && resumeMs >= totalMs - 5000)
                                    ? Icons.check_circle_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 17,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                (totalMs > 0 && resumeMs >= totalMs - 5000)
                                    ? l10n.tilePlayed
                                    : l10n.bookMarkButton,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_loading && _details == null) ...[
                  const SizedBox(height: 28),
                  const Center(child: CircularProgressIndicator()),
                ] else ...[
                  if (details.overview != null &&
                      details.overview!.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      alignment: Alignment.topLeft,
                      child: Text(
                        details.overview!,
                        maxLines: _overviewExpanded ? null : 4,
                        overflow: _overviewExpanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: scheme.onSurface.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(48, 48),
                          tapTargetSize: MaterialTapTargetSize.padded,
                        ),
                        onPressed: () => setState(
                          () => _overviewExpanded = !_overviewExpanded,
                        ),
                        child: Text(
                          _overviewExpanded
                              ? l10n.bookShowLess
                              : l10n.bookReadMore,
                        ),
                      ),
                    ),
                  ],
                  if (metadataRows.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    for (final row in metadataRows)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                row.$1.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: Text(
                                row.$2,
                                style: const TextStyle(fontSize: 13.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (details.chapters.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: ExpansionTile(
                        title: Row(
                          children: [
                            Text(
                              l10n.bookChaptersHeading,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${details.chapters.length}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        children: [
                          for (var i = 0; i < details.chapters.length; i++)
                            ListTile(
                              dense: true,
                              leading: SizedBox(
                                width: 28,
                                child: Text(
                                  '${i + 1}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              title: Text(
                                details.chapters[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: details.chapters[i].duration != null
                                  ? Text(
                                      formatDuration(
                                        details.chapters[i].duration!,
                                      ),
                                      style: const TextStyle(fontSize: 12),
                                    )
                                  : null,
                              trailing: details.chapters[i].trackIndex == null
                                  ? Text(
                                      formatDuration(details.chapters[i].start),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    )
                                  : null,
                              onTap: () =>
                                  _playChapter(tracks, details.chapters[i]),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (_bookmarks.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: ExpansionTile(
                        title: Row(
                          children: [
                            Text(
                              l10n.bookBookmarksHeading,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${_bookmarks.length}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        children: [
                          for (final bm in _bookmarks)
                            ListTile(
                              dense: true,
                              leading: Icon(
                                Icons.bookmark_rounded,
                                size: 18,
                                color: scheme.primary,
                              ),
                              title: Text(
                                (bm['note'] as String?)?.isNotEmpty == true
                                    ? bm['note'] as String
                                    : l10n.bookmarkDefaultNote,
                              ),
                              trailing: Text(
                                formatDuration(
                                  Duration(
                                    milliseconds:
                                        (bm['positionMs'] as int?) ?? 0,
                                  ),
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              onTap: tracks.isEmpty
                                  ? null
                                  : () async {
                                      final pos = Duration(
                                        milliseconds:
                                            (bm['positionMs'] as int?) ?? 0,
                                      );
                                      final handler = ref.read(
                                        audioHandlerProvider,
                                      );
                                      await handler.playQueue(tracks);
                                      await handler.seek(pos);
                                    },
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
