part of 'library_db.dart';

List<TranscriptCue> _decodeTranscriptCuesImpl(String cuesJson) {
  try {
    final decoded = jsonDecode(cuesJson);
    if (decoded is! List<dynamic>) return const [];
    final out = <TranscriptCue>[];
    for (final item in decoded) {
      if (item is! Map<dynamic, dynamic>) continue;
      final s = (item['s'] as num?)?.toInt() ?? 0;
      final t = (item['t'] as String?) ?? '';
      if (t.trim().isEmpty) continue;
      final sp = item['sp'] as String?;
      out.add(
        TranscriptCue(
          startTime: Duration(milliseconds: s < 0 ? 0 : s),
          text: t,
          speaker: sp,
        ),
      );
    }
    return out;
  } catch (e) {
    AppLogger.instance.log('decodeTranscriptCues failed: $e', level: 'W');
    return const [];
  }
}

mixin _LibraryDbAdSkipMixin on _LibraryDbCore {
  Future<List<PodcastAdSegment>> getAdSegments(String episodeId) {
    return (_db.select(_db.podcastAdSegments)
          ..where((t) => t.episodeId.equals(episodeId))
          ..orderBy([(t) => OrderingTerm.asc(t.startMs)]))
        .get();
  }

  Stream<List<PodcastAdSegment>> watchAdSegments(String episodeId) {
    return (_db.select(_db.podcastAdSegments)
          ..where((t) => t.episodeId.equals(episodeId))
          ..orderBy([(t) => OrderingTerm.asc(t.startMs)]))
        .watch();
  }

  Future<void> upsertAdSegments(
    List<PodcastAdSegmentsCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(_db.podcastAdSegments, entries);
    });
  }

  Future<void> setAdSegmentStatus(String id, String status) async {
    await (_db.update(_db.podcastAdSegments)..where((t) => t.id.equals(id)))
        .write(PodcastAdSegmentsCompanion(status: Value(status)));
  }

  Future<void> clearAutoAdSegments(String episodeId) async {
    await (_db.delete(_db.podcastAdSegments)..where(
          (t) =>
              t.episodeId.equals(episodeId) &
              t.status.equals('active') &
              t.source.isNotIn(const ['user_mark', 'user_marked']),
        ))
        .go();
  }

  Future<void> addAdExample({
    required String id,
    required String feedUrl,
    required String episodeId,
    required bool isAd,
    required String snippet,
    required int startMs,
    required int endMs,
  }) async {
    await _db
        .into(_db.podcastAdExamples)
        .insertOnConflictUpdate(
          PodcastAdExamplesCompanion.insert(
            id: id,
            feedUrl: feedUrl,
            episodeId: episodeId,
            isAd: isAd,
            snippet: snippet,
            startMs: startMs,
            endMs: endMs,
            createdAt: _LibraryDbCore._nowMs(),
          ),
        );
  }

  Future<
    ({List<PodcastAdExample> confirmed, List<PodcastAdExample> falsePositives})
  >
  getShowAdExamples(
    String feedUrl, {
    int confirmedLimit = 3,
    int falsePositiveLimit = 2,
  }) async {
    final confirmed =
        await (_db.select(_db.podcastAdExamples)
              ..where((t) => t.feedUrl.equals(feedUrl) & t.isAd.equals(true))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
              ..limit(confirmedLimit))
            .get();
    final falsePositives =
        await (_db.select(_db.podcastAdExamples)
              ..where((t) => t.feedUrl.equals(feedUrl) & t.isAd.equals(false))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
              ..limit(falsePositiveLimit))
            .get();
    return (confirmed: confirmed, falsePositives: falsePositives);
  }

  Future<List<PodcastAdFingerprint>> getAllAdFingerprints() {
    return (_db.select(
      _db.podcastAdFingerprints,
    )..orderBy([(t) => OrderingTerm.desc(t.hitCount)])).get();
  }

  Future<void> upsertAdFingerprint({
    required String id,
    required String feedUrl,
    required String episodeId,
    required String label,
    required int durationMs,
    required String signatureJson,
  }) async {
    await _db
        .into(_db.podcastAdFingerprints)
        .insertOnConflictUpdate(
          PodcastAdFingerprintsCompanion.insert(
            id: id,
            feedUrl: feedUrl,
            episodeId: episodeId,
            label: label,
            durationMs: durationMs,
            signatureJson: signatureJson,
            createdAt: _LibraryDbCore._nowMs(),
          ),
        );
  }

  Future<void> deleteAdFingerprint(String id) async {
    await (_db.delete(
      _db.podcastAdFingerprints,
    )..where((t) => t.id.equals(id))).go();
  }

  Future<void> incrementFingerprintHit(String id) async {
    final existing = await (_db.select(
      _db.podcastAdFingerprints,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (existing == null) return;
    await (_db.update(
      _db.podcastAdFingerprints,
    )..where((t) => t.id.equals(id))).write(
      PodcastAdFingerprintsCompanion(hitCount: Value(existing.hitCount + 1)),
    );
  }

  Future<PodcastShowPrior?> getShowPrior(String feedUrl) {
    return (_db.select(
      _db.podcastShowPriors,
    )..where((t) => t.feedUrl.equals(feedUrl))).getSingleOrNull();
  }

  Future<void> upsertShowPrior(PodcastShowPriorsCompanion entry) async {
    await _db.into(_db.podcastShowPriors).insertOnConflictUpdate(entry);
  }

  Future<PodcastLocalTranscript?> getLocalTranscript(String episodeId) {
    return (_db.select(
      _db.podcastLocalTranscripts,
    )..where((t) => t.episodeId.equals(episodeId))).getSingleOrNull();
  }

  Stream<PodcastLocalTranscript?> watchLocalTranscript(String episodeId) {
    return (_db.select(
      _db.podcastLocalTranscripts,
    )..where((t) => t.episodeId.equals(episodeId))).watchSingleOrNull();
  }

  /// Reactive map of analyzed podcast episode IDs to active ad count.
  /// Any episode present in `podcastLocalTranscripts` or `podcastAdSegments`
  /// is included (with count `0` if checked and clean).
  Stream<Map<String, int>> watchAdAnalyzedEpisodeCounts() {
    return _db
        .customSelect(
          '''
      SELECT episode_id, 0 AS ad_count FROM podcast_local_transcripts
      UNION ALL
      SELECT episode_id, SUM(CASE WHEN status = 'active' THEN 1 ELSE 0 END) AS ad_count
      FROM podcast_ad_segments
      GROUP BY episode_id
      ''',
          readsFrom: {_db.podcastLocalTranscripts, _db.podcastAdSegments},
        )
        .watch()
        .map((rows) {
          final out = <String, int>{};
          for (final row in rows) {
            final id = row.read<String>('episode_id');
            final count = row.read<int>('ad_count');
            out[id] = (out[id] ?? 0) + count;
          }
          return out;
        });
  }

  Future<Set<String>> getAdAnalyzedEpisodeIds() async {
    final rows = await _db.customSelect('''
      SELECT episode_id FROM podcast_local_transcripts
      UNION
      SELECT DISTINCT episode_id FROM podcast_ad_segments
      ''').get();
    return rows.map((r) => r.read<String>('episode_id')).toSet();
  }

  Future<void> upsertLocalTranscript({
    required String episodeId,
    required String source,
    required List<TranscriptCue> cues,
    String offsetSummary = '',
  }) async {
    final payload = jsonEncode([
      for (final c in cues)
        {
          's': c.startTime.inMilliseconds,
          't': c.text,
          if (c.speaker != null && c.speaker!.isNotEmpty) 'sp': c.speaker,
        },
    ]);
    await _db
        .into(_db.podcastLocalTranscripts)
        .insertOnConflictUpdate(
          PodcastLocalTranscriptsCompanion.insert(
            episodeId: episodeId,
            source: source,
            cuesJson: payload,
            offsetSummary: Value(offsetSummary),
            updatedAt: _LibraryDbCore._nowMs(),
          ),
        );
  }

  Future<List<PodcastAdSegment>> getAllAdSegments() {
    return (_db.select(_db.podcastAdSegments)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.asc(t.startMs),
          ]))
        .get();
  }

  Future<List<PodcastAdExample>> getAllAdExamples() {
    return (_db.select(_db.podcastAdExamples)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  Future<List<PodcastShowPrior>> getAllShowPriors() {
    return _db.select(_db.podcastShowPriors).get();
  }

  Future<List<PodcastLocalTranscript>> getAllLocalTranscripts() {
    return (_db.select(_db.podcastLocalTranscripts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
  }

  Future<void> deleteLocalTranscript(String episodeId) async {
    await (_db.delete(
      _db.podcastLocalTranscripts,
    )..where((t) => t.episodeId.equals(episodeId))).go();
  }

  Future<void> clearAllAdSkipData() async {
    await _db.transaction(() async {
      await _db.delete(_db.podcastAdSegments).go();
      await _db.delete(_db.podcastAdExamples).go();
      await _db.delete(_db.podcastAdFingerprints).go();
      await _db.delete(_db.podcastShowPriors).go();
      await _db.delete(_db.podcastLocalTranscripts).go();
    });
  }
}
