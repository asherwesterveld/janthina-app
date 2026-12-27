import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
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
  static const int _tailReadBytes = 64 * 1024;

  final List<LogEntry> _entries = [];
  final List<String> _pendingLines = [];
  final ValueNotifier<int> revisionNotifier = ValueNotifier<int>(0);

  File? _logFile;
  IOSink? _sink;
  Timer? _flushTimer;
  bool _initialized = false;
  bool _tailLoaded = false;
  DebugPrintCallback? _originalDebugPrint;
  FlutterExceptionHandler? _originalOnError;
  bool Function(Object, StackTrace)? _originalPlatformOnError;

  List<LogEntry> get entries => List.unmodifiable(_entries);

  Future<void> init({bool hookGlobals = true}) async {
    if (_initialized) return;
    _initialized = true;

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
        log('FlutterError: ${details.exceptionAsString()}', level: 'E');
        _originalOnError?.call(details);
      };

      _originalPlatformOnError = PlatformDispatcher.instance.onError;
      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        log('Uncaught error: $error\n$stack', level: 'E');
        return _originalPlatformOnError?.call(error, stack) ?? false;
      };
    }

    try {
      final docs = await getApplicationDocumentsDirectory();
      final logsDir = Directory(p.join(docs.path, 'logs'));
      if (!await logsDir.exists()) {
        await logsDir.create(recursive: true);
      }
      final file = File(p.join(logsDir.path, 'janthina.log'));
      if (await file.exists()) {
        final stat = await file.stat();
        if (stat.size > _maxFileBytes) {
          await file.writeAsString('', flush: true);
        }
      } else {
        await file.create(recursive: true);
      }
      _logFile = file;
      _sink = file.openWrite(mode: FileMode.append);
      if (_pendingLines.isNotEmpty) {
        for (final line in _pendingLines) {
          _sink?.writeln(line);
        }
        _pendingLines.clear();
        _scheduleFlush();
      }
    } on Object catch (e) {
      // Keep running with in-memory ring buffer if filesystem is unavailable.
      debugPrint('AppLogger init file sink failed: $e');
    }
  }

  /// Lazily reads only the last ~64 KB of the persisted log file once,
  /// avoiding a 2 MB main-isolate read during app startup.
  Future<void> ensureDiskTailLoaded() async {
    if (_tailLoaded) return;
    _tailLoaded = true;
    final file = _logFile;
    if (file == null) return;
    try {
      await _sink?.flush();
      if (!await file.exists()) return;
      final len = await file.length();
      if (len <= 0) return;
      final start = len > _tailReadBytes ? len - _tailReadBytes : 0;
      final raf = await file.open();
      final List<int> bytes;
      try {
        await raf.setPosition(start);
        bytes = await raf.read(len - start);
      } finally {
        await raf.close();
      }
      var text = utf8.decode(bytes, allowMalformed: true);
      if (start > 0) {
        final firstNl = text.indexOf('\n');
        if (firstNl >= 0) {
          text = text.substring(firstNl + 1);
        }
      }
      final lines = text
          .split('\n')
          .map((l) => l.trimRight())
          .where((l) => l.isNotEmpty)
          .toList();
      final tail = lines.length > _preloadLines
          ? lines.sublist(lines.length - _preloadLines)
          : lines;
      if (tail.isEmpty) return;
      final now = DateTime.now();
      final historical = [
        for (final line in tail)
          LogEntry(timestamp: now, level: _inferLevel(line), message: line),
      ];
      _entries.insertAll(0, historical);
      if (_entries.length > maxEntries) {
        _entries.removeRange(0, _entries.length - maxEntries);
      }
      _notify();
    } on Object catch (e) {
      debugPrint('AppLogger ensureDiskTailLoaded failed: $e');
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
    out = out.replaceAllMapped(
      RegExp(
        r'([?&](?:sig|signature|token|key|auth|access_token)=)[^&\s]+',
        caseSensitive: false,
      ),
      (m) => '${m[1]}[REDACTED]',
    );
    return out;
  }

  /// Strips scheme userinfo, path segments, and query parameters so private
  /// podcast feed URLs never leak subscriber tokens into support logs.
  static String sanitizeUrlForLog(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.host.isEmpty) return '<invalid-url>';
    return uri.host;
  }

  /// Summarizes an error for support logs without embedding raw request URLs
  /// or query strings.
  static String summarizeErrorForLog(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      return status != null
          ? 'DioException(${error.type.name}, status=$status)'
          : 'DioException(${error.type.name})';
    }
    if (error is FormatException) {
      return 'FormatException';
    }
    return error.runtimeType.toString();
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
    final sink = _sink;
    if (sink == null) {
      if (_logFile == null) {
        _pendingLines.add(line);
        if (_pendingLines.length > maxEntries) {
          _pendingLines.removeAt(0);
        }
      }
      return;
    }
    sink.writeln(line);
    _scheduleFlush();
  }

  void _scheduleFlush() {
    _flushTimer ??= Timer(const Duration(seconds: 1), () {
      _flushTimer = null;
      unawaited(
        _sink?.flush().catchError((Object e) {
              debugPrint('AppLogger sink flush failed: $e');
            }) ??
            Future<void>.value(),
      );
    });
  }

  List<LogEntry> filter({String query = '', String category = 'all'}) {
    final q = query.trim().toLowerCase();
    return _entries.where((e) {
      switch (category) {
        case 'errors':
          if (e.level != 'E' && e.level != 'W') return false;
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
    return filter(
      query: query,
      category: category,
    ).map((e) => e.formatLine()).join('\n');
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
      } on Object catch (e) {
        debugPrint('AppLogger external export failed: $e');
      }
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
    _pendingLines.clear();
    _notify();
    final file = _logFile;
    if (file != null) {
      try {
        _flushTimer?.cancel();
        _flushTimer = null;
        await _sink?.flush();
        await _sink?.close();
        _sink = null;
        await file.writeAsString('', flush: true);
        _sink = file.openWrite(mode: FileMode.append);
      } on Object catch (e) {
        debugPrint('AppLogger clear file sink failed: $e');
      }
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
