import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../api/stream_resolver.dart';
import '../logging/app_logger.dart';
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
    this.isSupported = true,
    this.devices = const [],
    this.connectedDevice,
    this.isScanning = false,
    this.isConnecting = false,
    this.volume = 0.6,
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.currentTrackId,
  });

  final bool isSupported;
  final List<CastDeviceInfo> devices;
  final CastDeviceInfo? connectedDevice;
  final bool isScanning;
  final bool isConnecting;
  final double volume;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final String? currentTrackId;

  bool get isConnected => connectedDevice != null;

  CastState copyWith({
    bool? isSupported,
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
    String? currentTrackId,
    bool clearTrackId = false,
  }) {
    return CastState(
      isSupported: isSupported ?? this.isSupported,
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
      currentTrackId: clearTrackId
          ? null
          : (currentTrackId ?? this.currentTrackId),
    );
  }
}

class CastManager {
  CastManager({this.streamResolver}) {
    if (_isPlatformSupported) {
      _channel.setMethodCallHandler(_handleNativeCall);
      unawaited(_syncInitialState());
    }
  }

  StreamResolver? streamResolver;

  void setStreamResolver(StreamResolver resolver) {
    streamResolver = resolver;
  }

  static const _channel = MethodChannel('app.janthina.player/cast');
  bool _detached = false;
  bool get _isPlatformSupported =>
      !_detached &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  bool get _isCastSupported => _isPlatformSupported && state.isSupported;

  Future<void> detach() async {
    if (_detached) return;
    onTrackFinished = null;
    onCustomMessage = null;
    onSpeakerIdle = null;
    onAdoptedRemoteMedia = null;
    if (_isPlatformSupported) _channel.setMethodCallHandler(null);
    final done = disconnect();
    _detached = true;
    await done;
  }

  final ValueNotifier<CastState> stateNotifier = ValueNotifier<CastState>(
    const CastState(),
  );

  VoidCallback? onTrackFinished;
  void Function(String namespace, Map<String, dynamic> payload)?
  onCustomMessage;
  VoidCallback? onSpeakerIdle;
  void Function(
    AudioTrack track,
    List<AudioTrack> adoptedQueue,
    Duration position,
    bool isPlaying,
  )?
  onAdoptedRemoteMedia;

  List<AudioTrack> _pendingQueue = const [];
  List<AudioTrack> _activeQueue = const [];
  int _pendingIndex = 0;
  Duration _pendingPosition = Duration.zero;
  bool? _optimisticPlaying;
  DateTime? _optimisticPlayingUntil;
  Duration? _optimisticPosition;
  DateTime? _optimisticPositionUntil;

  CastState get state => stateNotifier.value;

