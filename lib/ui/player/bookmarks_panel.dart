import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';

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
    final storage = ref.read(appStorageProvider);
    final handler = ref.read(audioHandlerProvider);
    final marks = storage.loadBookmarks(widget.track.id);

    return Column(
      key: ValueKey('marks_${widget.track.id}_${marks.length}'),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Bookmarks (${marks.length})',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: widget.fg,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () async {
                final pos = ref.read(playbackProvider).position;
                await storage.addBookmark(
                  widget.track.id,
                  pos,
                  'At ${formatDuration(pos)}',
                );
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.bookmark_add_outlined, size: 18),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: marks.isEmpty
              ? Center(
                  child: Text(
                    'No bookmarks yet. Tap Add to save your spot.',
                    style: TextStyle(color: widget.fgMuted),
                  ),
                )
              : ListView.builder(
                  itemCount: marks.length,
                  itemBuilder: (context, i) {
                    final m = marks[i];
                    final pos = Duration(milliseconds: m['positionMs'] as int);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.bookmark_rounded, color: widget.accent),
                      title: Text(
                        m['note'] as String? ?? 'Bookmark',
                        style: TextStyle(color: widget.fg),
                      ),
                      subtitle: Text(
                        formatDuration(pos),
                        style: TextStyle(color: widget.fgMuted),
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          Icons.delete_outline,
                          color: widget.fgMuted,
                          size: 20,
                        ),
                        onPressed: () async {
                          await storage.removeBookmark(widget.track.id, i);
                          if (mounted) setState(() {});
                        },
                      ),
                      onTap: () => handler.seek(pos),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
