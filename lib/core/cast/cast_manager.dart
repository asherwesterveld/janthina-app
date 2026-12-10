import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/media_models.dart';

class CastDeviceInfo {
  const CastDeviceInfo({
    required this.id,
    required this.name,
    this.model = '',
    this.isSelected = false,
  });

  final String id;
  final String name;
  final String model;
  final bool isSelected;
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

  final List<CastDeviceInfo> devices;
  final CastDeviceInfo? connectedDevice;
  final bool isScanning;
  final bool isConnecting;
  final double volume;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;

  bool get isConnected => connectedDevice != null;

  CastState copyWith({
    List<CastDeviceInfo>? devices,
    CastDeviceInfo? connectedDevice,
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
  CastManager() {
    _channel.setMethodCallHandler(_handleNativeCall);
    unawaited(_syncInitialState());
  }

  static const _channel = MethodChannel('app.janthina.player/cast');

  final ValueNotifier<CastState> stateNotifier =
      ValueNotifier<CastState>(const CastState());

  VoidCallback? onTrackFinished;
  void Function(AudioTrack track, Duration position, bool isPlaying)?
      onAdoptedRemoteMedia;

  AudioTrack? _pendingTrack;
  Duration _pendingPosition = Duration.zero;
  bool _pendingIsLocalPlaying = false;
  bool _adoptedCurrentSession = false;

  CastState get state => stateNotifier.value;

  Future<void> _syncInitialState() async {
    try {
      final rawState = await _channel.invokeMethod<Map<dynamic, dynamic>>('getState');
      if (rawState != null) {
        _applySessionState(rawState);
      }
      await scanDevices(silent: true);
    } catch (_) {}
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'onDevicesChanged':
        final list = (call.arguments as List<dynamic>?) ?? const [];
        _applyDevices(list);
      case 'onSessionStateChanged':
        final map = call.arguments as Map<dynamic, dynamic>?;
        if (map != null) _applySessionState(map);
      case 'onRemoteMediaAdopted':
        final map = call.arguments as Map<dynamic, dynamic>?;
        if (map != null) _handleAdoptedMedia(map);
      case 'onTrackFinished':
        onTrackFinished?.call();
    }
  }

  void _applyDevices(List<dynamic> rawList) {
    final parsed = rawList.whereType<Map<dynamic, dynamic>>().map((m) {
      return CastDeviceInfo(
        id: (m['id'] as String?) ?? '',
        name: (m['name'] as String?) ?? 'Cast Device',
        model: (m['model'] as String?) ?? '',
        isSelected: (m['isSelected'] as bool?) ?? false,
      );
    }).toList();
    stateNotifier.value = state.copyWith(
      devices: parsed,
      isScanning: false,
    );
  }

  void _applySessionState(Map<dynamic, dynamic> map) {
    final connected = (map['connected'] as bool?) ?? false;
    final wasConnected = state.isConnected;
    if (!connected) {
      _pendingTrack = null;
      _adoptedCurrentSession = false;
      stateNotifier.value = state.copyWith(
        clearConnectedDevice: true,
        isConnecting: false,
        isPlaying: false,
        isBuffering: false,
        position: Duration.zero,
        duration: Duration.zero,
      );
      return;
    }

    final device = CastDeviceInfo(
      id: (map['deviceId'] as String?) ?? '',
      name: (map['deviceName'] as String?) ?? 'Cast Device',
      model: (map['deviceModel'] as String?) ?? '',
      isSelected: true,
    );
    final vol = ((map['volume'] as num?)?.toDouble() ?? state.volume)
        .clamp(0.0, 1.0);
    final playing = (map['isPlaying'] as bool?) ?? false;
    final buffering = (map['isBuffering'] as bool?) ?? false;
    final posMs = (map['positionMs'] as num?)?.toInt() ?? 0;
    final durMs = (map['durationMs'] as num?)?.toInt() ?? 0;

    stateNotifier.value = state.copyWith(
      connectedDevice: device,
      isConnecting: false,
      volume: vol,
      isPlaying: playing,
      isBuffering: buffering,
      position: Duration(milliseconds: posMs),
      duration: durMs > 0 ? Duration(milliseconds: durMs) : state.duration,
    );

    if (!wasConnected && _pendingTrack != null) {
      final track = _pendingTrack!;
      final pos = _pendingPosition;
      final forceLoad = _pendingIsLocalPlaying;
      _pendingTrack = null;
      if (forceLoad) {
        unawaited(loadTrack(track, position: pos));
      } else {
        // Give native SDK a brief window to report any existing running media before loading
        Future<void>.delayed(const Duration(milliseconds: 450), () {
          if (state.isConnected && !_adoptedCurrentSession && !state.isPlaying) {
            unawaited(loadTrack(track, position: pos));
          }
        });
      }
    }
  }

  void _handleAdoptedMedia(Map<dynamic, dynamic> map) {
    _adoptedCurrentSession = true;
    _pendingTrack = null;
    final contentId = (map['contentId'] as String?) ?? '';
    final durMs = (map['durationMs'] as num?)?.toInt() ?? 0;
    final posMs = (map['positionMs'] as num?)?.toInt() ?? 0;
    final isPlaying = (map['isPlaying'] as bool?) ?? false;

    var trackId = map['trackId'] as String?;
    if (trackId == null || trackId.isEmpty) {
      final match = RegExp(r'/Audio/([^/]+)/').firstMatch(contentId);
      trackId = match?.group(1) ?? 'cast_${contentId.hashCode}';
    }

    final kindName = map['kind'] as String?;
    final kind = MediaKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => durMs > 1800000 ? MediaKind.audiobook : MediaKind.music,
    );

    final adopted = AudioTrack(
      id: trackId,
      title: (map['title'] as String?) ?? 'Casting',
      artist: (map['artist'] as String?) ?? '',
      album: map['album'] as String?,
      albumId: map['albumId'] as String?,
      artistId: map['artistId'] as String?,
      streamUrl: contentId,
      artworkUrl: map['artworkUrl'] as String?,
      duration: Duration(milliseconds: durMs > 0 ? durMs : 0),
      kind: kind,
    );
    onAdoptedRemoteMedia?.call(
      adopted,
      Duration(milliseconds: posMs > 0 ? posMs : 0),
      isPlaying,
    );
  }

