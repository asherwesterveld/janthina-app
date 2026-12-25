import 'dart:async';

import 'package:flutter/services.dart';

import '../audio/app_audio_handler.dart';
import '../logging/app_logger.dart';

/// Bridges Android home-screen widget actions and state updates to [AppAudioHandler].
class WidgetSyncService {
  WidgetSyncService(this.audioHandler);

  final AppAudioHandler audioHandler;
  static const _channel = MethodChannel('app.janthina.player/widget');

  /// Optional callback invoked when the user taps a For You tile on the widget.
  Future<void> Function(String kind, String itemId, String title)?
  onPlayForYouTile;

  String? _lastTrackId;
  bool? _lastPlaying;
  bool? _lastFavorite;
  bool? _lastLongForm;
  String _lastTilesKey = '';
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      await _dispatchMethod(call.method, call.arguments);
    });
    audioHandler.snapshotNotifier.addListener(_onSnapshot);
    _onSnapshot();
    unawaited(_drainPendingCommand());
  }

  Future<void> _drainPendingCommand() async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'consumePendingCommand',
      );
      if (raw == null) return;
      final method = raw['method'] as String?;
      if (method != null) {
        await _dispatchMethod(method, raw['args']);
      }
    } catch (e) {
      AppLogger.instance.log(
        'Widget consumePendingCommand failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> _dispatchMethod(String method, dynamic args) async {
    if (method == 'togglePlayPause') {
      if (audioHandler.snapshot.isPlaying) {
        await audioHandler.pause();
      } else {
        await audioHandler.play();
      }
    } else if (method == 'toggleFavorite') {
      await audioHandler.toggleCurrentTrackFavorite();
    } else if (method == 'rewind10') {
      await audioHandler.rewind();
    } else if (method == 'skipNext') {
      await audioHandler.skipToNext();
    } else if (method == 'playForYouTile' && args is Map<dynamic, dynamic>) {
      final kind = (args['kind'] as String?) ?? '';
      final itemId = (args['itemId'] as String?) ?? '';
      final title = (args['title'] as String?) ?? '';
      if (itemId.isNotEmpty) {
        await onPlayForYouTile?.call(kind, itemId, title);
      }
    }
  }

  void updateForYouTiles(List<Map<String, dynamic>> tiles) {
    final trimmed = tiles.take(21).toList();
    final key = trimmed.map((t) => '${t['id']}:${t['artworkUrl']}').join('|');
    if (key == _lastTilesKey) return;
    _lastTilesKey = key;
    unawaited(
      _channel
          .invokeMethod<void>('updateWidgetTiles', {'tiles': trimmed})
          .catchError((Object e) {
            AppLogger.instance.log(
              'Widget updateWidgetTiles failed: $e',
              level: 'D',
            );
          }),
    );
  }

  void _onSnapshot() {
    final snap = audioHandler.snapshotNotifier.value;
    final t = snap.currentTrack;
    final isLongForm = t?.kind.isLongForm ?? false;
    if (t?.id == _lastTrackId &&
        snap.isPlaying == _lastPlaying &&
        (t?.isFavorite ?? false) == _lastFavorite &&
        isLongForm == _lastLongForm) {
      return;
    }
    _lastTrackId = t?.id;
    _lastPlaying = snap.isPlaying;
    _lastFavorite = t?.isFavorite ?? false;
    _lastLongForm = isLongForm;
    unawaited(
      _channel
          .invokeMethod<void>('updateWidget', {
            'title': t?.title ?? 'Janthina',
            'artist': t?.artist ?? 'Nothing playing',
            'artworkUrl': t?.artworkUrl ?? '',
            'isPlaying': snap.isPlaying,
            'isFavorite': t?.isFavorite ?? false,
            'isLongForm': isLongForm,
          })
          .catchError((Object e) {
            AppLogger.instance.log(
              'Widget updateWidget failed: $e',
              level: 'D',
            );
          }),
    );
  }

  Future<void> detach() async {
    dispose();
    try {
      await _channel.invokeMethod<void>('updateWidget', {
        'title': 'Janthina',
        'artist': 'Nothing playing',
        'artworkUrl': '',
        'isPlaying': false,
        'isFavorite': false,
      });
    } on MissingPluginException {
      // Android only.
    } on PlatformException {
      // The activity may already have detached.
    }
  }

  void dispose() {
    if (!_started) return;
    _started = false;
    audioHandler.snapshotNotifier.removeListener(_onSnapshot);
    _channel.setMethodCallHandler(null);
  }
}
