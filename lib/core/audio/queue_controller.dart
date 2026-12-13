import 'dart:math' as math;
import 'package:just_audio/just_audio.dart' show LoopMode;
import '../models/media_models.dart';

/// Pure-Dart single source of truth for playback queue state, ordering,
/// shuffle (preserving original order), and repeat mode.
class QueueController {
  List<AudioTrack> _queue = const [];
  List<AudioTrack> _originalOrder = const [];
  int _currentIndex = -1;
  bool _shuffleEnabled = false;
  LoopMode _repeatMode = LoopMode.off;

  List<AudioTrack> get queue => List.unmodifiable(_queue);
  int get currentIndex => _currentIndex;
  bool get shuffleEnabled => _shuffleEnabled;
  LoopMode get repeatMode => _repeatMode;
  bool get isEmpty => _queue.isEmpty;
  int get length => _queue.length;

  AudioTrack? get currentTrack =>
      (_currentIndex >= 0 && _currentIndex < _queue.length)
          ? _queue[_currentIndex]
          : null;

  void setQueue(List<AudioTrack> tracks, {int initialIndex = 0}) {
    if (tracks.isEmpty) {
      _queue = const [];
      _originalOrder = const [];
      _currentIndex = -1;
      _shuffleEnabled = false;
      return;
    }
    final copy = List<AudioTrack>.from(tracks);
    _queue = copy;
    _originalOrder = List<AudioTrack>.from(copy);
    _currentIndex = initialIndex.clamp(0, copy.length - 1);
    _shuffleEnabled = false;
  }

  int enqueueNext(AudioTrack track) {
    if (_queue.isEmpty) {
      setQueue([track]);
      return 0;
    }
    final insertAt = (_currentIndex + 1).clamp(0, _queue.length);
    final nextQueue = List<AudioTrack>.from(_queue)..insert(insertAt, track);
    _queue = nextQueue;
    if (_shuffleEnabled) {
      _originalOrder = [..._originalOrder, track];
    } else {
      _originalOrder = List<AudioTrack>.from(nextQueue);
    }
    return insertAt;
  }

  int enqueueLast(AudioTrack track) {
    if (_queue.isEmpty) {
      setQueue([track]);
      return 0;
    }
    final nextQueue = List<AudioTrack>.from(_queue)..add(track);
    _queue = nextQueue;
    _originalOrder = [..._originalOrder, track];
    return nextQueue.length - 1;
  }

  bool reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return false;
    if (newIndex < 0 || newIndex >= _queue.length || oldIndex == newIndex) {
      return false;
    }
    final list = List<AudioTrack>.from(_queue);
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    _queue = list;

    if (oldIndex == _currentIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex -= 1;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex += 1;
    }

    if (!_shuffleEnabled) {
      _originalOrder = List<AudioTrack>.from(list);
    }
    return true;
  }

  ({bool removed, bool removedCurrent, int newIndex}) removeAt(int index) {
    if (index < 0 || index >= _queue.length || _queue.length <= 1) {
      return (removed: false, removedCurrent: false, newIndex: _currentIndex);
    }
    final list = List<AudioTrack>.from(_queue);
    final removedTrack = list.removeAt(index);
    _queue = list;
    _originalOrder =
        _originalOrder.where((t) => t.id != removedTrack.id).toList();

    final removedCurrent = index == _currentIndex;
    if (index < _currentIndex) {
      _currentIndex -= 1;
    } else if (removedCurrent) {
      _currentIndex = _currentIndex.clamp(0, list.length - 1);
    }
    return (removed: true, removedCurrent: removedCurrent, newIndex: _currentIndex);
  }

  void toggleShuffle({math.Random? random}) {
    if (!_shuffleEnabled) {
      _shuffleEnabled = true;
      if (_queue.length > 2) {
        _originalOrder = List<AudioTrack>.from(_queue);
        final current = currentTrack;
        final rest = _queue.where((t) => t.id != current?.id).toList()
          ..shuffle(random);
        _queue = [?current, ...rest];
        _currentIndex = 0;
      }
    } else {
      _shuffleEnabled = false;
      if (_originalOrder.isNotEmpty) {
        final activeId = currentTrack?.id;
        _queue = List<AudioTrack>.from(_originalOrder);
        if (activeId != null) {
          final restoredIdx = _queue.indexWhere((t) => t.id == activeId);
          _currentIndex = restoredIdx >= 0 ? restoredIdx : 0;
        } else {
          _currentIndex = _currentIndex.clamp(0, _queue.length - 1);
        }
      }
    }
  }

  LoopMode cycleRepeatMode() {
    _repeatMode = switch (_repeatMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    return _repeatMode;
  }

  int? nextIndex() {
    if (_queue.isEmpty) return null;
    final next = _currentIndex + 1;
    if (next < _queue.length) return next;
    return _repeatMode == LoopMode.all ? 0 : null;
  }

  int? previousIndex() {
    if (_queue.isEmpty) return null;
    final prev = _currentIndex - 1;
    if (prev >= 0) return prev;
    return 0;
  }

  bool jumpTo(int index) {
    if (index < 0 || index >= _queue.length) return false;
    _currentIndex = index;
    return true;
  }

  int? syncIndexByTrackId(String trackId) {
    final found = _queue.indexWhere((t) => t.id == trackId);
    if (found < 0) return null;
    _currentIndex = found;
    return found;
  }

  void replaceCurrentTrack(AudioTrack updated) {
    if (_currentIndex < 0 || _currentIndex >= _queue.length) return;
    final list = List<AudioTrack>.from(_queue);
    list[_currentIndex] = updated;
    _queue = list;
    _originalOrder = _originalOrder
        .map((t) => t.id == updated.id ? updated : t)
        .toList();
  }
}
