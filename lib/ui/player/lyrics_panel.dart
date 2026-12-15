import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';

class LyricsPanel extends ConsumerStatefulWidget {
  const LyricsPanel({
    super.key,
    required this.track,
    required this.fg,
    required this.fgMuted,
  });

  final AudioTrack track;
  final Color fg;
  final Color fgMuted;

  @override
  ConsumerState<LyricsPanel> createState() => _LyricsPanelState();
}

class _LyricsPanelState extends ConsumerState<LyricsPanel> {
  final ScrollController _scrollCtrl = ScrollController();
  int _lastScrolledIdx = -1;
  String? _lastTrackId;
  bool _autoScroll = true;

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final handler = ref.read(audioHandlerProvider);
    final t = widget.track;
    final lyricsAsync = ref.watch(
      lyricsProvider((
        id: t.id,
        title: t.title,
        artist: t.artist,
        album: t.album,
        durationMs: t.duration.inMilliseconds,
        kind: t.kind,
      )),
    );
    return lyricsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('Lyrics unavailable')),
      data: (result) {
        if (result == null || result.lines.isEmpty) {
          return Center(
            child: Text(
              'No lyrics found for this track',
              style: TextStyle(color: widget.fgMuted),
            ),
          );
        }

        if (_lastTrackId != widget.track.id) {
          _lastTrackId = widget.track.id;
          _lastScrolledIdx = -1;
          _autoScroll = true;
        }

        return Consumer(
          key: ValueKey('lyrics_${widget.track.id}'),
          builder: (context, ref, _) {
            final pos = result.isSynced
                ? ref.watch(playbackPositionProvider)
                : Duration.zero;
            int activeIdx = -1;
            if (result.isSynced) {
              for (var i = 0; i < result.lines.length; i++) {
                final start = result.lines[i].start;
                if (start != null && pos >= start) {
                  activeIdx = i;
                }
              }
              if (_autoScroll && activeIdx >= 0 && activeIdx != _lastScrolledIdx) {
                _lastScrolledIdx = activeIdx;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!_scrollCtrl.hasClients) return;
                  final target = (activeIdx * 54.0 - 110.0).clamp(
                    0.0,
                    _scrollCtrl.position.maxScrollExtent,
                  );
                  unawaited(
                    _scrollCtrl.animateTo(
                      target,
                      duration: const Duration(milliseconds: 360),
                      curve: Curves.easeOutCubic,
                    ),
                  );
                });
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Source: ${result.source}${result.isSynced ? ' • Tap line to seek' : ''}',
                    style: TextStyle(fontSize: 11, color: widget.fgMuted),
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      NotificationListener<UserScrollNotification>(
                        onNotification: (n) {
                          if (result.isSynced &&
                              n.direction.name != 'idle' &&
                              _autoScroll) {
                            setState(() => _autoScroll = false);
                          }
                          return false;
                        },
                        child: ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.only(top: 20, bottom: 64),
                          itemCount: result.lines.length,
                          itemBuilder: (context, i) {
                            final line = result.lines[i];
                            final isActive = i == activeIdx;
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: line.start != null
                                  ? () => handler.seek(line.start!)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 4,
                                ),
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 180),
                                  style: TextStyle(
                                    fontSize: isActive ? 21 : 17,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isActive
                                        ? widget.fg
                                        : widget.fg.withValues(alpha: 0.42),
                                    height: 1.35,
                                  ),
                                  child: Text(line.text),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      if (result.isSynced && !_autoScroll)
                        Positioned(
                          right: 4,
                          bottom: 8,
                          child: FilledButton.tonalIcon(
                            onPressed: () {
                              setState(() {
                                _autoScroll = true;
                                _lastScrolledIdx = -1;
                              });
                            },
                            icon: const Icon(
                              Icons.my_location_rounded,
                              size: 16,
                            ),
                            label: const Text('Sync'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