  Future<void> scanDevices({bool silent = false}) async {
    if (!silent) {
      stateNotifier.value = state.copyWith(isScanning: true);
    }
    try {
      final list = await _channel.invokeMethod<List<dynamic>>('scanDevices');
      if (list != null) {
        _applyDevices(list);
      } else {
        stateNotifier.value = state.copyWith(isScanning: false);
      }
    } catch (e) {
      debugPrint('Cast scan error: $e');
      stateNotifier.value = state.copyWith(isScanning: false);
    }
  }

  Future<void> connect(
    CastDeviceInfo device, {
    AudioTrack? currentTrack,
    Duration position = Duration.zero,
    bool isLocalPlaying = false,
  }) async {
    _pendingTrack = currentTrack;
    _pendingPosition = position;
    _pendingIsLocalPlaying = isLocalPlaying;
    _adoptedCurrentSession = false;
    stateNotifier.value = state.copyWith(isConnecting: true);
    try {
      await _channel.invokeMethod<bool>('connect', {'routeId': device.id});
    } catch (e) {
      debugPrint('Cast connect error: $e');
      stateNotifier.value = state.copyWith(isConnecting: false);
    }
  }

  Future<void> loadTrack(
    AudioTrack track, {
    Duration position = Duration.zero,
  }) async {
    final url = track.fallbackStreamUrl ?? track.streamUrl;
    stateNotifier.value = state.copyWith(
      isPlaying: false,
      isBuffering: true,
      position: position,
      duration: track.duration,
    );
    try {
      await _channel.invokeMethod<bool>('loadTrack', {
        'url': url,
        'title': track.title,
        'artist': track.artist,
        'album': track.album,
        'artworkUrl': track.artworkUrl,
        'positionMs': position.inMilliseconds,
        'trackId': track.id,
        'albumId': track.albumId,
        'artistId': track.artistId,
        'kind': track.kind.name,
      });
    } catch (e) {
      debugPrint('Cast loadTrack error: $e');
    }
  }

  void setVolume(double level) {
    final clamped = level.clamp(0.0, 1.0);
    stateNotifier.value = state.copyWith(volume: clamped);
    unawaited(
      _channel.invokeMethod<void>('setVolume', {'level': clamped}).catchError((_) {}),
    );
  }

  void togglePlayPause(bool play) {
    stateNotifier.value = state.copyWith(isPlaying: play, isBuffering: false);
    unawaited(
      _channel.invokeMethod<void>(play ? 'play' : 'pause').catchError((_) {}),
    );
  }

  void seekTo(Duration position) {
    stateNotifier.value = state.copyWith(position: position);
    unawaited(
      _channel
          .invokeMethod<void>('seekTo', {'positionMs': position.inMilliseconds})
          .catchError((_) {}),
    );
  }

  Future<void> disconnect() async {
    _pendingTrack = null;
    _adoptedCurrentSession = false;
    try {
      await _channel.invokeMethod<void>('disconnect');
    } catch (_) {}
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
