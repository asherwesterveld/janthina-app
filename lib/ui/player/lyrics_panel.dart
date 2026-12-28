import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/lyrics/lyrics_service.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../widgets/liquid_glass.dart';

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
  final Map<int, GlobalKey> _lineKeys = {};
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
    final liquidGlass = watchLiquidGlassUi(ref);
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
    final l10n = l10nOf(context);
    return lyricsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(child: Text(l10n.lyricsUnavailable)),
      data: (result) {
        if (result == null || result.lines.isEmpty) {
          return Center(
            child: Text(
              l10n.lyricsNoneFound,
              style: TextStyle(color: widget.fgMuted),
            ),
          );
        }

        if (_lastTrackId != widget.track.id) {
          _lastTrackId = widget.track.id;
          _lastScrolledIdx = -1;
          _lineKeys.clear();
          _autoScroll = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            handler.syncCastReceiverOverlay(
              lyrics: [
                for (final line in result.lines)
                  {
                    'timeMs': line.start?.inMilliseconds ?? -1,
                    'text': line.text,
                  },
              ],
            );
          });
        }

        return Consumer(
          key: ValueKey('lyrics_${widget.track.id}'),
          builder: (context, ref, _) {
            final activeIdx = result.isSynced
                ? ref.watch(
                    playbackPositionProvider.select(
                      (pos) => _findActiveLineIndex(result.lines, pos),
                    ),
                  )
                : -1;
            if (result.isSynced) {
              if (_autoScroll &&
                  activeIdx >= 0 &&
                  activeIdx != _lastScrolledIdx) {
                _lastScrolledIdx = activeIdx;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted || !_scrollCtrl.hasClients) return;
                  final ctx = _lineKeys[activeIdx]?.currentContext;
                  if (ctx == null) return;
                  unawaited(
                    Scrollable.ensureVisible(
                      ctx,
                      alignment: 0.25,
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                    ),
                  );
                });
              }
            }

            final sourceLabel = result.isSynced
                ? l10n.lyricsSourceSynced(result.source)
                : l10n.lyricsSource(result.source);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: liquidGlass
                      ? LiquidGlassSurface(
                          enableBlur: false,
                          variant: LiquidGlassVariant.clear,
                          radius: 999,
                          enableShadow: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            sourceLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: widget.fgMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                      : Text(
                          sourceLabel,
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
                        child: SingleChildScrollView(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.only(top: 20, bottom: 64),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < result.lines.length; i++)
                                Builder(
                                  key: _lineKeys.putIfAbsent(
                                    i,
                                    GlobalKey.new,
                                  ),
                                  builder: (context) {
                                    final line = result.lines[i];
                                    final isActive = i == activeIdx;
                                    return Semantics(
                                      button: line.start != null,
                                      label: line.start != null
                                          ? l10n.lyricsSeekSemantics(line.text)
                                          : null,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: line.start != null
                                            ? () => unawaited(
                                                handler.seek(line.start!),
                                              )
                                            : null,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                            horizontal: 4,
                                          ),
                                          child: AnimatedDefaultTextStyle(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            style: TextStyle(
                                              fontSize: isActive ? 21 : 17,
                                              fontWeight: isActive
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: isActive
                                                  ? widget.fg
                                                  : widget.fg.withValues(
                                                      alpha: 0.42,
                                                    ),
                                              height: 1.35,
                                            ),
                                            child: Text(line.text),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (result.isSynced && !_autoScroll)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 8,
                          child: Center(
                            child: LiquidGlassButton(
                              enabled: liquidGlass,
                              style: LiquidGlassButtonStyle.tonal,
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
                              label: Text(l10n.commonSync),
                            ),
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

int _findActiveLineIndex(List<LyricLine> lines, Duration pos) {
  var lo = 0;
  var hi = lines.length - 1;
  var ans = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final start = lines[mid].start;
    if (start == null) {
      for (var i = 0; i < lines.length; i++) {
        final s = lines[i].start;
        if (s != null && pos >= s) ans = i;
      }
      return ans;
    }
    if (pos >= start) {
      ans = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return ans;
}
