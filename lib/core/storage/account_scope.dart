import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../models/media_models.dart';

/// One namespace per server endpoint (including base path) and immutable user ID.
/// Never use a display name, rotating credential or device ID as the owner.
class AccountScope {
  const AccountScope._(this.id);
  static const device = AccountScope._('device');

  factory AccountScope.of(JellyfinSession? session) {
    if (session == null) return device;
    final uri = Uri.parse(session.serverUrl.trim());
    if (!{'https', 'http'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        session.userId.trim().isEmpty) {
      throw const FormatException('Missing or invalid account identity');
    }
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    final identity = jsonEncode([uri.origin, path, session.userId]);
    return AccountScope._(sha256.convert(utf8.encode(identity)).toString());
  }

  final String id;
  String key(String name) => 'profile.$id.$name';
  String get databaseName => 'janthina_library_$id';
  String get directory => p.join('downloads', id);
  String taskId(String trackId) => '$id:$trackId';
  bool ownsTask(String task) => task.startsWith('$id:');
  bool ownsPath(String path) =>
      p.dirname(path) == directory &&
      p.normalize(path) == path &&
      p.basename(path) != '..';

  // Native task records are shared by every login, even across restarts.
  Map<String, dynamic>? downloadMeta(String task, String raw) {
    if (!ownsTask(task)) return null;
    try {
      final meta = jsonDecode(raw);
      if (meta is! Map<String, dynamic>) return null;
      final track = meta['trackId'];
      final path = meta['relativePath'];
      if (track is String &&
          track.isNotEmpty &&
          taskId(track) == task &&
          path is String &&
          ownsPath(path)) {
        return meta;
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
