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
  });

  final List<CastDevice> devices;
  final CastDevice? connectedDevice;
  final bool isScanning;
  final bool isConnecting;

  bool get isConnected => connectedDevice != null;
}

class CastManager {
  final ValueNotifier<CastState> stateNotifier =
      ValueNotifier<CastState>(const CastState());

  CastSession? _session;
  int? _mediaSessionId;

  CastState get state => stateNotifier.value;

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
      session.messageStream.listen((msg) {
        if (msg['type'] == 'MEDIA_STATUS') {
          final status = (msg['status'] as List<dynamic>?);
          if (status != null && status.isNotEmpty) {
            _mediaSessionId =
                (status.first as Map<String, dynamic>)['mediaSessionId'] as int?;
          }
        }
      });

      session.sendMessage(CastSession.kNamespaceReceiver, {
        'type': 'LAUNCH',
        'appId': 'CC1AD845', // Default Media Receiver
      });

      stateNotifier.value = CastState(
        devices: state.devices,
        connectedDevice: device,
        isConnecting: false,
      );

      if (currentTrack != null) {
        await Future<void>.delayed(const Duration(milliseconds: 900));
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

  Future<void> loadTrack(AudioTrack track, {Duration position = Duration.zero}) async {
    final s = _session;
    if (s == null) return;
    s.sendMessage(CastSession.kNamespaceMedia, {
      'type': 'LOAD',
      'autoPlay': true,
      'currentTime': position.inSeconds,
      'media': {
        'contentId': track.streamUrl,
        'contentType': 'audio/mpeg',
        'streamType': 'BUFFERED',
        'metadata': {
          'metadataType': 3, // MusicTrackMediaMetadata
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

  void togglePlayPause(bool play) {
    final s = _session;
    if (s == null || _mediaSessionId == null) return;
    s.sendMessage(CastSession.kNamespaceMedia, {
      'type': play ? 'PLAY' : 'PAUSE',
      'mediaSessionId': _mediaSessionId,
    });
  }

  void seekTo(Duration position) {
    final s = _session;
    if (s == null || _mediaSessionId == null) return;
    s.sendMessage(CastSession.kNamespaceMedia, {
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
    _mediaSessionId = null;
    stateNotifier.value = CastState(devices: state.devices);
  }
}
