import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_routes.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/external_links.dart';
import '../../widgets/liquid_glass.dart';
import 'album_detail_screen.dart';

class AuthorDetailScreen extends ConsumerStatefulWidget {
  const AuthorDetailScreen({
    super.key,
    required this.authorName,
    this.authorId,
    this.artworkUrl,
  });

  final String authorName;
  final String? authorId;
  final String? artworkUrl;

  @override
  ConsumerState<AuthorDetailScreen> createState() => _AuthorDetailScreenState();
}

class _AuthorDetailScreenState extends ConsumerState<AuthorDetailScreen> {
  List<AlbumItem> _discoveredBooks = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_loadOtherBooks());
  }

  Future<void> _loadOtherBooks() async {
    try {
      final found = await ref
          .read(discoveryServiceProvider)
          .searchAudiobooksForAuthor(widget.authorName);
      if (mounted) setState(() => _discoveredBooks = found);
    } catch (e) {
      AppLogger.instance.log('Author discovery load failed: $e', level: 'D');
    }
  }

  bool _matchesAuthor(AlbumItem book) {
    final target = widget.authorName.trim().toLowerCase();
    if (target.isEmpty) return false;
    final bookAuthor = book.artist.trim().toLowerCase();
    if (bookAuthor == target) return true;
    return bookAuthor
        .split(',')
        .map((s) => s.trim())
        .any((part) => part == target);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final booksAsync = ref.watch(audiobooksProvider);
    final allBooks = booksAsync.value ?? const <AlbumItem>[];
    final authorBooks = allBooks.where(_matchesAuthor).toList();
    final ownedTitles = authorBooks.map((b) => b.title.toLowerCase()).toSet();
    final otherBooks = _discoveredBooks
        .where((b) => !ownedTitles.contains(b.title.toLowerCase()))
        .toList();

    final jfPhoto = ref
        .watch(
          authorPhotoProvider((name: widget.authorName, id: widget.authorId)),
        )
        .value;
    final effectiveArt = (jfPhoto != null && jfPhoto.isNotEmpty)
        ? jfPhoto
        : (widget.artworkUrl ??
              authorBooks
                  .where(
                    (b) => b.artworkUrl != null && b.artworkUrl!.isNotEmpty,
                  )
                  .firstOrNull
                  ?.artworkUrl);

    final artScheme = ref
        .watch(
          albumArtSchemeProvider((
            url: effectiveArt,
            brightness: Theme.of(context).brightness,
          )),
        )
        .value;
    final scheme = Theme.of(context).colorScheme;
    final headerTint =
        artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        scheme.primaryContainer.withValues(alpha: 0.35);

    final initials = widget.authorName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 256 + 140 * (textScale - 1.0),
            pinned: true,
            leading: LiquidGlassBackButton(enabled: liquidGlass),
            actions: [
              LiquidGlassIconButton(
                enabled: liquidGlass,
                icon: Icons.open_in_new_rounded,
                tooltip: l10n.commonOpenInAnotherApp,
                onPressed: () => showOpenInAnotherAppSheet(
                  context,
                  widget.authorName,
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
                        if (effectiveArt != null && effectiveArt.isNotEmpty)
                          Semantics(
                            button: true,
                            label: l10n.authorViewImageSemantics,
                            child: GestureDetector(
                              onTap: () => showFullScreenArtwork(
                                context,
                                url: effectiveArt,
                                title: widget.authorName,
                                kind: MediaKind.audiobook,
                              ),
                              child: ArtworkImage(
                                url: highResArtworkUrl(effectiveArt),
                                size: 112,
                                circular: true,
                                kind: MediaKind.audiobook,
                              ),
                            ),
                          )
                        else
                          CircleAvatar(
                            radius: 56,
                            backgroundColor: scheme.primaryContainer,
                            child: Text(
                              initials.isEmpty ? 'A' : initials,
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w700,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          widget.authorName,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.authorBooksInLibrary(authorBooks.length),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (booksAsync.isLoading && authorBooks.isEmpty && otherBooks.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (authorBooks.isEmpty && otherBooks.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 48,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.authorNoBooksInLibrary(widget.authorName),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      LiquidGlassButton(
                        enabled: liquidGlass,
                        style: LiquidGlassButtonStyle.tonal,
                        onPressed: () => showOpenInAnotherAppSheet(
                          context,
                          widget.authorName,
                          kind: MediaKind.audiobook,
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: Text(l10n.authorFindInAnotherApp),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.playerBottomClearance +
                    MediaQuery.paddingOf(context).bottom,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (authorBooks.isNotEmpty) ...[
                    for (var i = 0; i < authorBooks.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _AuthorBookTile(
                        book: authorBooks[i],
                        durationLabel: authorBooks[i].duration > Duration.zero
                            ? formatHumanDuration(authorBooks[i].duration)
                            : null,
                      ),
                    ],
                  ],
                  if (otherBooks.isNotEmpty) ...[
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        2,
                        authorBooks.isEmpty ? 4 : 22,
                        2,
                        10,
                      ),
                      child: Text(
                        l10n.authorMoreBy(widget.authorName),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    for (var i = 0; i < otherBooks.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      GrayscaleIf(
                        enabled: true,
                        child: _AuthorBookTile(
                          book: otherBooks[i],
                          subtitleOverride: [
                            if (otherBooks[i].year != null)
                              '${otherBooks[i].year}',
                            l10n.artistNotInLibrary,
                          ].join(' • '),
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

class _AuthorBookTile extends ConsumerWidget {
  const _AuthorBookTile({
    required this.book,
    this.durationLabel,
    this.subtitleOverride,
  });

  final AlbumItem book;
  final String? durationLabel;
  final String? subtitleOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liquidGlass = watchLiquidGlassUi(ref);
    final scheme = Theme.of(context).colorScheme;
    final isOwned = !book.isUnowned;
    final isDownloaded =
        isOwned &&
        ref.watch(
          downloadsProvider.select(
            (s) => s.items.values.any(
              (d) =>
                  d.kind == MediaKind.audiobook &&
                  (d.albumId == book.id || d.trackId == book.id),
            ),
          ),
        );
    final livePos = isOwned
        ? ref.watch(
            resumePositionsProvider.select((a) => a.value?[book.id]?.position),
          )
        : null;
    final savedPos = isOwned
        ? (livePos ??
              ref.read(audioHandlerProvider).getSavedResumePosition(book.id))
        : Duration.zero;
    final effectivePos = savedPos > Duration.zero
        ? savedPos
        : book.resumePosition;
    final totalMs = book.duration.inMilliseconds;
    final progress = (isOwned && totalMs > 0 && effectivePos.inMilliseconds > 0)
        ? (effectivePos.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;

    return Semantics(
      button: true,
      label: book.title,
      child: LiquidGlassCard(
        enabled: liquidGlass,
        enableBlur: false,
        radius: 14,
        fallbackColor: Theme.of(context).cardTheme.color,
        padding: const EdgeInsets.all(12),
        onTap: () => unawaited(
          Navigator.push(
            context,
            buildZoomFadeRoute(
              AlbumDetailScreen(
                album: book,
                heroTag: 'author_book_${book.id}',
              ),
            ),
          ),
        ),
        child: Row(
          children: [
                Hero(
                  tag: 'author_book_${book.id}',
                  child: ArtworkImage(
                    url: book.artworkUrl,
                    size: 72,
                    kind: MediaKind.audiobook,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (subtitleOverride != null)
                        Text(
                          subtitleOverride!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        )
                      else
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 4,
                          children: [
                            if (book.year != null)
                              Text(
                                '${book.year}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            if (book.year != null && durationLabel != null)
                              Text(
                                '•',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            if (durationLabel != null)
                              Text(
                                durationLabel!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            if (isDownloaded)
                              Icon(
                                Icons.download_done_rounded,
                                size: 15,
                                color: scheme.primary,
                              ),
                          ],
                        ),
                      if (progress > 0) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
      ),
    );
  }
}
