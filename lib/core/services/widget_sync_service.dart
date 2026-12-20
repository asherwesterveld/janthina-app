import 'dart:async';
import 'package:flutter/services.dart';
import '../audio/app_audio_handler.dart';

/// Bridges Android home-screen widget actions and state updates to [AppAudioHandler].
class WidgetSyncService {
  WidgetSyncService(this.audioHandler);

  final AppAudioHandler audioHandler;
  static const _channel = MethodChannel('app.janthina.player/widget');

  String? _lastTrackId;
  bool? _lastPlaying;
  bool? _lastFavorite;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'togglePlayPause') {
        if (audioHandler.snapshot.isPlaying) {
          await audioHandler.pause();
        } else {
          await audioHandler.play();
        }
      } else if (call.method == 'toggleFavorite') {
        await audioHandler.toggleCurrentTrackFavorite();
      } else if (call.method == 'skipNext') {
        await audioHandler.skipToNext();
      }
    });
    audioHandler.snapshotNotifier.addListener(_onSnapshot);
    _onSnapshot();
  }

  void _onSnapshot() {
    final snap = audioHandler.snapshotNotifier.value;
    final t = snap.currentTrack;
    if (t?.id == _lastTrackId &&
        snap.isPlaying == _lastPlaying &&
        (t?.isFavorite ?? false) == _lastFavorite) {
      return;
    }
    _lastTrackId = t?.id;
    _lastPlaying = snap.isPlaying;
    _lastFavorite = t?.isFavorite ?? false;
    unawaited(
      _channel.invokeMethod<void>('updateWidget', {
        'title': t?.title ?? 'Janthina',
        'artist': t?.artist ?? 'Nothing playing',
        'artworkUrl': t?.artworkUrl ?? '',
        'isPlaying': snap.isPlaying,
        'isFavorite': t?.isFavorite ?? false,
      }).catchError((_) {}),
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
