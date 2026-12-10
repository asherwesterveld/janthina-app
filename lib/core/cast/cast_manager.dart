import 'dart:async';
import 'package:cast_plus/cast.dart';
import 'package:flutter/foundation.dart';
import '../models/media_models.dart';

class CastState {
  const CastState({
    this.devices = const [],
    this.connectedDevice,
    this.isScanning = false,
    this.isConnecting = false,
    this.volume = 0.6,
  });

  final List<CastDevice> devices;
  final CastDevice? connectedDevice;
  final bool isScanning;
  final bool isConnecting;
  final double volume;

  bool get isConnected => connectedDevice != null;
}

class CastManager {
  static const _defaultMediaReceiverAppId = 'CC1AD845';

  final ValueNotifier<CastState> stateNotifier =
      ValueNotifier<CastState>(const CastState());

  CastSession? _session;
  String? _appTransportId;
  int? _mediaSessionId;
  int _requestId = 1;

  CastState get state => stateNotifier.value;

  int _nextReqId() => _requestId++;

  Future<void> scanDevices({bool silent = false}) async {
    if (!silent) {
      stateNotifier.value = CastState(
        devices: state.devices,
        connectedDevice: state.connectedDevice,
        isScanning: true,
      );
    }
    try {
      final found = await CastDiscoveryService().search(
        timeout: const Duration(seconds: 2),
      );
      stateNotifier.value = CastState(
        devices: found.isNotEmpty ? found : state.devices,
        connectedDevice: state.connectedDevice,
        isScanning: false,
      );
    } catch (e) {
      debugPrint('Cast scan error: $e');
      stateNotifier.value = CastState(
        devices: state.devices,
        connectedDevice: state.connectedDevice,
        isScanning: false,
      );
    }
  }

  Future<void> connect(
    CastDevice device, {
    AudioTrack? currentTrack,
    Duration position = Duration.zero,
  }) async {
    stateNotifier.value = CastState(
      devices: state.devices,
      connectedDevice: state.connectedDevice,
      isConnecting: true,
    );
    try {
      await disconnect();
      final session = await CastSessionManager().startSession(device);
      _session = session;
      _appTransportId = null;
      _mediaSessionId = null;

      final transportReady = Completer<String>();

      session.messageStream.listen((msg) {
        final type = msg['type'];
        if (type == 'RECEIVER_STATUS') {
          final statusMap = msg['status'] as Map?;
          final volMap = statusMap?['volume'] as Map?;
          final volLevel = (volMap?['level'] as num?)?.toDouble();
          if (volLevel != null) {
            stateNotifier.value = CastState(
              devices: state.devices,
              connectedDevice: state.connectedDevice,
              isScanning: state.isScanning,
              isConnecting: state.isConnecting,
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
          if (status != null && status.isNotEmpty && status.first is Map) {
            _mediaSessionId =
                (status.first as Map)['mediaSessionId'] as int?;
          }
        } else if (type == 'LOAD_FAILED' || type == 'LAUNCH_ERROR') {
          debugPrint('Cast error message: $msg');
        }
      });

      // Launch Default Media Receiver explicitly on receiver-0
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

      stateNotifier.value = CastState(
        devices: state.devices,
        connectedDevice: device,
        isConnecting: false,
      );

      if (currentTrack != null) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await loadTrack(currentTrack, position: position);
      }
    } catch (e) {
      debugPrint('Cast connect error: $e');
      stateNotifier.value = CastState(
        devices: state.devices,
        isConnecting: false,
      );
    }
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
    stateNotifier.value = CastState(
      devices: state.devices,
      connectedDevice: state.connectedDevice,
      volume: clamped,
    );
  }

  void togglePlayPause(bool play) {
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
    if (_mediaSessionId == null) return;
    _sendMedia({
      'type': 'SEEK',
      'mediaSessionId': _mediaSessionId,
      'currentTime': position.inSeconds,
    });
  }

  Future<void> disconnect() async {
    try {
      await _session?.close();
    } catch (_) {}
    _session = null;
    _appTransportId = null;
    _mediaSessionId = null;
    stateNotifier.value = CastState(devices: state.devices);
  }
}
