part of 'library_db.dart';

mixin _LibraryDbPlaybackMixin on _LibraryDbCore {
  Future<void> saveResumePosition(
    String trackId,
    Duration position, {
    String serverId = '',
  }) async {
    await _db
        .into(_db.resumePositions)
        .insertOnConflictUpdate(
          ResumePositionsCompanion.insert(
            trackId: trackId,
            serverId: Value(serverId),
            positionMs: position.inMilliseconds,
            updatedAt: _LibraryDbCore._nowMs(),
          ),
        );
  }

  Future<void> saveResumePositionIfNewer(
    String trackId,
    Duration position,
    int updatedAt,
  ) async {
    await _db.transaction(() async {
      final existing = await (_db.select(
        _db.resumePositions,
      )..where((t) => t.trackId.equals(trackId))).getSingleOrNull();
      if (existing != null &&
          (existing.updatedAt > updatedAt ||
              (existing.updatedAt == updatedAt &&
                  (existing.positionMs == 0 || position != Duration.zero)))) {
        return;
      }
      await _db
          .into(_db.resumePositions)
          .insertOnConflictUpdate(
            ResumePositionsCompanion.insert(
              trackId: trackId,
              positionMs: position.inMilliseconds,
              updatedAt: updatedAt,
            ),
          );
    });
  }

  Future<Duration> getResumePosition(String trackId) async =>
      await findResumePosition(trackId) ?? Duration.zero;

  // A synchronized reset (zero) must not fall back to an older snapshot.
  Future<Duration?> findResumePosition(String trackId) async {
    final row =
        await (_db.select(_db.resumePositions)
              ..where((t) => t.trackId.equals(trackId))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    return Duration(milliseconds: row.positionMs);
  }

  Future<Map<String, Duration>> getAllResumePositions() async {
    final rows = await _db.select(_db.resumePositions).get();
    return {
      for (final r in rows) r.trackId: Duration(milliseconds: r.positionMs),
    };
  }

  Stream<Map<String, Duration>> watchAllResumePositions() {
    return _db
        .select(_db.resumePositions)
        .watch()
        .map(
          (rows) => {
            for (final r in rows)
              r.trackId: Duration(milliseconds: r.positionMs),
          },
        );
  }

  Stream<Map<String, ResumePositionRecord>> watchAllResumePositionRecords() {
    return _db
        .select(_db.resumePositions)
        .watch()
        .map(
          (rows) => {
            for (final r in rows)
              r.trackId: ResumePositionRecord(
                position: Duration(milliseconds: r.positionMs),
                updatedAt: r.updatedAt,
              ),
          },
        );
  }

  Future<List<({String trackId, Duration position, int updatedAt})>>
  getResumeHistoryEntries() async {
    final rows = await (_db.select(
      _db.resumePositions,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();
    return rows
        .map(
          (r) => (
            trackId: r.trackId,
            position: Duration(milliseconds: r.positionMs),
            updatedAt: r.updatedAt,
          ),
        )
        .toList();
  }

  Future<void> saveBookmark({
    required String id,
    required String trackId,
    required Duration position,
    required String note,
    String serverId = '',
  }) async {
    await _db
        .into(_db.bookmarks)
        .insertOnConflictUpdate(
          BookmarksCompanion.insert(
            id: id,
            trackId: trackId,
            serverId: Value(serverId),
            positionMs: position.inMilliseconds,
            note: note,
            createdAt: _LibraryDbCore._nowMs(),
          ),
        );
  }

  Future<List<Bookmark>> getAllBookmarks() async {
    return (_db.select(
      _db.bookmarks,
    )..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).get();
  }

  Future<bool> hasWholeItemBookmark(String trackId) async {
    final row =
        await (_db.select(_db.bookmarks)
              ..where(
                (t) =>
                    t.trackId.equals(trackId) &
                    t.positionMs.equals(LibraryDb.wholeItemPositionMs),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  Future<bool> toggleWholeItemBookmark(
    String trackId, {
    String serverId = '',
  }) async {
    final existing =
        await (_db.select(_db.bookmarks)
              ..where(
                (t) =>
                    t.trackId.equals(trackId) &
                    t.positionMs.equals(LibraryDb.wholeItemPositionMs),
              )
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) {
      await (_db.delete(
        _db.bookmarks,
      )..where((t) => t.id.equals(existing.id))).go();
      return false;
    }
    await _db
        .into(_db.bookmarks)
        .insertOnConflictUpdate(
          BookmarksCompanion.insert(
            id: 'whole_$trackId',
            trackId: trackId,
            serverId: Value(serverId),
            positionMs: LibraryDb.wholeItemPositionMs,
            note: '',
            createdAt: _LibraryDbCore._nowMs(),
          ),
        );
    return true;
  }

  Future<List<Map<String, dynamic>>> getBookmarks(String trackId) async {
    final rows =
        await (_db.select(_db.bookmarks)
              ..where((t) => t.trackId.equals(trackId))
              ..orderBy([(t) => OrderingTerm.asc(t.positionMs)]))
            .get();
    return rows
        .map((r) => {'id': r.id, 'positionMs': r.positionMs, 'note': r.note})
        .toList();
  }

  Future<void> updateBookmarkNote(String id, String note) async {
    await (_db.update(_db.bookmarks)..where((t) => t.id.equals(id))).write(
      BookmarksCompanion(note: Value(note)),
    );
  }

  Future<void> deleteBookmark(String id) async {
    await (_db.delete(_db.bookmarks)..where((t) => t.id.equals(id))).go();
  }

  // --- Downloads ---

  Future<List<Download>> getDownloads() async {
    return (_db.select(
      _db.downloads,
    )..orderBy([(t) => OrderingTerm.desc(t.downloadedAt)])).get();
  }

  Future<void> upsertDownload(DownloadsCompanion entry) async {
    await _db.into(_db.downloads).insertOnConflictUpdate(entry);
  }

  Future<void> deleteDownloadRecord(String trackId) async {
    await (_db.delete(
      _db.downloads,
    )..where((t) => t.trackId.equals(trackId))).go();
  }

  Future<void> deleteDownloadRecords(List<String> trackIds) async {
    if (trackIds.isEmpty) return;
    await (_db.delete(
      _db.downloads,
    )..where((t) => t.trackId.isIn(trackIds))).go();
  }

  Future<void> clearDownloadRecords() async {
    await _db.delete(_db.downloads).go();
  }

  // --- Disliked Tracks (Drift v5) ---

  Future<Set<String>> getDislikedTrackIds({bool includeDeleted = false}) async {
    final q = _db.select(_db.dislikedTracks);
    if (!includeDeleted) {
      q.where((t) => t.deleted.equals(false));
    }
    final rows = await q.get();
    return rows.map((r) => r.trackId).toSet();
  }

  Future<void> setTrackDisliked(String trackId, bool disliked) async {
    await _db
        .into(_db.dislikedTracks)
        .insertOnConflictUpdate(
          DislikedTracksCompanion(
            trackId: Value(trackId),
            deleted: Value(!disliked),
            updatedAt: Value(_LibraryDbCore._nowMs()),
          ),
        );
  }

  Future<void> upsertDislikedTrackIds(Iterable<String> ids) async {
    final now = _LibraryDbCore._nowMs();
    await _db.batch((b) {
      for (final id in ids) {
        if (id.isEmpty) continue;
        b.insert(
          _db.dislikedTracks,
          DislikedTracksCompanion(
            trackId: Value(id),
            deleted: const Value(false),
            updatedAt: Value(now),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  // --- Followed Artists (Drift v5) ---

  Future<List<String>> getFollowedArtists({bool includeDeleted = false}) async {
    final q = _db.select(_db.followedArtists)
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    if (!includeDeleted) {
      q.where((t) => t.deleted.equals(false));
    }
    final rows = await q.get();
    return rows.map((r) => r.artistName).toList();
  }

  Future<void> setArtistFollowed(
    String artistName,
    bool followed, {
    String? artistId,
  }) async {
    final trimmed = artistName.trim();
    if (trimmed.isEmpty) return;
    final key = trimmed.toLowerCase();
    await _db
        .into(_db.followedArtists)
        .insertOnConflictUpdate(
          FollowedArtistsCompanion(
            artistKey: Value(key),
            artistName: Value(trimmed),
            artistId: Value(artistId),
            deleted: Value(!followed),
            updatedAt: Value(_LibraryDbCore._nowMs()),
          ),
        );
  }

  Future<void> replaceFollowedArtists(Iterable<String> names) async {
    final now = _LibraryDbCore._nowMs();
    await _db.transaction(() async {
      await _db.delete(_db.followedArtists).go();
      await _db.batch((b) {
        for (final raw in names) {
          final trimmed = raw.trim();
          if (trimmed.isEmpty) continue;
          b.insert(
            _db.followedArtists,
            FollowedArtistsCompanion(
              artistKey: Value(trimmed.toLowerCase()),
              artistName: Value(trimmed),
              deleted: const Value(false),
              updatedAt: Value(now),
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    });
  }

  // --- Pinned Items (Drift v5) ---

  Future<List<PinnedItem>> getPinnedItems() async {
    final rows = await (_db.select(
      _db.pinnedItemsTable,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();
    return rows.map((r) {
      final kind = PinnedItemKind.values.firstWhere(
        (k) => k.name == r.kind,
        orElse: () => PinnedItemKind.song,
      );
      return PinnedItem(
        id: r.itemId,
        kind: kind,
        title: r.title,
        subtitle: r.subtitle,
        artworkUrl: r.artworkUrl,
        artistId: r.artistId,
        albumId: r.albumId,
        feedUrl: r.feedUrl,
      );
    }).toList();
  }

  Future<void> setPinnedItem(PinnedItem item, bool pinned) async {
    final key = '${item.kind.name}:${item.id}';
    if (!pinned) {
      await (_db.delete(
        _db.pinnedItemsTable,
      )..where((t) => t.key.equals(key))).go();
      return;
    }
    await _db
        .into(_db.pinnedItemsTable)
        .insertOnConflictUpdate(
          PinnedItemsTableCompanion(
            key: Value(key),
            itemId: Value(item.id),
            kind: Value(item.kind.name),
            title: Value(item.title),
            subtitle: Value(item.subtitle),
            artworkUrl: Value(item.artworkUrl),
            artistId: Value(item.artistId),
            albumId: Value(item.albumId),
            feedUrl: Value(item.feedUrl),
            updatedAt: Value(_LibraryDbCore._nowMs()),
          ),
        );
  }

  // --- Track favorite local update & offline-first mutations ---

  Future<void> setTrackFavorite(String trackId, bool isFavorite) async {
    await (_db.update(_db.tracks)..where((t) => t.id.equals(trackId))).write(
      TracksCompanion(isFavorite: Value(isFavorite)),
    );
  }

  Future<int> enqueuePendingMutation(
    String type,
    Map<String, dynamic> payload,
  ) async {
    if (type == 'toggle_favorite') {
      final itemId = payload['itemId'] as String?;
      if (itemId != null && itemId.isNotEmpty) {
        final existing = await (_db.select(
          _db.pendingMutations,
        )..where((t) => t.type.equals('toggle_favorite'))).get();
        for (final row in existing) {
          try {
            final decoded = jsonDecode(row.payloadJson);
            if (decoded is Map<dynamic, dynamic> &&
                decoded['itemId'] == itemId) {
              await (_db.delete(
                _db.pendingMutations,
              )..where((t) => t.id.equals(row.id))).go();
            }
          } catch (e) {
            AppLogger.instance.log(
              'enqueuePendingMutation decode failed: $e',
              level: 'D',
            );
          }
        }
      }
    }
    return _db
        .into(_db.pendingMutations)
        .insert(
          PendingMutationsCompanion.insert(
            type: type,
            payloadJson: jsonEncode(payload),
            createdAt: _LibraryDbCore._nowMs(),
          ),
        );
  }

  Future<List<PendingMutation>> getPendingMutations() {
    return (_db.select(
      _db.pendingMutations,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
  }

  Future<void> deletePendingMutation(int id) async {
    await (_db.delete(
      _db.pendingMutations,
    )..where((t) => t.id.equals(id))).go();
  }

  Stream<int> watchPendingMutationCount() {
    final countExp = _db.pendingMutations.id.count();
    final query = _db.selectOnly(_db.pendingMutations)..addColumns([countExp]);
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Future<int> getPendingMutationCount() async {
    final countExp = _db.pendingMutations.id.count();
    final query = _db.selectOnly(_db.pendingMutations)..addColumns([countExp]);
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }
}
