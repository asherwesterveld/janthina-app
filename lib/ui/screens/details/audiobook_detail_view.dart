import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/detail_shared_widgets.dart';
import '../../widgets/external_links.dart';
import '../../widgets/liquid_glass.dart';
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
    final handler = ref.read(audioHandlerProvider);
    if (fromStart) {
      final db = ref.read(libraryDbProvider);
      await db.saveResumePosition(tracks.first.id, Duration.zero);
      if (tracks.first.id != widget.book.id) {
        await db.saveResumePosition(widget.book.id, Duration.zero);
      }
      if (!mounted) return;
    }
    await handler.playQueue(
      tracks,
      startPosition: fromStart ? Duration.zero : null,
    );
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
    final liquidGlass = watchLiquidGlassUi(ref);
    final scheme = Theme.of(context).colorScheme;
    final artScheme = ref
        .watch(
          albumArtSchemeProvider((
            url: widget.book.artworkUrl,
            brightness: Theme.of(context).brightness,
          )),
        )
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

    final totalMs = details.totalDuration.inMilliseconds;
    final resumeMs = details.resumePosition.inMilliseconds;
    final hasProgress = totalMs > 0 && resumeMs > 0;
    final progress = hasProgress ? (resumeMs / totalMs).clamp(0.0, 1.0) : 0.0;
    final remaining = details.totalDuration - details.resumePosition;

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
        (l10n.infoDurationLabel, formatHumanDuration(details.totalDuration)),
      if (details.sizeBytes > 0)
        (l10n.infoSizeLabel, _formatSize(details.sizeBytes)),
    ];

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0);

    final scrollView = CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340 + 96 * (textScale - 1.0),
            pinned: true,
            backgroundColor: liquidGlass ? AppTheme.transparent : null,
            surfaceTintColor: liquidGlass ? AppTheme.transparent : null,
            leading: LiquidGlassBackButton(enabled: liquidGlass),
            actions: [
              if (liquidGlass && tracks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: LiquidGlassActionGroup(
                    enabled: true,
                    children: [
                      CollectionDownloadButton(
                        tracks: tracks,
                        downloadTooltip: l10n.downloadBookTooltip,
                        downloadingToastMessage: l10n.downloadingBookToast(
                          book.title,
                        ),
                        useLiquidGlass: true,
                        bare: true,
                      ),
                      LiquidGlassIconButton(
                        bare: true,
                        icon: Icons.open_in_new_rounded,
                        tooltip: l10n.commonOpenInAnotherApp,
                        onPressed: () => showOpenInAnotherAppSheet(
                          context,
                          '${book.title} ${book.artist}',
                          kind: MediaKind.audiobook,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                if (tracks.isNotEmpty)
                  CollectionDownloadButton(
                    tracks: tracks,
                    downloadTooltip: l10n.downloadBookTooltip,
                    downloadingToastMessage: l10n.downloadingBookToast(
                      book.title,
                    ),
                    useLiquidGlass: liquidGlass,
                  ),
                LiquidGlassIconButton(
                  enabled: liquidGlass,
                  icon: Icons.open_in_new_rounded,
                  tooltip: l10n.commonOpenInAnotherApp,
                  onPressed: () => showOpenInAnotherAppSheet(
                    context,
                    '${book.title} ${book.artist}',
                    kind: MediaKind.audiobook,
                  ),
                ),
              ],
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
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.playerBottomClearance +
                  MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (hasProgress) ...[
                  LiquidGlassCard(
                    enabled: liquidGlass,
                    enableBlur: false,
                    radius: 14,
                    padding: const EdgeInsets.all(14),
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
                                    formatHumanDuration(remaining),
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
                        child: LiquidGlassButton(
                          enabled: liquidGlass,
                          style: LiquidGlassButtonStyle.tonal,
                          expand: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          onPressed: tracks.isEmpty
                              ? null
                              : () => _playBook(tracks, fromStart: true),
                          icon: const Icon(Icons.replay_rounded, size: 17),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(l10n.bookStartFromBeginning),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      flex: hasProgress ? 2 : 3,
                      child: LiquidGlassButton(
                        enabled: liquidGlass,
                        expand: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        onPressed: tracks.isEmpty
                            ? null
                            : () => _playBook(tracks),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          hasProgress
                              ? (remaining > Duration.zero
                                    ? l10n.bookResumeWithRemaining(
                                        formatHumanDuration(remaining),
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
                      child: LiquidGlassButton(
                        enabled: liquidGlass,
                        style: LiquidGlassButtonStyle.tonal,
                        expand: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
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
                          final db = ref.read(libraryDbProvider);
                          await db.saveResumePosition(targetId, targetPos);
                          if (targetId != book.id) {
                            await db.saveResumePosition(book.id, targetPos);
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
                        icon: Icon(
                          (totalMs > 0 && resumeMs >= totalMs - 5000)
                              ? Icons.check_circle_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 17,
                        ),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            (totalMs > 0 && resumeMs >= totalMs - 5000)
                                ? l10n.tilePlayed
                                : l10n.bookMarkButton,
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
                    LiquidGlassCard(
                      enabled: liquidGlass,
                      enableBlur: false,
                      radius: 14,
                      fallbackColor: Theme.of(context).cardTheme.color,
                      child: ExpansionTile(
                        shape: const Border(),
                        collapsedShape: const Border(),
                        title: Row(
                          children: [
                            Text(
                              l10n.bookChaptersHeading,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            SectionCountChip(count: details.chapters.length),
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
                    LiquidGlassCard(
                      enabled: liquidGlass,
                      enableBlur: false,
                      radius: 14,
                      fallbackColor: Theme.of(context).cardTheme.color,
                      child: ExpansionTile(
                        shape: const Border(),
                        collapsedShape: const Border(),
                        title: Row(
                          children: [
                            Text(
                              l10n.bookBookmarksHeading,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            SectionCountChip(count: _bookmarks.length),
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
                                      if (!mounted) return;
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