  Future<void> _syncInitialState() async {
    try {
      final rawState = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getState',
      );
      if (_detached) return;
      if (rawState != null) {
        _applySessionState(rawState);
      } else {
        final supported = await _channel.invokeMethod<bool>('isSupported');
        if (!_detached && supported != null) {
          stateNotifier.value = state.copyWith(isSupported: supported);
        }
      }
      if (state.isSupported) {
        await scanDevices(silent: true);
      }
    } catch (e) {
      AppLogger.instance.log('Cast _syncInitialState failed: $e', level: 'D');
    }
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
      case 'onSpeakerIdle':
        _handleSpeakerIdle();
      case 'onTrackFinished':
        onTrackFinished?.call();
      case 'onCustomMessage':
        final map = call.arguments as Map<dynamic, dynamic>?;
        final ns = (map?['namespace'] as String?) ?? '';
        final rawPayload = (map?['payload'] as String?) ?? '';
        if (ns.isNotEmpty && rawPayload.isNotEmpty) {
          try {
            final decoded = jsonDecode(rawPayload);
            if (decoded is Map<dynamic, dynamic>) {
              onCustomMessage?.call(ns, Map<String, dynamic>.from(decoded));
            }
          } catch (e) {
            AppLogger.instance.log(
              'Cast custom message decode failed: $e',
              level: 'W',
            );
          }
        }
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
    stateNotifier.value = state.copyWith(devices: parsed, isScanning: false);
  }

  void _applySessionState(Map<dynamic, dynamic> map) {
    final supported = (map['supported'] as bool?) ?? state.isSupported;
    final connected = supported && ((map['connected'] as bool?) ?? false);
    if (!connected) {
      _activeQueue = const [];
      _pendingQueue = const [];
      _optimisticPlaying = null;
      _optimisticPlayingUntil = null;
      _optimisticPosition = null;
      _optimisticPositionUntil = null;
      stateNotifier.value = state.copyWith(
        isSupported: supported,
        clearConnectedDevice: true,
        clearTrackId: true,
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
    final vol = ((map['volume'] as num?)?.toDouble() ?? state.volume).clamp(
      0.0,
      1.0,
    );
    final playing = (map['isPlaying'] as bool?) ?? false;
    final buffering = (map['isBuffering'] as bool?) ?? false;
    final posMs = (map['positionMs'] as num?)?.toInt() ?? 0;
    final durMs = (map['durationMs'] as num?)?.toInt() ?? 0;
    final trackId = map['currentTrackId'] as String?;

    var effectivePos =
        (posMs == 0 &&
            ((buffering && state.position > Duration.zero) ||
                (_pendingQueue.isNotEmpty &&
                    !playing &&
                    state.position > Duration.zero)))
        ? state.position
        : Duration(milliseconds: posMs);

    final now = DateTime.now();
    var effectivePlaying = buffering ? state.isPlaying : playing;
    if (_optimisticPlaying != null && _optimisticPlayingUntil != null) {
      if (now.isAfter(_optimisticPlayingUntil!) ||
          (!buffering && playing == _optimisticPlaying)) {
        _optimisticPlaying = null;
        _optimisticPlayingUntil = null;
      } else {
        effectivePlaying = _optimisticPlaying!;
      }
    }

    if (_optimisticPosition != null && _optimisticPositionUntil != null) {
      if (now.isAfter(_optimisticPositionUntil!) ||
          (effectivePos - _optimisticPosition!).abs() <=
              const Duration(seconds: 3)) {
        _optimisticPosition = null;
        _optimisticPositionUntil = null;
      } else {
        effectivePos = _optimisticPosition!;
      }
    }

    stateNotifier.value = state.copyWith(
      isSupported: supported,
      connectedDevice: device,
      isConnecting: false,
      volume: vol,
      isPlaying: effectivePlaying,
      isBuffering: false,
      position: effectivePos,
      duration: durMs > 0 ? Duration(milliseconds: durMs) : state.duration,
      currentTrackId: trackId,
    );
  }

  AudioTrack _parseAdoptedTrack(Map<dynamic, dynamic> map) {
    final contentId = (map['contentId'] as String?) ?? '';
    final durMs = (map['durationMs'] as num?)?.toInt() ?? 0;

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

    return AudioTrack(
      id: trackId,
      title: (map['title'] as String?) ?? 'Casting',
      artist: (map['artist'] as String?) ?? '',
      album: map['album'] as String?,
      albumId: map['albumId'] as String?,
      artistId: map['artistId'] as String?,
      source: kind == MediaKind.podcast
          ? MediaSource.podcast
          : MediaSource.jellyfin,
      externalUrl: kind == MediaKind.podcast ? contentId : null,
      artworkUrl: map['artworkUrl'] as String?,
      duration: Duration(milliseconds: durMs > 0 ? durMs : 0),
      kind: kind,
    );
  }

  void _handleAdoptedMedia(Map<dynamic, dynamic> map) {
    // Speaker ALWAYS wins: discard any pending local queue load!
    _pendingQueue = const [];
    final posMs = (map['positionMs'] as num?)?.toInt() ?? 0;
    final isPlaying = (map['isPlaying'] as bool?) ?? false;
    final adopted = _parseAdoptedTrack(map);

    final rawQueue = (map['queue'] as List<dynamic>?) ?? const [];
    final adoptedQueue = rawQueue
        .whereType<Map<dynamic, dynamic>>()
        .map(_parseAdoptedTrack)
        .toList();

    _activeQueue = adoptedQueue.isNotEmpty
        ? List<AudioTrack>.from(adoptedQueue)
        : [adopted];

    onAdoptedRemoteMedia?.call(
      adopted,
      adoptedQueue,
      Duration(milliseconds: posMs > 0 ? posMs : 0),
      isPlaying,
    );
  }

  void _handleSpeakerIdle() {
    if (!state.isConnected) return;
    if (_pendingQueue.isNotEmpty) {
      final q = _pendingQueue;
      final idx = _pendingIndex;
      final pos = _pendingPosition;
      _pendingQueue = const [];
      unawaited(loadQueue(q, startIndex: idx, position: pos));
      return;
    }
    onSpeakerIdle?.call();
  }

  Future<void> syncMediaRouterSession() async {
    if (!_isCastSupported) return;
    try {
      await _channel.invokeMethod<void>('syncMediaRouter');
    } catch (e) {
      AppLogger.instance.log('Cast syncMediaRouter failed: $e', level: 'D');
    }
  }

  Future<void> scanDevices({bool silent = false}) async {
    if (!_isCastSupported) return;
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
      AppLogger.instance.log('Cast scan error: $e', level: 'W');
      stateNotifier.value = state.copyWith(isScanning: false);
    }
  }

  Future<void> connect(
    CastDeviceInfo device, {
    List<AudioTrack> queue = const [],
    int startIndex = 0,
    Duration position = Duration.zero,
  }) async {
    if (!_isCastSupported) return;
    _pendingQueue = queue;
    _pendingIndex = startIndex;
    _pendingPosition = position;
    if (position > Duration.zero) {
      _optimisticPosition = position;
      _optimisticPositionUntil = DateTime.now().add(
        const Duration(milliseconds: 4500),
      );
    }
    stateNotifier.value = state.copyWith(
      isConnecting: true,
      position: position > Duration.zero ? position : state.position,
    );
    try {
      await _channel.invokeMethod<bool>('connect', {'routeId': device.id});
    } catch (e) {
      AppLogger.instance.log('Cast connect error: $e', level: 'W');
      stateNotifier.value = state.copyWith(isConnecting: false);
    }
  }

  String _castUrlForTrack(AudioTrack track) {
    final resolved = streamResolver?.resolve(track, target: StreamTarget.cast);
    if (resolved != null && resolved.url.isNotEmpty) {
      return resolved.url;
    }
    return track.externalUrl ?? '';
  }

  Map<String, dynamic> _serializeTrack(AudioTrack track) {
    return {
      'url': _castUrlForTrack(track),
      'title': track.title,
      'artist': track.artist,
      'album': track.album,
      'artworkUrl': track.artworkUrl,
      'trackId': track.id,
      'albumId': track.albumId,
      'artistId': track.artistId,
      'kind': track.kind.name,
      'durationMs': track.duration.inMilliseconds,
    };
  }

  Future<void> loadQueue(
    List<AudioTrack> tracks, {
    int startIndex = 0,
    Duration position = Duration.zero,
    double speed = 1.0,
  }) async {
    if (!_isCastSupported || tracks.isEmpty) return;
    _activeQueue = List<AudioTrack>.from(tracks);
    final safeIdx = startIndex.clamp(0, tracks.length - 1);
    final current = tracks[safeIdx];
    final now = DateTime.now();
    _optimisticPlaying = true;
    _optimisticPlayingUntil = now.add(const Duration(milliseconds: 2500));
    if (position > Duration.zero) {
      _optimisticPosition = position;
      _optimisticPositionUntil = now.add(const Duration(milliseconds: 4500));
    }
    stateNotifier.value = state.copyWith(
      isPlaying: true,
      isBuffering: false,
      position: position,
      duration: current.duration,
      currentTrackId: current.id,
    );
    try {
      await _channel.invokeMethod<bool>('loadQueue', {
        'tracks': tracks.map(_serializeTrack).toList(),
        'startIndex': safeIdx,
        'positionMs': position.inMilliseconds,
        'playbackRate': speed,
      });
    } catch (e) {
      AppLogger.instance.log('Cast loadQueue error: $e', level: 'W');
    }
  }

  Future<void> loadTrack(
    AudioTrack track, {
    Duration position = Duration.zero,
  }) => loadQueue([track], position: position);

  Future<bool> jumpToTrackId(String trackId) async {
    if (!_isCastSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('jumpToTrackId', {
        'trackId': trackId,
      });
      return ok ?? false;
    } catch (e) {
      AppLogger.instance.log('Cast jumpToTrackId failed: $e', level: 'W');
      return false;
    }
  }

  Future<void> setPlaybackRate(double speed) async {
    if (!_isCastSupported || !state.isConnected) return;
    try {
      await _channel.invokeMethod<void>('setPlaybackRate', {'rate': speed});
    } catch (e) {
      AppLogger.instance.log('Cast setPlaybackRate error: $e', level: 'W');
    }
  }

  void setVolume(double level) {
    if (!_isCastSupported) return;
    final clamped = level.clamp(0.0, 1.0);
    stateNotifier.value = state.copyWith(volume: clamped);
    unawaited(
      _channel.invokeMethod<void>('setVolume', {'level': clamped}).catchError((
        Object e,
      ) {
        AppLogger.instance.log('Cast setVolume failed: $e', level: 'D');
      }),
    );
  }

  void togglePlayPause(bool play) {
    if (!_isCastSupported) return;
    _optimisticPlaying = play;
    _optimisticPlayingUntil = DateTime.now().add(
      const Duration(milliseconds: 1400),
    );
    stateNotifier.value = state.copyWith(isPlaying: play, isBuffering: false);
    unawaited(
      _channel.invokeMethod<void>(play ? 'play' : 'pause').catchError((
        Object e,
      ) {
        AppLogger.instance.log('Cast togglePlayPause failed: $e', level: 'W');
      }),
    );
  }

  int _seekRequest = 0;
  Future<bool> seekTo(Duration position) async {
    if (!_isCastSupported || !state.isConnected || position.isNegative) {
      return false;
    }
    final request = ++_seekRequest;
    final before = state;
    try {
      final ok = await _channel
          .invokeMethod<bool>('seekTo', {'positionMs': position.inMilliseconds})
          .timeout(const Duration(seconds: 10));
      if (ok != true ||
          !_isCastSupported ||
          request != _seekRequest ||
          !state.isConnected ||
          state.currentTrackId != before.currentTrackId ||
          state.connectedDevice?.id != before.connectedDevice?.id) {
        return false;
      }
    } catch (e) {
      AppLogger.instance.log('Cast seekTo failed: $e', level: 'W');
      return false;
    }
    final now = DateTime.now();
    _optimisticPlaying = state.isPlaying;
    _optimisticPlayingUntil = now.add(const Duration(milliseconds: 1400));
    _optimisticPosition = position;
    _optimisticPositionUntil = now.add(const Duration(milliseconds: 1200));
    stateNotifier.value = state.copyWith(position: position);
    return true;
  }

  Future<bool> replaceUpcoming(
    AudioTrack current,
    List<AudioTrack> upcoming,
  ) async {
    if (!_isCastSupported || !state.isConnected) return false;
    _activeQueue = [current, ...upcoming];
    try {
      final ok = await _channel.invokeMethod<bool>('replaceUpcoming', {
        'tracks': upcoming.take(20).map(_serializeTrack).toList(),
      });
      return ok != false;
    } catch (e) {
      AppLogger.instance.log('Cast replaceUpcoming failed: $e', level: 'W');
      return false;
    }
  }

  Future<bool> _syncUpcomingAfterFallback() async {
    if (_activeQueue.isEmpty) return true;
    final curId = state.currentTrackId;
    final curIdx = curId != null
        ? _activeQueue.indexWhere((t) => t.id == curId)
        : 0;
    final safeIdx = curIdx >= 0 ? curIdx : 0;
    return replaceUpcoming(
      _activeQueue[safeIdx],
      _activeQueue.sublist(safeIdx + 1),
    );
  }

  Future<void> insertTrack(int index, AudioTrack track) async {
    if (!_isCastSupported || !state.isConnected) return;
    final previousQueue = _activeQueue;
    final beforeTrackId = (index >= 0 && index < previousQueue.length)
        ? previousQueue[index].id
        : null;
    final safeIdx = index.clamp(0, previousQueue.length);
    final nextQueue = List<AudioTrack>.from(previousQueue)
      ..insert(safeIdx, track);
    try {
      final ok = await _channel.invokeMethod<bool>('insertTrack', {
        'track': _serializeTrack(track),
        'beforeTrackId': beforeTrackId,
      });
      if (ok != true) {
        _activeQueue = nextQueue;
        final synced = await _syncUpcomingAfterFallback();
        if (!synced) {
          throw StateError('Cast insertTrack fallback sync failed');
        }
        return;
      }
      _activeQueue = nextQueue;
    } catch (e) {
      _activeQueue = previousQueue;
      AppLogger.instance.log('Cast insertTrack failed: $e', level: 'W');
      rethrow;
    }
  }

  Future<void> appendTrack(AudioTrack track) async {
    if (!_isCastSupported || !state.isConnected) return;
    final previousQueue = _activeQueue;
    final nextQueue = [...previousQueue, track];
    try {
      final ok = await _channel.invokeMethod<bool>('insertTrack', {
        'track': _serializeTrack(track),
        'beforeTrackId': null,
      });
      if (ok != true) {
        _activeQueue = nextQueue;
        final synced = await _syncUpcomingAfterFallback();
        if (!synced) {
          throw StateError('Cast appendTrack fallback sync failed');
        }
        return;
      }
      _activeQueue = nextQueue;
    } catch (e) {
      _activeQueue = previousQueue;
      AppLogger.instance.log('Cast appendTrack failed: $e', level: 'W');
      rethrow;
    }
  }

  Future<void> removeTrackAt(int index) async {
    if (!_isCastSupported || !state.isConnected) return;
    if (index < 0 || index >= _activeQueue.length) return;
    final track = _activeQueue[index];
    _activeQueue = List<AudioTrack>.from(_activeQueue)..removeAt(index);
    try {
      final ok = await _channel.invokeMethod<bool>('removeTrack', {
        'trackId': track.id,
      });
      if (ok != true) {
        await _syncUpcomingAfterFallback();
      }
    } catch (e) {
      AppLogger.instance.log('Cast removeTrackAt failed: $e', level: 'W');
    }
  }

  bool _moving = false;

  Future<bool> moveTrack(
    int oldIndex,
    int newIndex, {
    List<AudioTrack>? fullQueue,
  }) async {
    final original = _activeQueue;
    final tracks = fullQueue ?? original;
    final deviceId = state.connectedDevice?.id;
    if (!_isCastSupported ||
        deviceId == null ||
        _moving ||
        oldIndex < 0 ||
        oldIndex >= tracks.length ||
        newIndex < 0 ||
        newIndex >= tracks.length ||
        oldIndex == newIndex) {
      return false;
    }
    final expectedIds = tracks.map((t) => t.id).toList();
    final list = List<AudioTrack>.from(tracks);
    final item = list.removeAt(oldIndex);
    final beforeTrackId = newIndex < list.length ? list[newIndex].id : null;
    bool unique(String id) =>
        id.isNotEmpty && expectedIds.indexOf(id) == expectedIds.lastIndexOf(id);
    final idsUnique =
        unique(item.id) && (beforeTrackId == null || unique(beforeTrackId));
    // After shuffle or adoption our mirror may only cover a contiguous slice.
    final source = original.indexWhere((t) => t.id == item.id);
    final offset = oldIndex - source;
    final inWindow =
        idsUnique &&
        source >= 0 &&
        offset >= 0 &&
        offset + original.length <= tracks.length &&
        newIndex >= offset &&
        newIndex < offset + original.length &&
        List.generate(
          original.length,
          (i) => original[i].id == expectedIds[offset + i],
        ).every((ok) => ok);
    list.insert(newIndex, item);

    Future<bool> fallbackReplace() async {
      if (!_isCastSupported ||
          state.connectedDevice?.id != deviceId ||
          !identical(_activeQueue, original)) {
        return false;
      }
      final curId = state.currentTrackId;
      final curIdx = curId != null ? list.indexWhere((t) => t.id == curId) : 0;
      if (curIdx < 0 || curIdx >= list.length) return false;
      return replaceUpcoming(list[curIdx], list.sublist(curIdx + 1));
    }

    _moving = true;
    try {
      if (!inWindow) {
        return await fallbackReplace();
      }
      final ok = await _channel.invokeMethod<bool>('moveTrack', {
        'expectedIds': expectedIds,
        'trackId': item.id,
        'beforeTrackId': beforeTrackId,
      });
      if (!_isCastSupported ||
          state.connectedDevice?.id != deviceId ||
          !identical(_activeQueue, original)) {
        return false;
      }
      if (ok == true) {
        _activeQueue = list.sublist(offset, offset + original.length);
        return true;
      }
      return await fallbackReplace();
    } catch (e) {
      AppLogger.instance.log('Cast moveTrack failed: $e', level: 'W');
      return false;
    } finally {
      _moving = false;
    }
  }

  Future<void> setRepeatMode(String mode) async {
    if (!_isCastSupported || !state.isConnected) return;
    try {
      await _channel.invokeMethod<void>('setRepeatMode', {'mode': mode});
    } catch (e) {
      AppLogger.instance.log('Cast setRepeatMode failed: $e', level: 'W');
    }
  }

  Future<void> sendCustomMessage(
    String namespace,
    Map<String, dynamic> payload,
  ) async {
    if (!_isCastSupported || !state.isConnected) return;
    try {
      await _channel.invokeMethod<bool>('sendCustomMessage', {
        'namespace': namespace,
        'payload': jsonEncode(payload),
      });
    } catch (e) {
      AppLogger.instance.log('Cast sendCustomMessage failed: $e', level: 'D');
    }
  }

  Future<void> disconnect() async {
    if (!_isCastSupported) return;
    _activeQueue = const [];
    _pendingQueue = const [];
    try {
      await _channel.invokeMethod<void>('disconnect');
    } catch (e) {
      AppLogger.instance.log('Cast disconnect failed: $e', level: 'D');
    }
    stateNotifier.value = state.copyWith(
      clearConnectedDevice: true,
      clearTrackId: true,
      isConnecting: false,
      isPlaying: false,
      isBuffering: false,
      position: Duration.zero,
      duration: Duration.zero,
    );
  }
}
