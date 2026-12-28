import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/simple_input_dialog.dart';

class BookmarksPanel extends ConsumerStatefulWidget {
  const BookmarksPanel({
    super.key,
    required this.track,
    required this.accent,
    required this.fg,
    required this.fgMuted,
  });

  final AudioTrack track;
  final Color accent;
  final Color fg;
  final Color fgMuted;

  @override
  ConsumerState<BookmarksPanel> createState() => _BookmarksPanelState();
}

class _BookmarksPanelState extends ConsumerState<BookmarksPanel> {
  @override
  Widget build(BuildContext context) {
    final db = ref.read(libraryDbProvider);
    final handler = ref.read(audioHandlerProvider);
    final liquidGlass = watchLiquidGlassUi(ref);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: db.getBookmarks(widget.track.id),
      builder: (context, snap) {
        final l10n = l10nOf(context);
        final marks = snap.data ?? const <Map<String, dynamic>>[];
        return Column(
          key: ValueKey('marks_${widget.track.id}_${marks.length}'),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    l10n.bookmarksCountHeader(marks.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: widget.fg,
                    ),
                  ),
                ),
                LiquidGlassButton(
                  enabled: liquidGlass,
                  style: LiquidGlassButtonStyle.tonal,
                  enableBlur: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  onPressed: () async {
                    final pos = ref.read(audioHandlerProvider).currentPosition;
                    final newId =
                        '${widget.track.id}_${DateTime.now().microsecondsSinceEpoch}';
                    final defaultNote = l10n.bookmarkAtTimestamp(
                      formatDuration(pos),
                    );
                    await db.saveBookmark(
                      id: newId,
                      trackId: widget.track.id,
                      position: pos,
                      note: defaultNote,
                    );
                    ref.invalidate(allBookmarksProvider);
                    if (mounted) setState(() {});
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        buildLiquidGlassSnackBar(
                          context,
                          liquidGlass: readLiquidGlassUi(ref),
                          message: defaultNote,
                          actionLabel: l10n.bookmarkLabelAction,
                          onAction: () =>
                              unawaited(_editNote(context, newId, defaultNote)),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: Text(l10n.commonAdd),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: marks.isEmpty
                  ? Center(
                      child: Text(
                        l10n.bookmarksEmpty,
                        style: TextStyle(color: widget.fgMuted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: marks.length,
                      itemBuilder: (context, i) {
                        final m = marks[i];
                        final pos = Duration(
                          milliseconds: (m['positionMs'] as int?) ?? 0,
                        );
                        final id = m['id'] as String?;
                        final tile = ListTile(
                          dense: true,
                          contentPadding: liquidGlass
                              ? const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 2,
                                )
                              : EdgeInsets.zero,
                          leading: Icon(
                            Icons.bookmark_rounded,
                            color: widget.accent,
                          ),
                          title: Text(
                            m['note'] as String? ?? l10n.bookmarkDefaultNote,
                            style: TextStyle(color: widget.fg),
                          ),
                          subtitle: Text(
                            formatDuration(pos),
                            style: TextStyle(
                              color: widget.fgMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          trailing: id != null
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: l10n.bookmarkEditTooltip,
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        color: widget.fgMuted,
                                        size: 20,
                                      ),
                                      onPressed: () => unawaited(
                                        _editNote(
                                          context,
                                          id,
                                          m['note'] as String? ?? '',
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n.bookmarkDeleteTooltip,
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: widget.fgMuted,
                                        size: 20,
                                      ),
                                      onPressed: () async {
                                        await db.deleteBookmark(id);
                                        ref.invalidate(allBookmarksProvider);
                                        if (mounted) setState(() {});
                                      },
                                    ),
                                  ],
                                )
                              : null,
                          onTap: () => unawaited(handler.userSeek(pos)),
                        );
                        if (!liquidGlass) return tile;
                        return LiquidGlassCard(
                          enabled: true,
                          enableBlur: false,
                          radius: 14,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: tile,
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _editNote(
    BuildContext context,
    String id,
    String initialNote,
  ) async {
    final l10n = l10nOf(context);
    final updated = await showDialog<String>(
      context: context,
      builder: (_) => SimpleInputDialog(
        title: l10n.bookmarkLabelTitle,
        hintText: l10n.bookmarkLabelHint,
        initialText: initialNote,
        actionLabel: l10n.commonSave,
      ),
    );
    if (updated == null || updated.trim().isEmpty) return;
    await ref.read(libraryDbProvider).updateBookmarkNote(id, updated.trim());
    ref.invalidate(allBookmarksProvider);
    if (mounted) setState(() {});
  }
}
