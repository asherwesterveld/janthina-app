import 'dart:math' as math;

import 'package:just_audio/just_audio.dart' show LoopMode;

import '../models/media_models.dart';

class QueueEntry {
  const QueueEntry({required this.entryId, required this.track});

  final String entryId;
  final AudioTrack track;
}

/// Pure-Dart single source of truth for playback queue state, ordering,
/// shuffle (preserving original order), and repeat mode.
class QueueController {
  List<QueueEntry> _entries = const [];
  List<QueueEntry> _originalOrder = const [];
  int _currentIndex = -1;
  bool _shuffleEnabled = false;
  LoopMode _repeatMode = LoopMode.off;
  int _seq = 0;

  QueueEntry _wrap(AudioTrack track) =>
      QueueEntry(entryId: 'q_${++_seq}_${track.id}', track: track);

  List<QueueEntry> get entries => List.unmodifiable(_entries);
  List<AudioTrack> get queue => List.unmodifiable(_entries.map((e) => e.track));
  int get currentIndex => _currentIndex;
  bool get shuffleEnabled => _shuffleEnabled;
  LoopMode get repeatMode => _repeatMode;
  bool get isEmpty => _entries.isEmpty;
  int get length => _entries.length;

  QueueEntry? get currentEntry =>
      (_currentIndex >= 0 && _currentIndex < _entries.length)
      ? _entries[_currentIndex]
      : null;

  AudioTrack? get currentTrack => currentEntry?.track;

  void setQueue(List<AudioTrack> tracks, {int initialIndex = 0}) {
    if (tracks.isEmpty) {
      _entries = const [];
      _originalOrder = const [];
      _currentIndex = -1;
      _shuffleEnabled = false;
      return;
    }
    final wrapped = tracks.map(_wrap).toList();
    _entries = wrapped;
    _originalOrder = List<QueueEntry>.from(wrapped);
    _currentIndex = initialIndex.clamp(0, wrapped.length - 1);
    _shuffleEnabled = false;
  }

  int enqueueNext(AudioTrack track) {
    if (_entries.isEmpty) {
      setQueue([track]);
      return 0;
    }
    final entry = _wrap(track);
    final insertAt = (_currentIndex + 1).clamp(0, _entries.length);
    final nextEntries = List<QueueEntry>.from(_entries)
      ..insert(insertAt, entry);
    _entries = nextEntries;
    if (_shuffleEnabled) {
      _originalOrder = [..._originalOrder, entry];
    } else {
      _originalOrder = List<QueueEntry>.from(nextEntries);
    }
    return insertAt;
  }

  int enqueueLast(AudioTrack track) {
    if (_entries.isEmpty) {
      setQueue([track]);
      return 0;
    }
    final entry = _wrap(track);
    final nextEntries = List<QueueEntry>.from(_entries)..add(entry);
    _entries = nextEntries;
    _originalOrder = [..._originalOrder, entry];
    return nextEntries.length - 1;
  }

  bool reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _entries.length) return false;
    if (newIndex < 0 || newIndex >= _entries.length || oldIndex == newIndex) {
      return false;
    }
    final list = List<QueueEntry>.from(_entries);
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    _entries = list;

    if (oldIndex == _currentIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex -= 1;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex += 1;
    }

    if (!_shuffleEnabled) {
      _originalOrder = List<QueueEntry>.from(list);
    }
    return true;
  }

  ({bool removed, bool removedCurrent, int newIndex}) removeAt(int index) {
    if (index < 0 || index >= _entries.length || _entries.length <= 1) {
      return (removed: false, removedCurrent: false, newIndex: _currentIndex);
    }
    final list = List<QueueEntry>.from(_entries);
    final removedEntry = list.removeAt(index);
    _entries = list;
    _originalOrder = _originalOrder
        .where((e) => e.entryId != removedEntry.entryId)
        .toList();

    final removedCurrent = index == _currentIndex;
    if (index < _currentIndex) {
      _currentIndex -= 1;
    } else if (removedCurrent) {
      _currentIndex = _currentIndex.clamp(0, list.length - 1);
    }
    return (
      removed: true,
      removedCurrent: removedCurrent,
      newIndex: _currentIndex,
    );
  }

  void toggleShuffle({math.Random? random}) {
    if (!_shuffleEnabled) {
      _shuffleEnabled = true;
      if (_entries.length > 2) {
        _originalOrder = List<QueueEntry>.from(_entries);
        final current = currentEntry;
        final rest =
            _entries.where((e) => e.entryId != current?.entryId).toList()
              ..shuffle(random);
        _entries = [?current, ...rest];
        _currentIndex = 0;
      }
    } else {
      _shuffleEnabled = false;
      if (_originalOrder.isNotEmpty) {
        final activeEntryId = currentEntry?.entryId;
        _entries = List<QueueEntry>.from(_originalOrder);
        if (activeEntryId != null) {
          final restoredIdx = _entries.indexWhere(
            (e) => e.entryId == activeEntryId,
          );
          _currentIndex = restoredIdx >= 0 ? restoredIdx : 0;
        } else {
          _currentIndex = _currentIndex.clamp(0, _entries.length - 1);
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
    if (_entries.isEmpty) return null;
    final next = _currentIndex + 1;
    if (next < _entries.length) return next;
    return _repeatMode == LoopMode.all ? 0 : null;
  }

  int? previousIndex() {
    if (_entries.isEmpty) return null;
    final prev = _currentIndex - 1;
    if (prev >= 0) return prev;
    return 0;
  }

  bool jumpTo(int index) {
    if (index < 0 || index >= _entries.length) return false;
    _currentIndex = index;
    return true;
  }

  int? syncIndexByEntryId(String entryId) {
    final found = _entries.indexWhere((e) => e.entryId == entryId);
    if (found < 0) return null;
    _currentIndex = found;
    return found;
  }

  int? syncIndexByTrackId(String trackId) {
    final found = _entries.indexWhere((e) => e.track.id == trackId);
    if (found < 0) return null;
    _currentIndex = found;
    return found;
  }

  void replaceCurrentTrack(AudioTrack updated) {
    if (_currentIndex < 0 || _currentIndex >= _entries.length) return;
    final list = List<QueueEntry>.from(_entries);
    final oldEntry = list[_currentIndex];
    final nextEntry = QueueEntry(entryId: oldEntry.entryId, track: updated);
    list[_currentIndex] = nextEntry;
    _entries = list;
    _originalOrder = _originalOrder
        .map((e) => e.entryId == oldEntry.entryId ? nextEntry : e)
        .toList();
  }
}
