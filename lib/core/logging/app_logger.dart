import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class LogEntry {
  const LogEntry({
    required this.timestamp,
    required this.level,
    required this.message,
  });

  final DateTime timestamp;
  final String level;
  final String message;

  String formatLine() {
    final hh = timestamp.hour.toString().padLeft(2, '0');
    final mm = timestamp.minute.toString().padLeft(2, '0');
    final ss = timestamp.second.toString().padLeft(2, '0');
    final ms = timestamp.millisecond.toString().padLeft(3, '0');
    return '$hh:$mm:$ss.$ms [$level] $message';
  }
}

/// Lightweight in-app log ring buffer + rolling file logger.
class AppLogger {
  AppLogger._();

  static final AppLogger instance = AppLogger._();

  static const int maxEntries = 2000;
  static const int _maxFileBytes = 2 * 1024 * 1024;
  static const int _preloadLines = 400;

  final List<LogEntry> _entries = [];
  final ValueNotifier<int> revisionNotifier = ValueNotifier<int>(0);

  File? _logFile;
  bool _initialized = false;
  DebugPrintCallback? _originalDebugPrint;
  FlutterExceptionHandler? _originalOnError;
  bool Function(Object, StackTrace)? _originalPlatformOnError;
  Future<void> _writeChain = Future<void>.value();

  List<LogEntry> get entries => List.unmodifiable(_entries);

  Future<void> init({bool hookGlobals = true}) async {
    if (_initialized) return;
    _initialized = true;

    try {
      final docs = await getApplicationDocumentsDirectory();
      final logsDir = Directory(p.join(docs.path, 'logs'));
      if (!logsDir.existsSync()) {
        await logsDir.create(recursive: true);
      }
      final file = File(p.join(logsDir.path, 'janthina.log'));
      if (file.existsSync()) {
        final stat = await file.stat();
        if (stat.size > _maxFileBytes) {
          await file.writeAsString('', flush: true);
        } else {
          final lines = await file.readAsLines();
          final tail = lines.length > _preloadLines
              ? lines.sublist(lines.length - _preloadLines)
              : lines;
          final now = DateTime.now();
          for (final line in tail) {
            if (line.trim().isEmpty) continue;
            _entries.add(LogEntry(timestamp: now, level: 'I', message: line));
          }
          _notify();
        }
      } else {
        await file.create(recursive: true);
      }
      _logFile = file;
    } catch (_) {
      // Keep running with in-memory ring buffer if filesystem is unavailable.
    }

    if (hookGlobals) {
      _originalDebugPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null && message.isNotEmpty) {
          log(message);
        }
        _originalDebugPrint?.call(message, wrapWidth: wrapWidth);
      };

      _originalOnError = FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails details) {
        log(
          'FlutterError: ${details.exceptionAsString()}',
          level: 'E',
        );
        _originalOnError?.call(details);
      };

      _originalPlatformOnError = PlatformDispatcher.instance.onError;
      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        log('Uncaught error: $error\n$stack', level: 'E');
        return _originalPlatformOnError?.call(error, stack) ?? false;
      };
    }
  }

  static String _inferLevel(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('error') ||
        lower.contains('exception') ||
        lower.contains('failed')) {
      return 'E';
    }
    if (lower.contains('warn')) {
      return 'W';
    }
    return 'I';
  }

  static String redact(String message) {
    var out = message.replaceAllMapped(
      RegExp(r'(api_key=)[^&\s]+', caseSensitive: false),
      (m) => '${m[1]}[REDACTED]',
    );
    out = out.replaceAllMapped(
      RegExp(r'(Token=)"?[^",\s]+"?', caseSensitive: false),
      (m) => '${m[1]}[REDACTED]',
    );
    out = out.replaceAllMapped(
      RegExp(r'(X-Emby-Token\s*[:=]\s*)[^\s,;]+', caseSensitive: false),
      (m) => '${m[1]}[REDACTED]',
    );
    out = out.replaceAllMapped(
      RegExp(r'(Authorization\s*[:=]\s*)[^\r\n]+', caseSensitive: false),
      (m) => '${m[1]}[REDACTED]',
    );
    return out;
  }

  void log(String message, {String? level}) {
    final safeMessage = redact(message);
    final resolvedLevel = level ?? _inferLevel(safeMessage);
    final entry = LogEntry(
      timestamp: DateTime.now(),
      level: resolvedLevel,
      message: safeMessage,
    );
    _entries.add(entry);
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
    _notify();
    _appendLineAsync(entry.formatLine());
  }

  void _appendLineAsync(String line) {
    final file = _logFile;
    if (file == null) return;
    _writeChain = _writeChain.then((_) async {
      try {
        await file.writeAsString('$line\n', mode: FileMode.append);
      } catch (_) {}
    });
  }

  List<LogEntry> filter({String query = '', String category = 'all'}) {
    final q = query.trim().toLowerCase();
    return _entries.where((e) {
      switch (category) {
        case 'errors':
          if (e.level != 'E') return false;
        case 'cast':
          if (!e.message.toLowerCase().contains('cast')) return false;
        case 'playback':
          final lower = e.message.toLowerCase();
          if (!lower.contains('playback') &&
              !lower.contains('audio') &&
              !lower.contains('player') &&
              !lower.contains('queue')) {
            return false;
          }
      }
      if (q.isEmpty) return true;
      return e.message.toLowerCase().contains(q) ||
          e.level.toLowerCase().contains(q);
    }).toList();
  }

  String formatAll({String query = '', String category = 'all'}) {
    return filter(query: query, category: category)
        .map((e) => e.formatLine())
        .join('\n');
  }

  String _exportFileName() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final mo = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final h = now.hour.toString().padLeft(2, '0');
    final mi = now.minute.toString().padLeft(2, '0');
    final s = now.second.toString().padLeft(2, '0');
    return 'janthina_logs_$y$mo${d}_$h$mi$s.log';
  }

  Future<File> saveExportFile() async {
    final name = _exportFileName();
    final content = formatAll();
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final ext = await getExternalStorageDirectory();
        if (ext != null) {
          final dir = Directory(p.join(ext.path, 'logs'));
          await dir.create(recursive: true);
          final target = File(p.join(dir.path, name));
          await target.writeAsString(content, flush: true);
          return target;
        }
      } catch (_) {}
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'logs'));
    await dir.create(recursive: true);
    final target = File(p.join(dir.path, name));
    await target.writeAsString(content, flush: true);
    return target;
  }

  Future<File> writeTempShareFile() async {
    final tempDir = await getTemporaryDirectory();
    final target = File(p.join(tempDir.path, _exportFileName()));
    await target.writeAsString(formatAll(), flush: true);
    return target;
  }

  Future<void> clear() async {
    _entries.clear();
    _notify();
    final file = _logFile;
    if (file != null) {
      _writeChain = _writeChain.then((_) async {
        try {
          await file.writeAsString('', flush: true);
        } catch (_) {}
      });
      await _writeChain;
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _entries.clear();
    _notify();
  }

  void _notify() {
    revisionNotifier.value++;
  }
}
