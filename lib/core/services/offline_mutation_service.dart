import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../api/jellyfin_client.dart';
import '../logging/app_logger.dart';
import '../storage/library_db.dart';

/// Queues favorite and playlist mutations locally in Drift when offline or
/// when a transient network error occurs, then replays them FIFO on reconnect.
class OfflineMutationService {
  OfflineMutationService({
    required this.jellyfin,
    required this.db,
    required this.isOfflineMode,
  });

  final JellyfinClient jellyfin;
  final LibraryDb db;
  final bool Function() isOfflineMode;

  bool _flushing = false;

  static bool isTransientNetworkError(Object error) {
    if (error is SocketException) return true;
    if (error is DioException) {
      return switch (error.type) {
        DioExceptionType.connectionError ||
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => true,
        DioExceptionType.unknown => error.response == null,
        _ => false,
      };
    }
    return false;
  }

  static bool isPermanentClientError(Object error) {
    if (error is DioException) {
      final code = error.response?.statusCode;
      return code != null && code >= 400 && code < 500;
    }
    return false;
  }

  /// Returns `true` if synced immediately, `false` if queued for later sync.
  Future<bool> toggleFavorite(String itemId, bool makeFavorite) async {
    await db.setTrackFavorite(itemId, makeFavorite);
    if (isOfflineMode() || !jellyfin.isAuthenticated) {
      await db.enqueuePendingMutation('toggle_favorite', {
        'itemId': itemId,
        'makeFavorite': makeFavorite,
      });
      return false;
    }
    try {
      await jellyfin.toggleFavorite(itemId, makeFavorite);
      return true;
    } catch (e) {
      if (isTransientNetworkError(e)) {
        await db.enqueuePendingMutation('toggle_favorite', {
          'itemId': itemId,
          'makeFavorite': makeFavorite,
        });
        return false;
      }
      rethrow;
    }
  }

  /// Returns `true` if synced immediately, `false` if queued for later sync.
  Future<bool> addItemsToPlaylist(
    String playlistId,
    List<String> itemIds,
  ) async {
    if (itemIds.isEmpty) return true;
    if (isOfflineMode() || !jellyfin.isAuthenticated) {
      await db.enqueuePendingMutation('add_to_playlist', {
        'playlistId': playlistId,
        'itemIds': itemIds,
      });
      return false;
    }
    try {
      await jellyfin.addItemsToPlaylist(playlistId, itemIds);
      return true;
    } catch (e) {
      if (isTransientNetworkError(e)) {
        await db.enqueuePendingMutation('add_to_playlist', {
          'playlistId': playlistId,
          'itemIds': itemIds,
        });
        return false;
      }
      rethrow;
    }
  }

  /// Returns `true` if synced immediately, `false` if queued for later sync.
  Future<bool> removeItemsFromPlaylist(
    String playlistId,
    List<String> entryIds,
  ) async {
    if (entryIds.isEmpty) return true;
    if (isOfflineMode() || !jellyfin.isAuthenticated) {
      await db.enqueuePendingMutation('remove_from_playlist', {
        'playlistId': playlistId,
        'entryIds': entryIds,
      });
      return false;
    }
    try {
      await jellyfin.removeItemsFromPlaylist(playlistId, entryIds);
      return true;
    } catch (e) {
      if (isTransientNetworkError(e)) {
        await db.enqueuePendingMutation('remove_from_playlist', {
          'playlistId': playlistId,
          'entryIds': entryIds,
        });
        return false;
      }
      rethrow;
    }
  }

  /// Returns `true` if synced immediately, `false` if queued for later sync.
  Future<bool> createPlaylist({
    required String name,
    required List<String> itemIds,
  }) async {
    if (isOfflineMode() || !jellyfin.isAuthenticated) {
      await db.enqueuePendingMutation('create_playlist', {
        'name': name,
        'itemIds': itemIds,
      });
      return false;
    }
    try {
      await jellyfin.createPlaylist(name: name, itemIds: itemIds);
      return true;
    } catch (e) {
      if (isTransientNetworkError(e)) {
        await db.enqueuePendingMutation('create_playlist', {
          'name': name,
          'itemIds': itemIds,
        });
        return false;
      }
      rethrow;
    }
  }

  /// Replays queued mutations FIFO. Returns the number of mutations cleared.
  Future<int> flushPendingMutations() async {
    if (_flushing || isOfflineMode() || !jellyfin.isAuthenticated) return 0;
    _flushing = true;
    var flushed = 0;
    try {
      final rows = await db.getPendingMutations();
      for (final row in rows) {
        if (isOfflineMode() || !jellyfin.isAuthenticated) break;
        Map<String, dynamic> payload;
        try {
          final decoded = jsonDecode(row.payloadJson);
          if (decoded is! Map<String, dynamic>) {
            await db.deletePendingMutation(row.id);
            continue;
          }
          payload = decoded;
        } catch (e) {
          AppLogger.instance.log(
            '[sync] Dropping malformed pending mutation #${row.id}: $e',
            level: 'W',
          );
          await db.deletePendingMutation(row.id);
          continue;
        }

        try {
          switch (row.type) {
            case 'toggle_favorite':
              final itemId = payload['itemId'] as String?;
              final makeFavorite = payload['makeFavorite'] as bool?;
              if (itemId != null && itemId.isNotEmpty && makeFavorite != null) {
                await jellyfin.toggleFavorite(itemId, makeFavorite);
              }
            case 'add_to_playlist':
              final playlistId = payload['playlistId'] as String?;
              final itemIds =
                  (payload['itemIds'] as List<dynamic>?)
                      ?.whereType<String>()
                      .toList() ??
                  const <String>[];
              if (playlistId != null &&
                  playlistId.isNotEmpty &&
                  itemIds.isNotEmpty) {
                await jellyfin.addItemsToPlaylist(playlistId, itemIds);
              }
            case 'remove_from_playlist':
              final playlistId = payload['playlistId'] as String?;
              final entryIds =
                  (payload['entryIds'] as List<dynamic>?)
                      ?.whereType<String>()
                      .toList() ??
                  const <String>[];
              if (playlistId != null &&
                  playlistId.isNotEmpty &&
                  entryIds.isNotEmpty) {
                await jellyfin.removeItemsFromPlaylist(playlistId, entryIds);
              }
            case 'create_playlist':
              final name = payload['name'] as String?;
              final itemIds =
                  (payload['itemIds'] as List<dynamic>?)
                      ?.whereType<String>()
                      .toList() ??
                  const <String>[];
              if (name != null && name.isNotEmpty) {
                await jellyfin.createPlaylist(name: name, itemIds: itemIds);
              }
            default:
              AppLogger.instance.log(
                '[sync] Dropping unknown pending mutation type: ${row.type}',
                level: 'WARN',
              );
          }
          await db.deletePendingMutation(row.id);
          flushed++;
        } catch (e) {
          if (isPermanentClientError(e)) {
            AppLogger.instance.log(
              '[sync] Dropping permanent offline mutation ${row.type} (#${row.id}): $e',
              level: 'WARN',
            );
            await db.deletePendingMutation(row.id);
            flushed++;
          } else {
            AppLogger.instance.log(
              '[sync] Paused offline mutation flush at #${row.id} (${row.type}): $e',
            );
            break;
          }
        }
      }
      if (flushed > 0) {
        AppLogger.instance.log(
          '[sync] Flushed $flushed pending offline mutation(s)',
        );
      }
      return flushed;
    } finally {
      _flushing = false;
    }
  }
}
