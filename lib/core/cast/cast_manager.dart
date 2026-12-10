import 'dart:async';
import 'package:cast_plus/cast.dart';
import 'package:flutter/foundation.dart';
import '../models/media_models.dart';

/// Splits raw Cast mDNS names like "Google Home Max - Left TV Speaker"
/// into (friendlyName: "Left TV Speaker", model: "Google Home Max").
(String name, String? model) parseCastDeviceName(String raw) {
  final idx = raw.indexOf(' - ');
  if (idx > 0 && idx + 3 < raw.length) {
    return (raw.substring(idx + 3).trim(), raw.substring(0, idx).trim());
  }
  return (raw.trim(), null);
}

class CastState {
  const CastState({
    this.devices = const [],
    this.connectedDevice,
    this.isScanning = false,
    this.isConnecting = false,
    this.volume = 0.6,
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  final List<CastDevice> devices;
  final CastDevice? connectedDevice;
  final bool isScanning;
  final bool isConnecting;
  final double volume;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;

  bool get isConnected => connectedDevice != null;

  CastState copyWith({
    List<CastDevice>? devices,
    CastDevice? connectedDevice,
    bool clearConnectedDevice = false,
    bool? isScanning,
    bool? isConnecting,
    double? volume,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
  }) {
    return CastState(
      devices: devices ?? this.devices,
      connectedDevice: clearConnectedDevice
          ? null
          : (connectedDevice ?? this.connectedDevice),
      isScanning: isScanning ?? this.isScanning,
      isConnecting: isConnecting ?? this.isConnecting,
      volume: volume ?? this.volume,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
    );
  }
}

class CastManager {
  static const _defaultMediaReceiverAppId = 'CC1AD845';

  final ValueNotifier<CastState> stateNotifier =
      ValueNotifier<CastState>(const CastState());

  VoidCallback? onTrackFinished;
  void Function(AudioTrack track, Duration position, bool isPlaying)?
      onAdoptedRemoteMedia;

  CastSession? _session;
  String? _appTransportId;
  int? _mediaSessionId;
  int _requestId = 1;
  Timer? _tickTimer;
  Timer? _pollTimer;
  DateTime? _lastSeekAt;
  Duration? _pendingResumePosition;

  CastState get state => stateNotifier.value;

  int _nextReqId() => _requestId++;

  void _startTimers() {
    _stopTimers();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!state.isConnected || !state.isPlaying || state.isBuffering) return;
      final nextPos = state.position + const Duration(seconds: 1);
      final clamped = (state.duration > Duration.zero && nextPos > state.duration)
          ? state.duration
          : nextPos;
      stateNotifier.value = state.copyWith(position: clamped);
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!state.isConnected) return;
      _sendMedia({'type': 'GET_STATUS'});
    });
  }

  void _stopTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> scanDevices({bool silent = false}) async {
    if (!silent) {
      stateNotifier.value = state.copyWith(isScanning: true);
    }
    try {
      final found = await CastDiscoveryService().search(
        timeout: const Duration(seconds: 2),
      );
      stateNotifier.value = state.copyWith(
        devices: found.isNotEmpty ? found : state.devices,
        isScanning: false,
      );
    } catch (e) {
      debugPrint('Cast scan error: $e');
      stateNotifier.value = state.copyWith(isScanning: false);
    }
  }

  Future<void> connect(
    CastDevice device, {
    AudioTrack? currentTrack,
    Duration position = Duration.zero,
    bool isLocalPlaying = false,
  }) async {
    stateNotifier.value = state.copyWith(isConnecting: true);
    try {
      await disconnect();
      final session = await CastSessionManager().startSession(device);
      _session = session;
      _appTransportId = null;
      _mediaSessionId = null;

      final transportReady = Completer<String>();
      final initialMediaStatus =
          !isLocalPlaying ? Completer<Map<dynamic, dynamic>?>() : null;

      session.messageStream.listen((msg) {
        final type = msg['type'];
        if (type == 'RECEIVER_STATUS') {
          final statusMap = msg['status'] as Map?;
          final volMap = statusMap?['volume'] as Map?;
          final volLevel = (volMap?['level'] as num?)?.toDouble();
          if (volLevel != null) {
            stateNotifier.value = state.copyWith(
              volume: volLevel.clamp(0.0, 1.0),
            );
          }
          final apps = (statusMap?['applications'] as List<dynamic>?) ?? const [];
          for (final app in apps) {
            if (app is Map && app['appId'] == _defaultMediaReceiverAppId) {
              final tid = app['transportId'] as String?;
              if (tid != null && tid.isNotEmpty) {
                if (_appTransportId != tid) {
                  _appTransportId = tid;
                  session.socket.sendMessage(
                    CastSession.kNamespaceConnection,
                    session.sessionId,
                    tid,
                    {'type': 'CONNECT'},
                  );
                }
                if (!transportReady.isCompleted) {
                  transportReady.complete(tid);
                }
              }
            }
          }
        } else if (type == 'MEDIA_STATUS') {
          final status = msg['status'] as List<dynamic>?;
          if (initialMediaStatus != null && !initialMediaStatus.isCompleted) {
            initialMediaStatus.complete(
              (status != null && status.isNotEmpty && status.first is Map)
                  ? status.first as Map
                  : null,
            );
          }
          if (status != null && status.isNotEmpty && status.first is Map) {
            final s = status.first as Map;
            final mid = s['mediaSessionId'] as int?;
            if (mid != null) _mediaSessionId = mid;

            final playerState = (s['playerState'] as String?) ?? '';
            final idleReason = s['idleReason'] as String?;
            final curSec = (s['currentTime'] as num?)?.toDouble();
            final mediaMap = s['media'] as Map?;
            final durSec = (mediaMap?['duration'] as num?)?.toDouble();

            final playing = playerState == 'PLAYING';
            final buffering = playerState == 'BUFFERING';
            var nextPos = curSec != null
                ? Duration(milliseconds: (curSec * 1000).round())
                : state.position;
            // Avoid tiny backward jitter when local 1s tick is slightly ahead of Cast poll
            final recentlySought = _lastSeekAt != null &&
                DateTime.now().difference(_lastSeekAt!).inSeconds < 3;
            if (playing &&
                !recentlySought &&
                nextPos < state.position &&
                (state.position - nextPos).inMilliseconds < 1800) {
              nextPos = state.position;
            }
            final nextDur = (durSec != null && durSec > 0)
                ? Duration(milliseconds: (durSec * 1000).round())
                : state.duration;

            if (playing && _pendingResumePosition != null && _mediaSessionId != null) {
              final target = _pendingResumePosition!;
              _pendingResumePosition = null;
              if (curSec == null || (curSec - target.inSeconds).abs() > 5) {
                seekTo(target);
                return;
              }
            }

            stateNotifier.value = state.copyWith(
              isPlaying: playing,
              isBuffering: buffering,
              position: nextPos,
              duration: nextDur,
            );

            if (playerState == 'IDLE' && idleReason == 'FINISHED') {
              onTrackFinished?.call();
            }
          }
        } else if (type == 'LOAD_FAILED' || type == 'LAUNCH_ERROR') {
          debugPrint('Cast error message: $msg');
        }
      });

      // Launch Default Media Receiver explicitly on receiver-0 (joins existing session if already running)
      session.socket.sendMessage(
        CastSession.kNamespaceReceiver,
        session.sessionId,
        'receiver-0',
        {
          'type': 'LAUNCH',
          'appId': _defaultMediaReceiverAppId,
          'requestId': _nextReqId(),
        },
      );

      // Wait for receiver transportId to connect cleanly
      await transportReady.future.timeout(const Duration(seconds: 10));

      stateNotifier.value = state.copyWith(
        connectedDevice: device,
        isConnecting: false,
      );
      _startTimers();

      // If not actively playing locally, check if the Cast device already has an active session to adopt!
      if (!isLocalPlaying && initialMediaStatus != null) {
        _sendMedia({'type': 'GET_STATUS'});
        final existing = await initialMediaStatus.future.timeout(
          const Duration(milliseconds: 1200),
          onTimeout: () => null,
        );
        if (existing != null) {
          final pState = (existing['playerState'] as String?) ?? '';
          final mediaMap = existing['media'] as Map?;
          if ((pState == 'PLAYING' ||
                  pState == 'PAUSED' ||
                  pState == 'BUFFERING') &&
              mediaMap != null) {
            final adopted = _trackFromCastMedia(mediaMap);
            final curSec = (existing['currentTime'] as num?)?.toDouble() ?? 0.0;
            final adoptedPos = Duration(milliseconds: (curSec * 1000).round());
            onAdoptedRemoteMedia?.call(adopted, adoptedPos, pState == 'PLAYING');
            return;
          }
        }
      }

      if (currentTrack != null) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await loadTrack(currentTrack, position: position);
      }
    } catch (e) {
      debugPrint('Cast connect error: $e');
      stateNotifier.value = state.copyWith(isConnecting: false);
    }
  }

  AudioTrack _trackFromCastMedia(Map<dynamic, dynamic> media) {
    final contentId = (media['contentId'] as String?) ?? '';
    final meta = (media['metadata'] as Map?) ?? const {};
    final custom = (media['customData'] as Map?) ?? const {};
    final images = meta['images'] as List<dynamic>?;
    final artUrl = (images != null && images.isNotEmpty && images.first is Map)
        ? (images.first as Map)['url'] as String?
        : null;
    final durSec = (media['duration'] as num?)?.toDouble() ?? 0.0;

    var trackId = custom['trackId'] as String?;
    if (trackId == null || trackId.isEmpty) {
      final match = RegExp(r'/Audio/([^/]+)/').firstMatch(contentId);
      trackId = match?.group(1) ?? 'cast_${contentId.hashCode}';
    }

    final kindName = custom['kind'] as String?;
    final kind = MediaKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => durSec > 1800 ? MediaKind.audiobook : MediaKind.music,
    );

    return AudioTrack(
      id: trackId,
      title: (meta['title'] as String?) ?? 'Casting',
      artist: (meta['artist'] as String?) ??
          (meta['subtitle'] as String?) ??
          '',
      album: meta['albumName'] as String?,
      albumId: custom['albumId'] as String?,
      artistId: custom['artistId'] as String?,
      streamUrl: contentId,
      artworkUrl: artUrl,
      duration: Duration(milliseconds: (durSec * 1000).round()),
      kind: kind,
    );
  }

  void _sendMedia(Map<String, dynamic> payload) {
    final s = _session;
    final tid = _appTransportId;
    if (s == null || tid == null) return;
    s.socket.sendMessage(
      CastSession.kNamespaceMedia,
      s.sessionId,
      tid,
      {
        ...payload,
        'requestId': _nextReqId(),
      },
    );
  }

  Future<void> loadTrack(
    AudioTrack track, {
    Duration position = Duration.zero,
  }) async {
    _mediaSessionId = null;
    _lastSeekAt = DateTime.now();
    _pendingResumePosition =
        position > const Duration(seconds: 2) ? position : null;
    // Wait for Cast MEDIA_STATUS 'PLAYING' before ticking progress forward
    stateNotifier.value = state.copyWith(
      isPlaying: false,
      isBuffering: true,
      position: position,
      duration: track.duration,
    );
    final url = track.fallbackStreamUrl ?? track.streamUrl;
    _sendMedia({
      'type': 'LOAD',
      'autoplay': true,
      'currentTime': position.inSeconds,
      'media': {
        'contentId': url,
        'contentType': 'audio/mpeg',
        'streamType': 'BUFFERED',
        'metadata': {
          'metadataType': 3,
          'title': track.title,
          'artist': track.artist,
          if (track.album != null) 'albumName': track.album,
          if (track.artworkUrl != null)
            'images': [
              {'url': track.artworkUrl},
            ],
        },
        'customData': {
          'trackId': track.id,
          if (track.albumId != null) 'albumId': track.albumId,
          if (track.artistId != null) 'artistId': track.artistId,
          'kind': track.kind.name,
        },
      },
    });
  }

  void setVolume(double level) {
    final s = _session;
    if (s == null) return;
    final clamped = level.clamp(0.0, 1.0);
    s.socket.sendMessage(
      CastSession.kNamespaceReceiver,
      s.sessionId,
      'receiver-0',
      {
        'type': 'SET_VOLUME',
        'volume': {'level': clamped},
        'requestId': _nextReqId(),
      },
    );
    stateNotifier.value = state.copyWith(volume: clamped);
  }

  void togglePlayPause(bool play) {
    stateNotifier.value = state.copyWith(isPlaying: play, isBuffering: false);
    if (_mediaSessionId == null) {
      _sendMedia({'type': 'GET_STATUS'});
      return;
    }
    _sendMedia({
      'type': play ? 'PLAY' : 'PAUSE',
      'mediaSessionId': _mediaSessionId,
    });
  }

  void seekTo(Duration position) {
    _lastSeekAt = DateTime.now();
    stateNotifier.value = state.copyWith(position: position);
    if (_mediaSessionId == null) return;
    _sendMedia({
      'type': 'SEEK',
      'mediaSessionId': _mediaSessionId,
      'currentTime': position.inSeconds,
    });
  }

  Future<void> disconnect() async {
    _stopTimers();
    try {
      await _session?.close();
    } catch (_) {}
    _session = null;
    _appTransportId = null;
    _mediaSessionId = null;
    stateNotifier.value = state.copyWith(
      clearConnectedDevice: true,
      isConnecting: false,
      isPlaying: false,
      isBuffering: false,
      position: Duration.zero,
      duration: Duration.zero,
    );
  }
}
