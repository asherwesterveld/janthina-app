// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $AlbumsTable extends Albums with TableInfo<$AlbumsTable, Album> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlbumsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('jellyfin'),
  );
  static const VerificationMeta _trackCountMeta = const VerificationMeta(
    'trackCount',
  );
  @override
  late final GeneratedColumn<int> trackCount = GeneratedColumn<int>(
    'track_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _resumeMsMeta = const VerificationMeta(
    'resumeMs',
  );
  @override
  late final GeneratedColumn<int> resumeMs = GeneratedColumn<int>(
    'resume_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _syncGenerationMeta = const VerificationMeta(
    'syncGeneration',
  );
  @override
  late final GeneratedColumn<int> syncGeneration = GeneratedColumn<int>(
    'sync_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    title,
    artist,
    artistId,
    artworkUrl,
    year,
    kind,
    source,
    trackCount,
    durationMs,
    resumeMs,
    syncGeneration,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'albums';
  @override
  VerificationContext validateIntegrity(
    Insertable<Album> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    } else if (isInserting) {
      context.missing(_artistMeta);
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('track_count')) {
      context.handle(
        _trackCountMeta,
        trackCount.isAcceptableOrUnknown(data['track_count']!, _trackCountMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('resume_ms')) {
      context.handle(
        _resumeMsMeta,
        resumeMs.isAcceptableOrUnknown(data['resume_ms']!, _resumeMsMeta),
      );
    }
    if (data.containsKey('sync_generation')) {
      context.handle(
        _syncGenerationMeta,
        syncGeneration.isAcceptableOrUnknown(
          data['sync_generation']!,
          _syncGenerationMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Album map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Album(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      )!,
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      trackCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_count'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      resumeMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resume_ms'],
      )!,
      syncGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_generation'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AlbumsTable createAlias(String alias) {
    return $AlbumsTable(attachedDatabase, alias);
  }
}

class Album extends DataClass implements Insertable<Album> {
  final String id;
  final String serverId;
  final String title;
  final String artist;
  final String? artistId;
  final String? artworkUrl;
  final int? year;
  final String kind;
  final String source;
  final int? trackCount;
  final int durationMs;
  final int resumeMs;
  final int syncGeneration;
  final int updatedAt;
  const Album({
    required this.id,
    required this.serverId,
    required this.title,
    required this.artist,
    this.artistId,
    this.artworkUrl,
    this.year,
    required this.kind,
    required this.source,
    this.trackCount,
    required this.durationMs,
    required this.resumeMs,
    required this.syncGeneration,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['title'] = Variable<String>(title);
    map['artist'] = Variable<String>(artist);
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    map['kind'] = Variable<String>(kind);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || trackCount != null) {
      map['track_count'] = Variable<int>(trackCount);
    }
    map['duration_ms'] = Variable<int>(durationMs);
    map['resume_ms'] = Variable<int>(resumeMs);
    map['sync_generation'] = Variable<int>(syncGeneration);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  AlbumsCompanion toCompanion(bool nullToAbsent) {
    return AlbumsCompanion(
      id: Value(id),
      serverId: Value(serverId),
      title: Value(title),
      artist: Value(artist),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      kind: Value(kind),
      source: Value(source),
      trackCount: trackCount == null && nullToAbsent
          ? const Value.absent()
          : Value(trackCount),
      durationMs: Value(durationMs),
      resumeMs: Value(resumeMs),
      syncGeneration: Value(syncGeneration),
      updatedAt: Value(updatedAt),
    );
  }

  factory Album.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Album(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String>(json['artist']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      year: serializer.fromJson<int?>(json['year']),
      kind: serializer.fromJson<String>(json['kind']),
      source: serializer.fromJson<String>(json['source']),
      trackCount: serializer.fromJson<int?>(json['trackCount']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      resumeMs: serializer.fromJson<int>(json['resumeMs']),
      syncGeneration: serializer.fromJson<int>(json['syncGeneration']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String>(artist),
      'artistId': serializer.toJson<String?>(artistId),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'year': serializer.toJson<int?>(year),
      'kind': serializer.toJson<String>(kind),
      'source': serializer.toJson<String>(source),
      'trackCount': serializer.toJson<int?>(trackCount),
      'durationMs': serializer.toJson<int>(durationMs),
      'resumeMs': serializer.toJson<int>(resumeMs),
      'syncGeneration': serializer.toJson<int>(syncGeneration),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Album copyWith({
    String? id,
    String? serverId,
    String? title,
    String? artist,
    Value<String?> artistId = const Value.absent(),
    Value<String?> artworkUrl = const Value.absent(),
    Value<int?> year = const Value.absent(),
    String? kind,
    String? source,
    Value<int?> trackCount = const Value.absent(),
    int? durationMs,
    int? resumeMs,
    int? syncGeneration,
    int? updatedAt,
  }) => Album(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    artistId: artistId.present ? artistId.value : this.artistId,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    year: year.present ? year.value : this.year,
    kind: kind ?? this.kind,
    source: source ?? this.source,
    trackCount: trackCount.present ? trackCount.value : this.trackCount,
    durationMs: durationMs ?? this.durationMs,
    resumeMs: resumeMs ?? this.resumeMs,
    syncGeneration: syncGeneration ?? this.syncGeneration,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Album copyWithCompanion(AlbumsCompanion data) {
    return Album(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      year: data.year.present ? data.year.value : this.year,
      kind: data.kind.present ? data.kind.value : this.kind,
      source: data.source.present ? data.source.value : this.source,
      trackCount: data.trackCount.present
          ? data.trackCount.value
          : this.trackCount,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      resumeMs: data.resumeMs.present ? data.resumeMs.value : this.resumeMs,
      syncGeneration: data.syncGeneration.present
          ? data.syncGeneration.value
          : this.syncGeneration,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Album(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('artistId: $artistId, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('year: $year, ')
          ..write('kind: $kind, ')
          ..write('source: $source, ')
          ..write('trackCount: $trackCount, ')
          ..write('durationMs: $durationMs, ')
          ..write('resumeMs: $resumeMs, ')
          ..write('syncGeneration: $syncGeneration, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    serverId,
    title,
    artist,
    artistId,
    artworkUrl,
    year,
    kind,
    source,
    trackCount,
    durationMs,
    resumeMs,
    syncGeneration,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Album &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.artistId == this.artistId &&
          other.artworkUrl == this.artworkUrl &&
          other.year == this.year &&
          other.kind == this.kind &&
          other.source == this.source &&
          other.trackCount == this.trackCount &&
          other.durationMs == this.durationMs &&
          other.resumeMs == this.resumeMs &&
          other.syncGeneration == this.syncGeneration &&
          other.updatedAt == this.updatedAt);
}

class AlbumsCompanion extends UpdateCompanion<Album> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> title;
  final Value<String> artist;
  final Value<String?> artistId;
  final Value<String?> artworkUrl;
  final Value<int?> year;
  final Value<String> kind;
  final Value<String> source;
  final Value<int?> trackCount;
  final Value<int> durationMs;
  final Value<int> resumeMs;
  final Value<int> syncGeneration;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const AlbumsCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.year = const Value.absent(),
    this.kind = const Value.absent(),
    this.source = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.resumeMs = const Value.absent(),
    this.syncGeneration = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AlbumsCompanion.insert({
    required String id,
    this.serverId = const Value.absent(),
    required String title,
    required String artist,
    this.artistId = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.year = const Value.absent(),
    required String kind,
    this.source = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.resumeMs = const Value.absent(),
    this.syncGeneration = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       artist = Value(artist),
       kind = Value(kind);
  static Insertable<Album> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<String>? artistId,
    Expression<String>? artworkUrl,
    Expression<int>? year,
    Expression<String>? kind,
    Expression<String>? source,
    Expression<int>? trackCount,
    Expression<int>? durationMs,
    Expression<int>? resumeMs,
    Expression<int>? syncGeneration,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (artistId != null) 'artist_id': artistId,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (year != null) 'year': year,
      if (kind != null) 'kind': kind,
      if (source != null) 'source': source,
      if (trackCount != null) 'track_count': trackCount,
      if (durationMs != null) 'duration_ms': durationMs,
      if (resumeMs != null) 'resume_ms': resumeMs,
      if (syncGeneration != null) 'sync_generation': syncGeneration,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AlbumsCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? title,
    Value<String>? artist,
    Value<String?>? artistId,
    Value<String?>? artworkUrl,
    Value<int?>? year,
    Value<String>? kind,
    Value<String>? source,
    Value<int?>? trackCount,
    Value<int>? durationMs,
    Value<int>? resumeMs,
    Value<int>? syncGeneration,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return AlbumsCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      artistId: artistId ?? this.artistId,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      year: year ?? this.year,
      kind: kind ?? this.kind,
      source: source ?? this.source,
      trackCount: trackCount ?? this.trackCount,
      durationMs: durationMs ?? this.durationMs,
      resumeMs: resumeMs ?? this.resumeMs,
      syncGeneration: syncGeneration ?? this.syncGeneration,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (trackCount.present) {
      map['track_count'] = Variable<int>(trackCount.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (resumeMs.present) {
      map['resume_ms'] = Variable<int>(resumeMs.value);
    }
    if (syncGeneration.present) {
      map['sync_generation'] = Variable<int>(syncGeneration.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlbumsCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('artistId: $artistId, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('year: $year, ')
          ..write('kind: $kind, ')
          ..write('source: $source, ')
          ..write('trackCount: $trackCount, ')
          ..write('durationMs: $durationMs, ')
          ..write('resumeMs: $resumeMs, ')
          ..write('syncGeneration: $syncGeneration, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ArtistsTable extends Artists with TableInfo<$ArtistsTable, Artist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ArtistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('jellyfin'),
  );
  static const VerificationMeta _albumCountMeta = const VerificationMeta(
    'albumCount',
  );
  @override
  late final GeneratedColumn<int> albumCount = GeneratedColumn<int>(
    'album_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncGenerationMeta = const VerificationMeta(
    'syncGeneration',
  );
  @override
  late final GeneratedColumn<int> syncGeneration = GeneratedColumn<int>(
    'sync_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    name,
    artworkUrl,
    source,
    albumCount,
    syncGeneration,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'artists';
  @override
  VerificationContext validateIntegrity(
    Insertable<Artist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('album_count')) {
      context.handle(
        _albumCountMeta,
        albumCount.isAcceptableOrUnknown(data['album_count']!, _albumCountMeta),
      );
    }
    if (data.containsKey('sync_generation')) {
      context.handle(
        _syncGenerationMeta,
        syncGeneration.isAcceptableOrUnknown(
          data['sync_generation']!,
          _syncGenerationMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Artist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Artist(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      albumCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}album_count'],
      ),
      syncGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_generation'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ArtistsTable createAlias(String alias) {
    return $ArtistsTable(attachedDatabase, alias);
  }
}

class Artist extends DataClass implements Insertable<Artist> {
  final String id;
  final String serverId;
  final String name;
  final String? artworkUrl;
  final String source;
  final int? albumCount;
  final int syncGeneration;
  final int updatedAt;
  const Artist({
    required this.id,
    required this.serverId,
    required this.name,
    this.artworkUrl,
    required this.source,
    this.albumCount,
    required this.syncGeneration,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || albumCount != null) {
      map['album_count'] = Variable<int>(albumCount);
    }
    map['sync_generation'] = Variable<int>(syncGeneration);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ArtistsCompanion toCompanion(bool nullToAbsent) {
    return ArtistsCompanion(
      id: Value(id),
      serverId: Value(serverId),
      name: Value(name),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      source: Value(source),
      albumCount: albumCount == null && nullToAbsent
          ? const Value.absent()
          : Value(albumCount),
      syncGeneration: Value(syncGeneration),
      updatedAt: Value(updatedAt),
    );
  }

  factory Artist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Artist(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      name: serializer.fromJson<String>(json['name']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      source: serializer.fromJson<String>(json['source']),
      albumCount: serializer.fromJson<int?>(json['albumCount']),
      syncGeneration: serializer.fromJson<int>(json['syncGeneration']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'name': serializer.toJson<String>(name),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'source': serializer.toJson<String>(source),
      'albumCount': serializer.toJson<int?>(albumCount),
      'syncGeneration': serializer.toJson<int>(syncGeneration),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Artist copyWith({
    String? id,
    String? serverId,
    String? name,
    Value<String?> artworkUrl = const Value.absent(),
    String? source,
    Value<int?> albumCount = const Value.absent(),
    int? syncGeneration,
    int? updatedAt,
  }) => Artist(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    name: name ?? this.name,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    source: source ?? this.source,
    albumCount: albumCount.present ? albumCount.value : this.albumCount,
    syncGeneration: syncGeneration ?? this.syncGeneration,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Artist copyWithCompanion(ArtistsCompanion data) {
    return Artist(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      name: data.name.present ? data.name.value : this.name,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      source: data.source.present ? data.source.value : this.source,
      albumCount: data.albumCount.present
          ? data.albumCount.value
          : this.albumCount,
      syncGeneration: data.syncGeneration.present
          ? data.syncGeneration.value
          : this.syncGeneration,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Artist(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('source: $source, ')
          ..write('albumCount: $albumCount, ')
          ..write('syncGeneration: $syncGeneration, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    serverId,
    name,
    artworkUrl,
    source,
    albumCount,
    syncGeneration,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Artist &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.name == this.name &&
          other.artworkUrl == this.artworkUrl &&
          other.source == this.source &&
          other.albumCount == this.albumCount &&
          other.syncGeneration == this.syncGeneration &&
          other.updatedAt == this.updatedAt);
}

class ArtistsCompanion extends UpdateCompanion<Artist> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> name;
  final Value<String?> artworkUrl;
  final Value<String> source;
  final Value<int?> albumCount;
  final Value<int> syncGeneration;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ArtistsCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.name = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.source = const Value.absent(),
    this.albumCount = const Value.absent(),
    this.syncGeneration = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ArtistsCompanion.insert({
    required String id,
    this.serverId = const Value.absent(),
    required String name,
    this.artworkUrl = const Value.absent(),
    this.source = const Value.absent(),
    this.albumCount = const Value.absent(),
    this.syncGeneration = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<Artist> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? name,
    Expression<String>? artworkUrl,
    Expression<String>? source,
    Expression<int>? albumCount,
    Expression<int>? syncGeneration,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (name != null) 'name': name,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (source != null) 'source': source,
      if (albumCount != null) 'album_count': albumCount,
      if (syncGeneration != null) 'sync_generation': syncGeneration,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ArtistsCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? name,
    Value<String?>? artworkUrl,
    Value<String>? source,
    Value<int?>? albumCount,
    Value<int>? syncGeneration,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ArtistsCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      source: source ?? this.source,
      albumCount: albumCount ?? this.albumCount,
      syncGeneration: syncGeneration ?? this.syncGeneration,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (albumCount.present) {
      map['album_count'] = Variable<int>(albumCount.value);
    }
    if (syncGeneration.present) {
      map['sync_generation'] = Variable<int>(syncGeneration.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ArtistsCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('source: $source, ')
          ..write('albumCount: $albumCount, ')
          ..write('syncGeneration: $syncGeneration, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistsTable extends Playlists
    with TableInfo<$PlaylistsTable, Playlist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackCountMeta = const VerificationMeta(
    'trackCount',
  );
  @override
  late final GeneratedColumn<int> trackCount = GeneratedColumn<int>(
    'track_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _syncGenerationMeta = const VerificationMeta(
    'syncGeneration',
  );
  @override
  late final GeneratedColumn<int> syncGeneration = GeneratedColumn<int>(
    'sync_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    name,
    artworkUrl,
    trackCount,
    durationMs,
    syncGeneration,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<Playlist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('track_count')) {
      context.handle(
        _trackCountMeta,
        trackCount.isAcceptableOrUnknown(data['track_count']!, _trackCountMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('sync_generation')) {
      context.handle(
        _syncGenerationMeta,
        syncGeneration.isAcceptableOrUnknown(
          data['sync_generation']!,
          _syncGenerationMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Playlist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Playlist(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      trackCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_count'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      syncGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_generation'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PlaylistsTable createAlias(String alias) {
    return $PlaylistsTable(attachedDatabase, alias);
  }
}

class Playlist extends DataClass implements Insertable<Playlist> {
  final String id;
  final String serverId;
  final String name;
  final String? artworkUrl;
  final int? trackCount;
  final int durationMs;
  final int syncGeneration;
  final int updatedAt;
  const Playlist({
    required this.id,
    required this.serverId,
    required this.name,
    this.artworkUrl,
    this.trackCount,
    required this.durationMs,
    required this.syncGeneration,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    if (!nullToAbsent || trackCount != null) {
      map['track_count'] = Variable<int>(trackCount);
    }
    map['duration_ms'] = Variable<int>(durationMs);
    map['sync_generation'] = Variable<int>(syncGeneration);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PlaylistsCompanion toCompanion(bool nullToAbsent) {
    return PlaylistsCompanion(
      id: Value(id),
      serverId: Value(serverId),
      name: Value(name),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      trackCount: trackCount == null && nullToAbsent
          ? const Value.absent()
          : Value(trackCount),
      durationMs: Value(durationMs),
      syncGeneration: Value(syncGeneration),
      updatedAt: Value(updatedAt),
    );
  }

  factory Playlist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Playlist(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      name: serializer.fromJson<String>(json['name']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      trackCount: serializer.fromJson<int?>(json['trackCount']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      syncGeneration: serializer.fromJson<int>(json['syncGeneration']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'name': serializer.toJson<String>(name),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'trackCount': serializer.toJson<int?>(trackCount),
      'durationMs': serializer.toJson<int>(durationMs),
      'syncGeneration': serializer.toJson<int>(syncGeneration),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Playlist copyWith({
    String? id,
    String? serverId,
    String? name,
    Value<String?> artworkUrl = const Value.absent(),
    Value<int?> trackCount = const Value.absent(),
    int? durationMs,
    int? syncGeneration,
    int? updatedAt,
  }) => Playlist(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    name: name ?? this.name,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    trackCount: trackCount.present ? trackCount.value : this.trackCount,
    durationMs: durationMs ?? this.durationMs,
    syncGeneration: syncGeneration ?? this.syncGeneration,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Playlist copyWithCompanion(PlaylistsCompanion data) {
    return Playlist(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      name: data.name.present ? data.name.value : this.name,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      trackCount: data.trackCount.present
          ? data.trackCount.value
          : this.trackCount,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      syncGeneration: data.syncGeneration.present
          ? data.syncGeneration.value
          : this.syncGeneration,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Playlist(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('trackCount: $trackCount, ')
          ..write('durationMs: $durationMs, ')
          ..write('syncGeneration: $syncGeneration, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    serverId,
    name,
    artworkUrl,
    trackCount,
    durationMs,
    syncGeneration,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Playlist &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.name == this.name &&
          other.artworkUrl == this.artworkUrl &&
          other.trackCount == this.trackCount &&
          other.durationMs == this.durationMs &&
          other.syncGeneration == this.syncGeneration &&
          other.updatedAt == this.updatedAt);
}

class PlaylistsCompanion extends UpdateCompanion<Playlist> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> name;
  final Value<String?> artworkUrl;
  final Value<int?> trackCount;
  final Value<int> durationMs;
  final Value<int> syncGeneration;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const PlaylistsCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.name = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.syncGeneration = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistsCompanion.insert({
    required String id,
    this.serverId = const Value.absent(),
    required String name,
    this.artworkUrl = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.syncGeneration = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<Playlist> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? name,
    Expression<String>? artworkUrl,
    Expression<int>? trackCount,
    Expression<int>? durationMs,
    Expression<int>? syncGeneration,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (name != null) 'name': name,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (trackCount != null) 'track_count': trackCount,
      if (durationMs != null) 'duration_ms': durationMs,
      if (syncGeneration != null) 'sync_generation': syncGeneration,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistsCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? name,
    Value<String?>? artworkUrl,
    Value<int?>? trackCount,
    Value<int>? durationMs,
    Value<int>? syncGeneration,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return PlaylistsCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      trackCount: trackCount ?? this.trackCount,
      durationMs: durationMs ?? this.durationMs,
      syncGeneration: syncGeneration ?? this.syncGeneration,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (trackCount.present) {
      map['track_count'] = Variable<int>(trackCount.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (syncGeneration.present) {
      map['sync_generation'] = Variable<int>(syncGeneration.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistsCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('trackCount: $trackCount, ')
          ..write('durationMs: $durationMs, ')
          ..write('syncGeneration: $syncGeneration, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TracksTable extends Tracks with TableInfo<$TracksTable, Track> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumMeta = const VerificationMeta('album');
  @override
  late final GeneratedColumn<String> album = GeneratedColumn<String>(
    'album',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('jellyfin'),
  );
  static const VerificationMeta _externalUrlMeta = const VerificationMeta(
    'externalUrl',
  );
  @override
  late final GeneratedColumn<String> externalUrl = GeneratedColumn<String>(
    'external_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _resumeMsMeta = const VerificationMeta(
    'resumeMs',
  );
  @override
  late final GeneratedColumn<int> resumeMs = GeneratedColumn<int>(
    'resume_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isFavoriteMeta = const VerificationMeta(
    'isFavorite',
  );
  @override
  late final GeneratedColumn<bool> isFavorite = GeneratedColumn<bool>(
    'is_favorite',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_favorite" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _trackNumberMeta = const VerificationMeta(
    'trackNumber',
  );
  @override
  late final GeneratedColumn<int> trackNumber = GeneratedColumn<int>(
    'track_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _normalizationGainMeta = const VerificationMeta(
    'normalizationGain',
  );
  @override
  late final GeneratedColumn<double> normalizationGain =
      GeneratedColumn<double>(
        'normalization_gain',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _syncGenerationMeta = const VerificationMeta(
    'syncGeneration',
  );
  @override
  late final GeneratedColumn<int> syncGeneration = GeneratedColumn<int>(
    'sync_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    title,
    artist,
    album,
    albumId,
    artistId,
    source,
    externalUrl,
    artworkUrl,
    durationMs,
    resumeMs,
    kind,
    isFavorite,
    trackNumber,
    normalizationGain,
    syncGeneration,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Track> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    } else if (isInserting) {
      context.missing(_artistMeta);
    }
    if (data.containsKey('album')) {
      context.handle(
        _albumMeta,
        album.isAcceptableOrUnknown(data['album']!, _albumMeta),
      );
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('external_url')) {
      context.handle(
        _externalUrlMeta,
        externalUrl.isAcceptableOrUnknown(
          data['external_url']!,
          _externalUrlMeta,
        ),
      );
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('resume_ms')) {
      context.handle(
        _resumeMsMeta,
        resumeMs.isAcceptableOrUnknown(data['resume_ms']!, _resumeMsMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('is_favorite')) {
      context.handle(
        _isFavoriteMeta,
        isFavorite.isAcceptableOrUnknown(data['is_favorite']!, _isFavoriteMeta),
      );
    }
    if (data.containsKey('track_number')) {
      context.handle(
        _trackNumberMeta,
        trackNumber.isAcceptableOrUnknown(
          data['track_number']!,
          _trackNumberMeta,
        ),
      );
    }
    if (data.containsKey('normalization_gain')) {
      context.handle(
        _normalizationGainMeta,
        normalizationGain.isAcceptableOrUnknown(
          data['normalization_gain']!,
          _normalizationGainMeta,
        ),
      );
    }
    if (data.containsKey('sync_generation')) {
      context.handle(
        _syncGenerationMeta,
        syncGeneration.isAcceptableOrUnknown(
          data['sync_generation']!,
          _syncGenerationMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Track map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Track(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      )!,
      album: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album'],
      ),
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      externalUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_url'],
      ),
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      resumeMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resume_ms'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      isFavorite: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_favorite'],
      )!,
      trackNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_number'],
      ),
      normalizationGain: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}normalization_gain'],
      ),
      syncGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_generation'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $TracksTable createAlias(String alias) {
    return $TracksTable(attachedDatabase, alias);
  }
}

class Track extends DataClass implements Insertable<Track> {
  final String id;
  final String serverId;
  final String title;
  final String artist;
  final String? album;
  final String? albumId;
  final String? artistId;
  final String source;
  final String? externalUrl;
  final String? artworkUrl;
  final int durationMs;
  final int resumeMs;
  final String kind;
  final bool isFavorite;
  final int? trackNumber;
  final double? normalizationGain;
  final int syncGeneration;
  final int updatedAt;
  const Track({
    required this.id,
    required this.serverId,
    required this.title,
    required this.artist,
    this.album,
    this.albumId,
    this.artistId,
    required this.source,
    this.externalUrl,
    this.artworkUrl,
    required this.durationMs,
    required this.resumeMs,
    required this.kind,
    required this.isFavorite,
    this.trackNumber,
    this.normalizationGain,
    required this.syncGeneration,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['title'] = Variable<String>(title);
    map['artist'] = Variable<String>(artist);
    if (!nullToAbsent || album != null) {
      map['album'] = Variable<String>(album);
    }
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || externalUrl != null) {
      map['external_url'] = Variable<String>(externalUrl);
    }
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    map['duration_ms'] = Variable<int>(durationMs);
    map['resume_ms'] = Variable<int>(resumeMs);
    map['kind'] = Variable<String>(kind);
    map['is_favorite'] = Variable<bool>(isFavorite);
    if (!nullToAbsent || trackNumber != null) {
      map['track_number'] = Variable<int>(trackNumber);
    }
    if (!nullToAbsent || normalizationGain != null) {
      map['normalization_gain'] = Variable<double>(normalizationGain);
    }
    map['sync_generation'] = Variable<int>(syncGeneration);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  TracksCompanion toCompanion(bool nullToAbsent) {
    return TracksCompanion(
      id: Value(id),
      serverId: Value(serverId),
      title: Value(title),
      artist: Value(artist),
      album: album == null && nullToAbsent
          ? const Value.absent()
          : Value(album),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      source: Value(source),
      externalUrl: externalUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(externalUrl),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      durationMs: Value(durationMs),
      resumeMs: Value(resumeMs),
      kind: Value(kind),
      isFavorite: Value(isFavorite),
      trackNumber: trackNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(trackNumber),
      normalizationGain: normalizationGain == null && nullToAbsent
          ? const Value.absent()
          : Value(normalizationGain),
      syncGeneration: Value(syncGeneration),
      updatedAt: Value(updatedAt),
    );
  }

  factory Track.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Track(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String>(json['artist']),
      album: serializer.fromJson<String?>(json['album']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      source: serializer.fromJson<String>(json['source']),
      externalUrl: serializer.fromJson<String?>(json['externalUrl']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      resumeMs: serializer.fromJson<int>(json['resumeMs']),
      kind: serializer.fromJson<String>(json['kind']),
      isFavorite: serializer.fromJson<bool>(json['isFavorite']),
      trackNumber: serializer.fromJson<int?>(json['trackNumber']),
      normalizationGain: serializer.fromJson<double?>(
        json['normalizationGain'],
      ),
      syncGeneration: serializer.fromJson<int>(json['syncGeneration']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String>(artist),
      'album': serializer.toJson<String?>(album),
      'albumId': serializer.toJson<String?>(albumId),
      'artistId': serializer.toJson<String?>(artistId),
      'source': serializer.toJson<String>(source),
      'externalUrl': serializer.toJson<String?>(externalUrl),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'durationMs': serializer.toJson<int>(durationMs),
      'resumeMs': serializer.toJson<int>(resumeMs),
      'kind': serializer.toJson<String>(kind),
      'isFavorite': serializer.toJson<bool>(isFavorite),
      'trackNumber': serializer.toJson<int?>(trackNumber),
      'normalizationGain': serializer.toJson<double?>(normalizationGain),
      'syncGeneration': serializer.toJson<int>(syncGeneration),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Track copyWith({
    String? id,
    String? serverId,
    String? title,
    String? artist,
    Value<String?> album = const Value.absent(),
    Value<String?> albumId = const Value.absent(),
    Value<String?> artistId = const Value.absent(),
    String? source,
    Value<String?> externalUrl = const Value.absent(),
    Value<String?> artworkUrl = const Value.absent(),
    int? durationMs,
    int? resumeMs,
    String? kind,
    bool? isFavorite,
    Value<int?> trackNumber = const Value.absent(),
    Value<double?> normalizationGain = const Value.absent(),
    int? syncGeneration,
    int? updatedAt,
  }) => Track(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    album: album.present ? album.value : this.album,
    albumId: albumId.present ? albumId.value : this.albumId,
    artistId: artistId.present ? artistId.value : this.artistId,
    source: source ?? this.source,
    externalUrl: externalUrl.present ? externalUrl.value : this.externalUrl,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    durationMs: durationMs ?? this.durationMs,
    resumeMs: resumeMs ?? this.resumeMs,
    kind: kind ?? this.kind,
    isFavorite: isFavorite ?? this.isFavorite,
    trackNumber: trackNumber.present ? trackNumber.value : this.trackNumber,
    normalizationGain: normalizationGain.present
        ? normalizationGain.value
        : this.normalizationGain,
    syncGeneration: syncGeneration ?? this.syncGeneration,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Track copyWithCompanion(TracksCompanion data) {
    return Track(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      album: data.album.present ? data.album.value : this.album,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      source: data.source.present ? data.source.value : this.source,
      externalUrl: data.externalUrl.present
          ? data.externalUrl.value
          : this.externalUrl,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      resumeMs: data.resumeMs.present ? data.resumeMs.value : this.resumeMs,
      kind: data.kind.present ? data.kind.value : this.kind,
      isFavorite: data.isFavorite.present
          ? data.isFavorite.value
          : this.isFavorite,
      trackNumber: data.trackNumber.present
          ? data.trackNumber.value
          : this.trackNumber,
      normalizationGain: data.normalizationGain.present
          ? data.normalizationGain.value
          : this.normalizationGain,
      syncGeneration: data.syncGeneration.present
          ? data.syncGeneration.value
          : this.syncGeneration,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Track(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('albumId: $albumId, ')
          ..write('artistId: $artistId, ')
          ..write('source: $source, ')
          ..write('externalUrl: $externalUrl, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('durationMs: $durationMs, ')
          ..write('resumeMs: $resumeMs, ')
          ..write('kind: $kind, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('normalizationGain: $normalizationGain, ')
          ..write('syncGeneration: $syncGeneration, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    serverId,
    title,
    artist,
    album,
    albumId,
    artistId,
    source,
    externalUrl,
    artworkUrl,
    durationMs,
    resumeMs,
    kind,
    isFavorite,
    trackNumber,
    normalizationGain,
    syncGeneration,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Track &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.album == this.album &&
          other.albumId == this.albumId &&
          other.artistId == this.artistId &&
          other.source == this.source &&
          other.externalUrl == this.externalUrl &&
          other.artworkUrl == this.artworkUrl &&
          other.durationMs == this.durationMs &&
          other.resumeMs == this.resumeMs &&
          other.kind == this.kind &&
          other.isFavorite == this.isFavorite &&
          other.trackNumber == this.trackNumber &&
          other.normalizationGain == this.normalizationGain &&
          other.syncGeneration == this.syncGeneration &&
          other.updatedAt == this.updatedAt);
}

class TracksCompanion extends UpdateCompanion<Track> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> title;
  final Value<String> artist;
  final Value<String?> album;
  final Value<String?> albumId;
  final Value<String?> artistId;
  final Value<String> source;
  final Value<String?> externalUrl;
  final Value<String?> artworkUrl;
  final Value<int> durationMs;
  final Value<int> resumeMs;
  final Value<String> kind;
  final Value<bool> isFavorite;
  final Value<int?> trackNumber;
  final Value<double?> normalizationGain;
  final Value<int> syncGeneration;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const TracksCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.album = const Value.absent(),
    this.albumId = const Value.absent(),
    this.artistId = const Value.absent(),
    this.source = const Value.absent(),
    this.externalUrl = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.resumeMs = const Value.absent(),
    this.kind = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.normalizationGain = const Value.absent(),
    this.syncGeneration = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TracksCompanion.insert({
    required String id,
    this.serverId = const Value.absent(),
    required String title,
    required String artist,
    this.album = const Value.absent(),
    this.albumId = const Value.absent(),
    this.artistId = const Value.absent(),
    this.source = const Value.absent(),
    this.externalUrl = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.resumeMs = const Value.absent(),
    required String kind,
    this.isFavorite = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.normalizationGain = const Value.absent(),
    this.syncGeneration = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       artist = Value(artist),
       kind = Value(kind);
  static Insertable<Track> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<String>? album,
    Expression<String>? albumId,
    Expression<String>? artistId,
    Expression<String>? source,
    Expression<String>? externalUrl,
    Expression<String>? artworkUrl,
    Expression<int>? durationMs,
    Expression<int>? resumeMs,
    Expression<String>? kind,
    Expression<bool>? isFavorite,
    Expression<int>? trackNumber,
    Expression<double>? normalizationGain,
    Expression<int>? syncGeneration,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (album != null) 'album': album,
      if (albumId != null) 'album_id': albumId,
      if (artistId != null) 'artist_id': artistId,
      if (source != null) 'source': source,
      if (externalUrl != null) 'external_url': externalUrl,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (durationMs != null) 'duration_ms': durationMs,
      if (resumeMs != null) 'resume_ms': resumeMs,
      if (kind != null) 'kind': kind,
      if (isFavorite != null) 'is_favorite': isFavorite,
      if (trackNumber != null) 'track_number': trackNumber,
      if (normalizationGain != null) 'normalization_gain': normalizationGain,
      if (syncGeneration != null) 'sync_generation': syncGeneration,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TracksCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? title,
    Value<String>? artist,
    Value<String?>? album,
    Value<String?>? albumId,
    Value<String?>? artistId,
    Value<String>? source,
    Value<String?>? externalUrl,
    Value<String?>? artworkUrl,
    Value<int>? durationMs,
    Value<int>? resumeMs,
    Value<String>? kind,
    Value<bool>? isFavorite,
    Value<int?>? trackNumber,
    Value<double?>? normalizationGain,
    Value<int>? syncGeneration,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return TracksCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      albumId: albumId ?? this.albumId,
      artistId: artistId ?? this.artistId,
      source: source ?? this.source,
      externalUrl: externalUrl ?? this.externalUrl,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      durationMs: durationMs ?? this.durationMs,
      resumeMs: resumeMs ?? this.resumeMs,
      kind: kind ?? this.kind,
      isFavorite: isFavorite ?? this.isFavorite,
      trackNumber: trackNumber ?? this.trackNumber,
      normalizationGain: normalizationGain ?? this.normalizationGain,
      syncGeneration: syncGeneration ?? this.syncGeneration,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (album.present) {
      map['album'] = Variable<String>(album.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (externalUrl.present) {
      map['external_url'] = Variable<String>(externalUrl.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (resumeMs.present) {
      map['resume_ms'] = Variable<int>(resumeMs.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (isFavorite.present) {
      map['is_favorite'] = Variable<bool>(isFavorite.value);
    }
    if (trackNumber.present) {
      map['track_number'] = Variable<int>(trackNumber.value);
    }
    if (normalizationGain.present) {
      map['normalization_gain'] = Variable<double>(normalizationGain.value);
    }
    if (syncGeneration.present) {
      map['sync_generation'] = Variable<int>(syncGeneration.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TracksCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('albumId: $albumId, ')
          ..write('artistId: $artistId, ')
          ..write('source: $source, ')
          ..write('externalUrl: $externalUrl, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('durationMs: $durationMs, ')
          ..write('resumeMs: $resumeMs, ')
          ..write('kind: $kind, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('normalizationGain: $normalizationGain, ')
          ..write('syncGeneration: $syncGeneration, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PodcastsTable extends Podcasts with TableInfo<$PodcastsTable, Podcast> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PodcastsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _feedUrlMeta = const VerificationMeta(
    'feedUrl',
  );
  @override
  late final GeneratedColumn<String> feedUrl = GeneratedColumn<String>(
    'feed_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _autoDownloadMeta = const VerificationMeta(
    'autoDownload',
  );
  @override
  late final GeneratedColumn<bool> autoDownload = GeneratedColumn<bool>(
    'auto_download',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_download" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _autoAddToInboxMeta = const VerificationMeta(
    'autoAddToInbox',
  );
  @override
  late final GeneratedColumn<bool> autoAddToInbox = GeneratedColumn<bool>(
    'auto_add_to_inbox',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_add_to_inbox" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _defaultSpeedMeta = const VerificationMeta(
    'defaultSpeed',
  );
  @override
  late final GeneratedColumn<double> defaultSpeed = GeneratedColumn<double>(
    'default_speed',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _etagMeta = const VerificationMeta('etag');
  @override
  late final GeneratedColumn<String> etag = GeneratedColumn<String>(
    'etag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastModifiedMeta = const VerificationMeta(
    'lastModified',
  );
  @override
  late final GeneratedColumn<String> lastModified = GeneratedColumn<String>(
    'last_modified',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastRefreshedAtMeta = const VerificationMeta(
    'lastRefreshedAt',
  );
  @override
  late final GeneratedColumn<int> lastRefreshedAt = GeneratedColumn<int>(
    'last_refreshed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    feedUrl,
    title,
    author,
    artworkUrl,
    description,
    autoDownload,
    autoAddToInbox,
    defaultSpeed,
    etag,
    lastModified,
    lastRefreshedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'podcasts';
  @override
  VerificationContext validateIntegrity(
    Insertable<Podcast> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('feed_url')) {
      context.handle(
        _feedUrlMeta,
        feedUrl.isAcceptableOrUnknown(data['feed_url']!, _feedUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_feedUrlMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    } else if (isInserting) {
      context.missing(_authorMeta);
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('auto_download')) {
      context.handle(
        _autoDownloadMeta,
        autoDownload.isAcceptableOrUnknown(
          data['auto_download']!,
          _autoDownloadMeta,
        ),
      );
    }
    if (data.containsKey('auto_add_to_inbox')) {
      context.handle(
        _autoAddToInboxMeta,
        autoAddToInbox.isAcceptableOrUnknown(
          data['auto_add_to_inbox']!,
          _autoAddToInboxMeta,
        ),
      );
    }
    if (data.containsKey('default_speed')) {
      context.handle(
        _defaultSpeedMeta,
        defaultSpeed.isAcceptableOrUnknown(
          data['default_speed']!,
          _defaultSpeedMeta,
        ),
      );
    }
    if (data.containsKey('etag')) {
      context.handle(
        _etagMeta,
        etag.isAcceptableOrUnknown(data['etag']!, _etagMeta),
      );
    }
    if (data.containsKey('last_modified')) {
      context.handle(
        _lastModifiedMeta,
        lastModified.isAcceptableOrUnknown(
          data['last_modified']!,
          _lastModifiedMeta,
        ),
      );
    }
    if (data.containsKey('last_refreshed_at')) {
      context.handle(
        _lastRefreshedAtMeta,
        lastRefreshedAt.isAcceptableOrUnknown(
          data['last_refreshed_at']!,
          _lastRefreshedAtMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {feedUrl};
  @override
  Podcast map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Podcast(
      feedUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feed_url'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      autoDownload: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_download'],
      )!,
      autoAddToInbox: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_add_to_inbox'],
      )!,
      defaultSpeed: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}default_speed'],
      )!,
      etag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}etag'],
      ),
      lastModified: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_modified'],
      ),
      lastRefreshedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_refreshed_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PodcastsTable createAlias(String alias) {
    return $PodcastsTable(attachedDatabase, alias);
  }
}

class Podcast extends DataClass implements Insertable<Podcast> {
  final String feedUrl;
  final String title;
  final String author;
  final String? artworkUrl;
  final String? description;
  final bool autoDownload;
  final bool autoAddToInbox;
  final double defaultSpeed;
  final String? etag;
  final String? lastModified;
  final int lastRefreshedAt;
  final int updatedAt;
  const Podcast({
    required this.feedUrl,
    required this.title,
    required this.author,
    this.artworkUrl,
    this.description,
    required this.autoDownload,
    required this.autoAddToInbox,
    required this.defaultSpeed,
    this.etag,
    this.lastModified,
    required this.lastRefreshedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['feed_url'] = Variable<String>(feedUrl);
    map['title'] = Variable<String>(title);
    map['author'] = Variable<String>(author);
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['auto_download'] = Variable<bool>(autoDownload);
    map['auto_add_to_inbox'] = Variable<bool>(autoAddToInbox);
    map['default_speed'] = Variable<double>(defaultSpeed);
    if (!nullToAbsent || etag != null) {
      map['etag'] = Variable<String>(etag);
    }
    if (!nullToAbsent || lastModified != null) {
      map['last_modified'] = Variable<String>(lastModified);
    }
    map['last_refreshed_at'] = Variable<int>(lastRefreshedAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PodcastsCompanion toCompanion(bool nullToAbsent) {
    return PodcastsCompanion(
      feedUrl: Value(feedUrl),
      title: Value(title),
      author: Value(author),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      autoDownload: Value(autoDownload),
      autoAddToInbox: Value(autoAddToInbox),
      defaultSpeed: Value(defaultSpeed),
      etag: etag == null && nullToAbsent ? const Value.absent() : Value(etag),
      lastModified: lastModified == null && nullToAbsent
          ? const Value.absent()
          : Value(lastModified),
      lastRefreshedAt: Value(lastRefreshedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Podcast.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Podcast(
      feedUrl: serializer.fromJson<String>(json['feedUrl']),
      title: serializer.fromJson<String>(json['title']),
      author: serializer.fromJson<String>(json['author']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      description: serializer.fromJson<String?>(json['description']),
      autoDownload: serializer.fromJson<bool>(json['autoDownload']),
      autoAddToInbox: serializer.fromJson<bool>(json['autoAddToInbox']),
      defaultSpeed: serializer.fromJson<double>(json['defaultSpeed']),
      etag: serializer.fromJson<String?>(json['etag']),
      lastModified: serializer.fromJson<String?>(json['lastModified']),
      lastRefreshedAt: serializer.fromJson<int>(json['lastRefreshedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'feedUrl': serializer.toJson<String>(feedUrl),
      'title': serializer.toJson<String>(title),
      'author': serializer.toJson<String>(author),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'description': serializer.toJson<String?>(description),
      'autoDownload': serializer.toJson<bool>(autoDownload),
      'autoAddToInbox': serializer.toJson<bool>(autoAddToInbox),
      'defaultSpeed': serializer.toJson<double>(defaultSpeed),
      'etag': serializer.toJson<String?>(etag),
      'lastModified': serializer.toJson<String?>(lastModified),
      'lastRefreshedAt': serializer.toJson<int>(lastRefreshedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Podcast copyWith({
    String? feedUrl,
    String? title,
    String? author,
    Value<String?> artworkUrl = const Value.absent(),
    Value<String?> description = const Value.absent(),
    bool? autoDownload,
    bool? autoAddToInbox,
    double? defaultSpeed,
    Value<String?> etag = const Value.absent(),
    Value<String?> lastModified = const Value.absent(),
    int? lastRefreshedAt,
    int? updatedAt,
  }) => Podcast(
    feedUrl: feedUrl ?? this.feedUrl,
    title: title ?? this.title,
    author: author ?? this.author,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    description: description.present ? description.value : this.description,
    autoDownload: autoDownload ?? this.autoDownload,
    autoAddToInbox: autoAddToInbox ?? this.autoAddToInbox,
    defaultSpeed: defaultSpeed ?? this.defaultSpeed,
    etag: etag.present ? etag.value : this.etag,
    lastModified: lastModified.present ? lastModified.value : this.lastModified,
    lastRefreshedAt: lastRefreshedAt ?? this.lastRefreshedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Podcast copyWithCompanion(PodcastsCompanion data) {
    return Podcast(
      feedUrl: data.feedUrl.present ? data.feedUrl.value : this.feedUrl,
      title: data.title.present ? data.title.value : this.title,
      author: data.author.present ? data.author.value : this.author,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      description: data.description.present
          ? data.description.value
          : this.description,
      autoDownload: data.autoDownload.present
          ? data.autoDownload.value
          : this.autoDownload,
      autoAddToInbox: data.autoAddToInbox.present
          ? data.autoAddToInbox.value
          : this.autoAddToInbox,
      defaultSpeed: data.defaultSpeed.present
          ? data.defaultSpeed.value
          : this.defaultSpeed,
      etag: data.etag.present ? data.etag.value : this.etag,
      lastModified: data.lastModified.present
          ? data.lastModified.value
          : this.lastModified,
      lastRefreshedAt: data.lastRefreshedAt.present
          ? data.lastRefreshedAt.value
          : this.lastRefreshedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Podcast(')
          ..write('feedUrl: $feedUrl, ')
          ..write('title: $title, ')
          ..write('author: $author, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('description: $description, ')
          ..write('autoDownload: $autoDownload, ')
          ..write('autoAddToInbox: $autoAddToInbox, ')
          ..write('defaultSpeed: $defaultSpeed, ')
          ..write('etag: $etag, ')
          ..write('lastModified: $lastModified, ')
          ..write('lastRefreshedAt: $lastRefreshedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    feedUrl,
    title,
    author,
    artworkUrl,
    description,
    autoDownload,
    autoAddToInbox,
    defaultSpeed,
    etag,
    lastModified,
    lastRefreshedAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Podcast &&
          other.feedUrl == this.feedUrl &&
          other.title == this.title &&
          other.author == this.author &&
          other.artworkUrl == this.artworkUrl &&
          other.description == this.description &&
          other.autoDownload == this.autoDownload &&
          other.autoAddToInbox == this.autoAddToInbox &&
          other.defaultSpeed == this.defaultSpeed &&
          other.etag == this.etag &&
          other.lastModified == this.lastModified &&
          other.lastRefreshedAt == this.lastRefreshedAt &&
          other.updatedAt == this.updatedAt);
}

class PodcastsCompanion extends UpdateCompanion<Podcast> {
  final Value<String> feedUrl;
  final Value<String> title;
  final Value<String> author;
  final Value<String?> artworkUrl;
  final Value<String?> description;
  final Value<bool> autoDownload;
  final Value<bool> autoAddToInbox;
  final Value<double> defaultSpeed;
  final Value<String?> etag;
  final Value<String?> lastModified;
  final Value<int> lastRefreshedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const PodcastsCompanion({
    this.feedUrl = const Value.absent(),
    this.title = const Value.absent(),
    this.author = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.description = const Value.absent(),
    this.autoDownload = const Value.absent(),
    this.autoAddToInbox = const Value.absent(),
    this.defaultSpeed = const Value.absent(),
    this.etag = const Value.absent(),
    this.lastModified = const Value.absent(),
    this.lastRefreshedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PodcastsCompanion.insert({
    required String feedUrl,
    required String title,
    required String author,
    this.artworkUrl = const Value.absent(),
    this.description = const Value.absent(),
    this.autoDownload = const Value.absent(),
    this.autoAddToInbox = const Value.absent(),
    this.defaultSpeed = const Value.absent(),
    this.etag = const Value.absent(),
    this.lastModified = const Value.absent(),
    this.lastRefreshedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : feedUrl = Value(feedUrl),
       title = Value(title),
       author = Value(author);
  static Insertable<Podcast> custom({
    Expression<String>? feedUrl,
    Expression<String>? title,
    Expression<String>? author,
    Expression<String>? artworkUrl,
    Expression<String>? description,
    Expression<bool>? autoDownload,
    Expression<bool>? autoAddToInbox,
    Expression<double>? defaultSpeed,
    Expression<String>? etag,
    Expression<String>? lastModified,
    Expression<int>? lastRefreshedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (feedUrl != null) 'feed_url': feedUrl,
      if (title != null) 'title': title,
      if (author != null) 'author': author,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (description != null) 'description': description,
      if (autoDownload != null) 'auto_download': autoDownload,
      if (autoAddToInbox != null) 'auto_add_to_inbox': autoAddToInbox,
      if (defaultSpeed != null) 'default_speed': defaultSpeed,
      if (etag != null) 'etag': etag,
      if (lastModified != null) 'last_modified': lastModified,
      if (lastRefreshedAt != null) 'last_refreshed_at': lastRefreshedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PodcastsCompanion copyWith({
    Value<String>? feedUrl,
    Value<String>? title,
    Value<String>? author,
    Value<String?>? artworkUrl,
    Value<String?>? description,
    Value<bool>? autoDownload,
    Value<bool>? autoAddToInbox,
    Value<double>? defaultSpeed,
    Value<String?>? etag,
    Value<String?>? lastModified,
    Value<int>? lastRefreshedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return PodcastsCompanion(
      feedUrl: feedUrl ?? this.feedUrl,
      title: title ?? this.title,
      author: author ?? this.author,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      description: description ?? this.description,
      autoDownload: autoDownload ?? this.autoDownload,
      autoAddToInbox: autoAddToInbox ?? this.autoAddToInbox,
      defaultSpeed: defaultSpeed ?? this.defaultSpeed,
      etag: etag ?? this.etag,
      lastModified: lastModified ?? this.lastModified,
      lastRefreshedAt: lastRefreshedAt ?? this.lastRefreshedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (feedUrl.present) {
      map['feed_url'] = Variable<String>(feedUrl.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (autoDownload.present) {
      map['auto_download'] = Variable<bool>(autoDownload.value);
    }
    if (autoAddToInbox.present) {
      map['auto_add_to_inbox'] = Variable<bool>(autoAddToInbox.value);
    }
    if (defaultSpeed.present) {
      map['default_speed'] = Variable<double>(defaultSpeed.value);
    }
    if (etag.present) {
      map['etag'] = Variable<String>(etag.value);
    }
    if (lastModified.present) {
      map['last_modified'] = Variable<String>(lastModified.value);
    }
    if (lastRefreshedAt.present) {
      map['last_refreshed_at'] = Variable<int>(lastRefreshedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PodcastsCompanion(')
          ..write('feedUrl: $feedUrl, ')
          ..write('title: $title, ')
          ..write('author: $author, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('description: $description, ')
          ..write('autoDownload: $autoDownload, ')
          ..write('autoAddToInbox: $autoAddToInbox, ')
          ..write('defaultSpeed: $defaultSpeed, ')
          ..write('etag: $etag, ')
          ..write('lastModified: $lastModified, ')
          ..write('lastRefreshedAt: $lastRefreshedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PodcastEpisodesTable extends PodcastEpisodes
    with TableInfo<$PodcastEpisodesTable, PodcastEpisode> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PodcastEpisodesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _feedUrlMeta = const VerificationMeta(
    'feedUrl',
  );
  @override
  late final GeneratedColumn<String> feedUrl = GeneratedColumn<String>(
    'feed_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumMeta = const VerificationMeta('album');
  @override
  late final GeneratedColumn<String> album = GeneratedColumn<String>(
    'album',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _externalUrlMeta = const VerificationMeta(
    'externalUrl',
  );
  @override
  late final GeneratedColumn<String> externalUrl = GeneratedColumn<String>(
    'external_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publishedAtMsMeta = const VerificationMeta(
    'publishedAtMs',
  );
  @override
  late final GeneratedColumn<int> publishedAtMs = GeneratedColumn<int>(
    'published_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    feedUrl,
    title,
    artist,
    album,
    artworkUrl,
    externalUrl,
    durationMs,
    description,
    publishedAtMs,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'podcast_episodes';
  @override
  VerificationContext validateIntegrity(
    Insertable<PodcastEpisode> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('feed_url')) {
      context.handle(
        _feedUrlMeta,
        feedUrl.isAcceptableOrUnknown(data['feed_url']!, _feedUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_feedUrlMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    } else if (isInserting) {
      context.missing(_artistMeta);
    }
    if (data.containsKey('album')) {
      context.handle(
        _albumMeta,
        album.isAcceptableOrUnknown(data['album']!, _albumMeta),
      );
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('external_url')) {
      context.handle(
        _externalUrlMeta,
        externalUrl.isAcceptableOrUnknown(
          data['external_url']!,
          _externalUrlMeta,
        ),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('published_at_ms')) {
      context.handle(
        _publishedAtMsMeta,
        publishedAtMs.isAcceptableOrUnknown(
          data['published_at_ms']!,
          _publishedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PodcastEpisode map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PodcastEpisode(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      feedUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feed_url'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      )!,
      album: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album'],
      ),
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      externalUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_url'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      publishedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}published_at_ms'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PodcastEpisodesTable createAlias(String alias) {
    return $PodcastEpisodesTable(attachedDatabase, alias);
  }
}

class PodcastEpisode extends DataClass implements Insertable<PodcastEpisode> {
  final String id;
  final String feedUrl;
  final String title;
  final String artist;
  final String? album;
  final String? artworkUrl;
  final String? externalUrl;
  final int durationMs;
  final String? description;
  final int? publishedAtMs;
  final int updatedAt;
  const PodcastEpisode({
    required this.id,
    required this.feedUrl,
    required this.title,
    required this.artist,
    this.album,
    this.artworkUrl,
    this.externalUrl,
    required this.durationMs,
    this.description,
    this.publishedAtMs,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['feed_url'] = Variable<String>(feedUrl);
    map['title'] = Variable<String>(title);
    map['artist'] = Variable<String>(artist);
    if (!nullToAbsent || album != null) {
      map['album'] = Variable<String>(album);
    }
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    if (!nullToAbsent || externalUrl != null) {
      map['external_url'] = Variable<String>(externalUrl);
    }
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || publishedAtMs != null) {
      map['published_at_ms'] = Variable<int>(publishedAtMs);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PodcastEpisodesCompanion toCompanion(bool nullToAbsent) {
    return PodcastEpisodesCompanion(
      id: Value(id),
      feedUrl: Value(feedUrl),
      title: Value(title),
      artist: Value(artist),
      album: album == null && nullToAbsent
          ? const Value.absent()
          : Value(album),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      externalUrl: externalUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(externalUrl),
      durationMs: Value(durationMs),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      publishedAtMs: publishedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(publishedAtMs),
      updatedAt: Value(updatedAt),
    );
  }

  factory PodcastEpisode.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PodcastEpisode(
      id: serializer.fromJson<String>(json['id']),
      feedUrl: serializer.fromJson<String>(json['feedUrl']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String>(json['artist']),
      album: serializer.fromJson<String?>(json['album']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      externalUrl: serializer.fromJson<String?>(json['externalUrl']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      description: serializer.fromJson<String?>(json['description']),
      publishedAtMs: serializer.fromJson<int?>(json['publishedAtMs']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'feedUrl': serializer.toJson<String>(feedUrl),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String>(artist),
      'album': serializer.toJson<String?>(album),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'externalUrl': serializer.toJson<String?>(externalUrl),
      'durationMs': serializer.toJson<int>(durationMs),
      'description': serializer.toJson<String?>(description),
      'publishedAtMs': serializer.toJson<int?>(publishedAtMs),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  PodcastEpisode copyWith({
    String? id,
    String? feedUrl,
    String? title,
    String? artist,
    Value<String?> album = const Value.absent(),
    Value<String?> artworkUrl = const Value.absent(),
    Value<String?> externalUrl = const Value.absent(),
    int? durationMs,
    Value<String?> description = const Value.absent(),
    Value<int?> publishedAtMs = const Value.absent(),
    int? updatedAt,
  }) => PodcastEpisode(
    id: id ?? this.id,
    feedUrl: feedUrl ?? this.feedUrl,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    album: album.present ? album.value : this.album,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    externalUrl: externalUrl.present ? externalUrl.value : this.externalUrl,
    durationMs: durationMs ?? this.durationMs,
    description: description.present ? description.value : this.description,
    publishedAtMs: publishedAtMs.present
        ? publishedAtMs.value
        : this.publishedAtMs,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PodcastEpisode copyWithCompanion(PodcastEpisodesCompanion data) {
    return PodcastEpisode(
      id: data.id.present ? data.id.value : this.id,
      feedUrl: data.feedUrl.present ? data.feedUrl.value : this.feedUrl,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      album: data.album.present ? data.album.value : this.album,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      externalUrl: data.externalUrl.present
          ? data.externalUrl.value
          : this.externalUrl,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      description: data.description.present
          ? data.description.value
          : this.description,
      publishedAtMs: data.publishedAtMs.present
          ? data.publishedAtMs.value
          : this.publishedAtMs,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PodcastEpisode(')
          ..write('id: $id, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('externalUrl: $externalUrl, ')
          ..write('durationMs: $durationMs, ')
          ..write('description: $description, ')
          ..write('publishedAtMs: $publishedAtMs, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    feedUrl,
    title,
    artist,
    album,
    artworkUrl,
    externalUrl,
    durationMs,
    description,
    publishedAtMs,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PodcastEpisode &&
          other.id == this.id &&
          other.feedUrl == this.feedUrl &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.album == this.album &&
          other.artworkUrl == this.artworkUrl &&
          other.externalUrl == this.externalUrl &&
          other.durationMs == this.durationMs &&
          other.description == this.description &&
          other.publishedAtMs == this.publishedAtMs &&
          other.updatedAt == this.updatedAt);
}

class PodcastEpisodesCompanion extends UpdateCompanion<PodcastEpisode> {
  final Value<String> id;
  final Value<String> feedUrl;
  final Value<String> title;
  final Value<String> artist;
  final Value<String?> album;
  final Value<String?> artworkUrl;
  final Value<String?> externalUrl;
  final Value<int> durationMs;
  final Value<String?> description;
  final Value<int?> publishedAtMs;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const PodcastEpisodesCompanion({
    this.id = const Value.absent(),
    this.feedUrl = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.album = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.externalUrl = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.description = const Value.absent(),
    this.publishedAtMs = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PodcastEpisodesCompanion.insert({
    required String id,
    required String feedUrl,
    required String title,
    required String artist,
    this.album = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.externalUrl = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.description = const Value.absent(),
    this.publishedAtMs = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       feedUrl = Value(feedUrl),
       title = Value(title),
       artist = Value(artist);
  static Insertable<PodcastEpisode> custom({
    Expression<String>? id,
    Expression<String>? feedUrl,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<String>? album,
    Expression<String>? artworkUrl,
    Expression<String>? externalUrl,
    Expression<int>? durationMs,
    Expression<String>? description,
    Expression<int>? publishedAtMs,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (feedUrl != null) 'feed_url': feedUrl,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (album != null) 'album': album,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (externalUrl != null) 'external_url': externalUrl,
      if (durationMs != null) 'duration_ms': durationMs,
      if (description != null) 'description': description,
      if (publishedAtMs != null) 'published_at_ms': publishedAtMs,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PodcastEpisodesCompanion copyWith({
    Value<String>? id,
    Value<String>? feedUrl,
    Value<String>? title,
    Value<String>? artist,
    Value<String?>? album,
    Value<String?>? artworkUrl,
    Value<String?>? externalUrl,
    Value<int>? durationMs,
    Value<String?>? description,
    Value<int?>? publishedAtMs,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return PodcastEpisodesCompanion(
      id: id ?? this.id,
      feedUrl: feedUrl ?? this.feedUrl,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      externalUrl: externalUrl ?? this.externalUrl,
      durationMs: durationMs ?? this.durationMs,
      description: description ?? this.description,
      publishedAtMs: publishedAtMs ?? this.publishedAtMs,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (feedUrl.present) {
      map['feed_url'] = Variable<String>(feedUrl.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (album.present) {
      map['album'] = Variable<String>(album.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (externalUrl.present) {
      map['external_url'] = Variable<String>(externalUrl.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (publishedAtMs.present) {
      map['published_at_ms'] = Variable<int>(publishedAtMs.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PodcastEpisodesCompanion(')
          ..write('id: $id, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('externalUrl: $externalUrl, ')
          ..write('durationMs: $durationMs, ')
          ..write('description: $description, ')
          ..write('publishedAtMs: $publishedAtMs, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ResumePositionsTable extends ResumePositions
    with TableInfo<$ResumePositionsTable, ResumePosition> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ResumePositionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    serverId,
    positionMs,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'resume_positions';
  @override
  VerificationContext validateIntegrity(
    Insertable<ResumePosition> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMsMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId};
  @override
  ResumePosition map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ResumePosition(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ResumePositionsTable createAlias(String alias) {
    return $ResumePositionsTable(attachedDatabase, alias);
  }
}

class ResumePosition extends DataClass implements Insertable<ResumePosition> {
  final String trackId;
  final String serverId;
  final int positionMs;
  final int updatedAt;
  const ResumePosition({
    required this.trackId,
    required this.serverId,
    required this.positionMs,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['server_id'] = Variable<String>(serverId);
    map['position_ms'] = Variable<int>(positionMs);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ResumePositionsCompanion toCompanion(bool nullToAbsent) {
    return ResumePositionsCompanion(
      trackId: Value(trackId),
      serverId: Value(serverId),
      positionMs: Value(positionMs),
      updatedAt: Value(updatedAt),
    );
  }

  factory ResumePosition.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ResumePosition(
      trackId: serializer.fromJson<String>(json['trackId']),
      serverId: serializer.fromJson<String>(json['serverId']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'serverId': serializer.toJson<String>(serverId),
      'positionMs': serializer.toJson<int>(positionMs),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ResumePosition copyWith({
    String? trackId,
    String? serverId,
    int? positionMs,
    int? updatedAt,
  }) => ResumePosition(
    trackId: trackId ?? this.trackId,
    serverId: serverId ?? this.serverId,
    positionMs: positionMs ?? this.positionMs,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ResumePosition copyWithCompanion(ResumePositionsCompanion data) {
    return ResumePosition(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ResumePosition(')
          ..write('trackId: $trackId, ')
          ..write('serverId: $serverId, ')
          ..write('positionMs: $positionMs, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(trackId, serverId, positionMs, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ResumePosition &&
          other.trackId == this.trackId &&
          other.serverId == this.serverId &&
          other.positionMs == this.positionMs &&
          other.updatedAt == this.updatedAt);
}

class ResumePositionsCompanion extends UpdateCompanion<ResumePosition> {
  final Value<String> trackId;
  final Value<String> serverId;
  final Value<int> positionMs;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ResumePositionsCompanion({
    this.trackId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ResumePositionsCompanion.insert({
    required String trackId,
    this.serverId = const Value.absent(),
    required int positionMs,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       positionMs = Value(positionMs),
       updatedAt = Value(updatedAt);
  static Insertable<ResumePosition> custom({
    Expression<String>? trackId,
    Expression<String>? serverId,
    Expression<int>? positionMs,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (serverId != null) 'server_id': serverId,
      if (positionMs != null) 'position_ms': positionMs,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ResumePositionsCompanion copyWith({
    Value<String>? trackId,
    Value<String>? serverId,
    Value<int>? positionMs,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ResumePositionsCompanion(
      trackId: trackId ?? this.trackId,
      serverId: serverId ?? this.serverId,
      positionMs: positionMs ?? this.positionMs,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ResumePositionsCompanion(')
          ..write('trackId: $trackId, ')
          ..write('serverId: $serverId, ')
          ..write('positionMs: $positionMs, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookmarksTable extends Bookmarks
    with TableInfo<$BookmarksTable, Bookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    serverId,
    positionMs,
    note,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Bookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMsMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Bookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Bookmark(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $BookmarksTable createAlias(String alias) {
    return $BookmarksTable(attachedDatabase, alias);
  }
}

class Bookmark extends DataClass implements Insertable<Bookmark> {
  final String id;
  final String trackId;
  final String serverId;
  final int positionMs;
  final String note;
  final int createdAt;
  const Bookmark({
    required this.id,
    required this.trackId,
    required this.serverId,
    required this.positionMs,
    required this.note,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['track_id'] = Variable<String>(trackId);
    map['server_id'] = Variable<String>(serverId);
    map['position_ms'] = Variable<int>(positionMs);
    map['note'] = Variable<String>(note);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  BookmarksCompanion toCompanion(bool nullToAbsent) {
    return BookmarksCompanion(
      id: Value(id),
      trackId: Value(trackId),
      serverId: Value(serverId),
      positionMs: Value(positionMs),
      note: Value(note),
      createdAt: Value(createdAt),
    );
  }

  factory Bookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Bookmark(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      serverId: serializer.fromJson<String>(json['serverId']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      note: serializer.fromJson<String>(json['note']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String>(trackId),
      'serverId': serializer.toJson<String>(serverId),
      'positionMs': serializer.toJson<int>(positionMs),
      'note': serializer.toJson<String>(note),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  Bookmark copyWith({
    String? id,
    String? trackId,
    String? serverId,
    int? positionMs,
    String? note,
    int? createdAt,
  }) => Bookmark(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    serverId: serverId ?? this.serverId,
    positionMs: positionMs ?? this.positionMs,
    note: note ?? this.note,
    createdAt: createdAt ?? this.createdAt,
  );
  Bookmark copyWithCompanion(BookmarksCompanion data) {
    return Bookmark(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Bookmark(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('serverId: $serverId, ')
          ..write('positionMs: $positionMs, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, trackId, serverId, positionMs, note, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Bookmark &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.serverId == this.serverId &&
          other.positionMs == this.positionMs &&
          other.note == this.note &&
          other.createdAt == this.createdAt);
}

class BookmarksCompanion extends UpdateCompanion<Bookmark> {
  final Value<String> id;
  final Value<String> trackId;
  final Value<String> serverId;
  final Value<int> positionMs;
  final Value<String> note;
  final Value<int> createdAt;
  final Value<int> rowid;
  const BookmarksCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookmarksCompanion.insert({
    required String id,
    required String trackId,
    this.serverId = const Value.absent(),
    required int positionMs,
    required String note,
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackId = Value(trackId),
       positionMs = Value(positionMs),
       note = Value(note),
       createdAt = Value(createdAt);
  static Insertable<Bookmark> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<String>? serverId,
    Expression<int>? positionMs,
    Expression<String>? note,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (serverId != null) 'server_id': serverId,
      if (positionMs != null) 'position_ms': positionMs,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookmarksCompanion copyWith({
    Value<String>? id,
    Value<String>? trackId,
    Value<String>? serverId,
    Value<int>? positionMs,
    Value<String>? note,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return BookmarksCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      serverId: serverId ?? this.serverId,
      positionMs: positionMs ?? this.positionMs,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookmarksCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('serverId: $serverId, ')
          ..write('positionMs: $positionMs, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DownloadsTable extends Downloads
    with TableInfo<$DownloadsTable, Download> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumMeta = const VerificationMeta('album');
  @override
  late final GeneratedColumn<String> album = GeneratedColumn<String>(
    'album',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _relativePathMeta = const VerificationMeta(
    'relativePath',
  );
  @override
  late final GeneratedColumn<String> relativePath = GeneratedColumn<String>(
    'relative_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isSmartMeta = const VerificationMeta(
    'isSmart',
  );
  @override
  late final GeneratedColumn<bool> isSmart = GeneratedColumn<bool>(
    'is_smart',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_smart" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _downloadedAtMeta = const VerificationMeta(
    'downloadedAt',
  );
  @override
  late final GeneratedColumn<int> downloadedAt = GeneratedColumn<int>(
    'downloaded_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    serverId,
    title,
    artist,
    album,
    albumId,
    artistId,
    artworkUrl,
    relativePath,
    sizeBytes,
    kind,
    durationMs,
    isSmart,
    downloadedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloads';
  @override
  VerificationContext validateIntegrity(
    Insertable<Download> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    } else if (isInserting) {
      context.missing(_artistMeta);
    }
    if (data.containsKey('album')) {
      context.handle(
        _albumMeta,
        album.isAcceptableOrUnknown(data['album']!, _albumMeta),
      );
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('relative_path')) {
      context.handle(
        _relativePathMeta,
        relativePath.isAcceptableOrUnknown(
          data['relative_path']!,
          _relativePathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_relativePathMeta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeBytesMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('is_smart')) {
      context.handle(
        _isSmartMeta,
        isSmart.isAcceptableOrUnknown(data['is_smart']!, _isSmartMeta),
      );
    }
    if (data.containsKey('downloaded_at')) {
      context.handle(
        _downloadedAtMeta,
        downloadedAt.isAcceptableOrUnknown(
          data['downloaded_at']!,
          _downloadedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_downloadedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId};
  @override
  Download map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Download(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      )!,
      album: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album'],
      ),
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      relativePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}relative_path'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      isSmart: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_smart'],
      )!,
      downloadedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}downloaded_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DownloadsTable createAlias(String alias) {
    return $DownloadsTable(attachedDatabase, alias);
  }
}

class Download extends DataClass implements Insertable<Download> {
  final String trackId;
  final String serverId;
  final String title;
  final String artist;
  final String? album;
  final String? albumId;
  final String? artistId;
  final String? artworkUrl;
  final String relativePath;
  final int sizeBytes;
  final String kind;
  final int durationMs;
  final bool isSmart;
  final int downloadedAt;
  final int updatedAt;
  const Download({
    required this.trackId,
    required this.serverId,
    required this.title,
    required this.artist,
    this.album,
    this.albumId,
    this.artistId,
    this.artworkUrl,
    required this.relativePath,
    required this.sizeBytes,
    required this.kind,
    required this.durationMs,
    required this.isSmart,
    required this.downloadedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['server_id'] = Variable<String>(serverId);
    map['title'] = Variable<String>(title);
    map['artist'] = Variable<String>(artist);
    if (!nullToAbsent || album != null) {
      map['album'] = Variable<String>(album);
    }
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    map['relative_path'] = Variable<String>(relativePath);
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['kind'] = Variable<String>(kind);
    map['duration_ms'] = Variable<int>(durationMs);
    map['is_smart'] = Variable<bool>(isSmart);
    map['downloaded_at'] = Variable<int>(downloadedAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  DownloadsCompanion toCompanion(bool nullToAbsent) {
    return DownloadsCompanion(
      trackId: Value(trackId),
      serverId: Value(serverId),
      title: Value(title),
      artist: Value(artist),
      album: album == null && nullToAbsent
          ? const Value.absent()
          : Value(album),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      relativePath: Value(relativePath),
      sizeBytes: Value(sizeBytes),
      kind: Value(kind),
      durationMs: Value(durationMs),
      isSmart: Value(isSmart),
      downloadedAt: Value(downloadedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Download.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Download(
      trackId: serializer.fromJson<String>(json['trackId']),
      serverId: serializer.fromJson<String>(json['serverId']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String>(json['artist']),
      album: serializer.fromJson<String?>(json['album']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      relativePath: serializer.fromJson<String>(json['relativePath']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      kind: serializer.fromJson<String>(json['kind']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      isSmart: serializer.fromJson<bool>(json['isSmart']),
      downloadedAt: serializer.fromJson<int>(json['downloadedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'serverId': serializer.toJson<String>(serverId),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String>(artist),
      'album': serializer.toJson<String?>(album),
      'albumId': serializer.toJson<String?>(albumId),
      'artistId': serializer.toJson<String?>(artistId),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'relativePath': serializer.toJson<String>(relativePath),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'kind': serializer.toJson<String>(kind),
      'durationMs': serializer.toJson<int>(durationMs),
      'isSmart': serializer.toJson<bool>(isSmart),
      'downloadedAt': serializer.toJson<int>(downloadedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Download copyWith({
    String? trackId,
    String? serverId,
    String? title,
    String? artist,
    Value<String?> album = const Value.absent(),
    Value<String?> albumId = const Value.absent(),
    Value<String?> artistId = const Value.absent(),
    Value<String?> artworkUrl = const Value.absent(),
    String? relativePath,
    int? sizeBytes,
    String? kind,
    int? durationMs,
    bool? isSmart,
    int? downloadedAt,
    int? updatedAt,
  }) => Download(
    trackId: trackId ?? this.trackId,
    serverId: serverId ?? this.serverId,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    album: album.present ? album.value : this.album,
    albumId: albumId.present ? albumId.value : this.albumId,
    artistId: artistId.present ? artistId.value : this.artistId,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    relativePath: relativePath ?? this.relativePath,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    kind: kind ?? this.kind,
    durationMs: durationMs ?? this.durationMs,
    isSmart: isSmart ?? this.isSmart,
    downloadedAt: downloadedAt ?? this.downloadedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Download copyWithCompanion(DownloadsCompanion data) {
    return Download(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      album: data.album.present ? data.album.value : this.album,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      relativePath: data.relativePath.present
          ? data.relativePath.value
          : this.relativePath,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      kind: data.kind.present ? data.kind.value : this.kind,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      isSmart: data.isSmart.present ? data.isSmart.value : this.isSmart,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Download(')
          ..write('trackId: $trackId, ')
          ..write('serverId: $serverId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('albumId: $albumId, ')
          ..write('artistId: $artistId, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('relativePath: $relativePath, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('kind: $kind, ')
          ..write('durationMs: $durationMs, ')
          ..write('isSmart: $isSmart, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    trackId,
    serverId,
    title,
    artist,
    album,
    albumId,
    artistId,
    artworkUrl,
    relativePath,
    sizeBytes,
    kind,
    durationMs,
    isSmart,
    downloadedAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Download &&
          other.trackId == this.trackId &&
          other.serverId == this.serverId &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.album == this.album &&
          other.albumId == this.albumId &&
          other.artistId == this.artistId &&
          other.artworkUrl == this.artworkUrl &&
          other.relativePath == this.relativePath &&
          other.sizeBytes == this.sizeBytes &&
          other.kind == this.kind &&
          other.durationMs == this.durationMs &&
          other.isSmart == this.isSmart &&
          other.downloadedAt == this.downloadedAt &&
          other.updatedAt == this.updatedAt);
}

class DownloadsCompanion extends UpdateCompanion<Download> {
  final Value<String> trackId;
  final Value<String> serverId;
  final Value<String> title;
  final Value<String> artist;
  final Value<String?> album;
  final Value<String?> albumId;
  final Value<String?> artistId;
  final Value<String?> artworkUrl;
  final Value<String> relativePath;
  final Value<int> sizeBytes;
  final Value<String> kind;
  final Value<int> durationMs;
  final Value<bool> isSmart;
  final Value<int> downloadedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const DownloadsCompanion({
    this.trackId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.album = const Value.absent(),
    this.albumId = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.relativePath = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.kind = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.isSmart = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadsCompanion.insert({
    required String trackId,
    this.serverId = const Value.absent(),
    required String title,
    required String artist,
    this.album = const Value.absent(),
    this.albumId = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    required String relativePath,
    required int sizeBytes,
    required String kind,
    this.durationMs = const Value.absent(),
    this.isSmart = const Value.absent(),
    required int downloadedAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       title = Value(title),
       artist = Value(artist),
       relativePath = Value(relativePath),
       sizeBytes = Value(sizeBytes),
       kind = Value(kind),
       downloadedAt = Value(downloadedAt),
       updatedAt = Value(updatedAt);
  static Insertable<Download> custom({
    Expression<String>? trackId,
    Expression<String>? serverId,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<String>? album,
    Expression<String>? albumId,
    Expression<String>? artistId,
    Expression<String>? artworkUrl,
    Expression<String>? relativePath,
    Expression<int>? sizeBytes,
    Expression<String>? kind,
    Expression<int>? durationMs,
    Expression<bool>? isSmart,
    Expression<int>? downloadedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (serverId != null) 'server_id': serverId,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (album != null) 'album': album,
      if (albumId != null) 'album_id': albumId,
      if (artistId != null) 'artist_id': artistId,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (relativePath != null) 'relative_path': relativePath,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (kind != null) 'kind': kind,
      if (durationMs != null) 'duration_ms': durationMs,
      if (isSmart != null) 'is_smart': isSmart,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadsCompanion copyWith({
    Value<String>? trackId,
    Value<String>? serverId,
    Value<String>? title,
    Value<String>? artist,
    Value<String?>? album,
    Value<String?>? albumId,
    Value<String?>? artistId,
    Value<String?>? artworkUrl,
    Value<String>? relativePath,
    Value<int>? sizeBytes,
    Value<String>? kind,
    Value<int>? durationMs,
    Value<bool>? isSmart,
    Value<int>? downloadedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return DownloadsCompanion(
      trackId: trackId ?? this.trackId,
      serverId: serverId ?? this.serverId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      albumId: albumId ?? this.albumId,
      artistId: artistId ?? this.artistId,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      relativePath: relativePath ?? this.relativePath,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      kind: kind ?? this.kind,
      durationMs: durationMs ?? this.durationMs,
      isSmart: isSmart ?? this.isSmart,
      downloadedAt: downloadedAt ?? this.downloadedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (album.present) {
      map['album'] = Variable<String>(album.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (relativePath.present) {
      map['relative_path'] = Variable<String>(relativePath.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (isSmart.present) {
      map['is_smart'] = Variable<bool>(isSmart.value);
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<int>(downloadedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadsCompanion(')
          ..write('trackId: $trackId, ')
          ..write('serverId: $serverId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('albumId: $albumId, ')
          ..write('artistId: $artistId, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('relativePath: $relativePath, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('kind: $kind, ')
          ..write('durationMs: $durationMs, ')
          ..write('isSmart: $isSmart, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EpisodeStatesTable extends EpisodeStates
    with TableInfo<$EpisodeStatesTable, EpisodeState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EpisodeStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _episodeIdMeta = const VerificationMeta(
    'episodeId',
  );
  @override
  late final GeneratedColumn<String> episodeId = GeneratedColumn<String>(
    'episode_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playedMeta = const VerificationMeta('played');
  @override
  late final GeneratedColumn<bool> played = GeneratedColumn<bool>(
    'played',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("played" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _inboxStateMeta = const VerificationMeta(
    'inboxState',
  );
  @override
  late final GeneratedColumn<int> inboxState = GeneratedColumn<int>(
    'inbox_state',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    episodeId,
    played,
    inboxState,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'episode_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<EpisodeState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('episode_id')) {
      context.handle(
        _episodeIdMeta,
        episodeId.isAcceptableOrUnknown(data['episode_id']!, _episodeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_episodeIdMeta);
    }
    if (data.containsKey('played')) {
      context.handle(
        _playedMeta,
        played.isAcceptableOrUnknown(data['played']!, _playedMeta),
      );
    }
    if (data.containsKey('inbox_state')) {
      context.handle(
        _inboxStateMeta,
        inboxState.isAcceptableOrUnknown(data['inbox_state']!, _inboxStateMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {episodeId};
  @override
  EpisodeState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EpisodeState(
      episodeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_id'],
      )!,
      played: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}played'],
      )!,
      inboxState: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}inbox_state'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $EpisodeStatesTable createAlias(String alias) {
    return $EpisodeStatesTable(attachedDatabase, alias);
  }
}

class EpisodeState extends DataClass implements Insertable<EpisodeState> {
  final String episodeId;
  final bool played;
  final int inboxState;
  final int updatedAt;
  const EpisodeState({
    required this.episodeId,
    required this.played,
    required this.inboxState,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['episode_id'] = Variable<String>(episodeId);
    map['played'] = Variable<bool>(played);
    map['inbox_state'] = Variable<int>(inboxState);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  EpisodeStatesCompanion toCompanion(bool nullToAbsent) {
    return EpisodeStatesCompanion(
      episodeId: Value(episodeId),
      played: Value(played),
      inboxState: Value(inboxState),
      updatedAt: Value(updatedAt),
    );
  }

  factory EpisodeState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EpisodeState(
      episodeId: serializer.fromJson<String>(json['episodeId']),
      played: serializer.fromJson<bool>(json['played']),
      inboxState: serializer.fromJson<int>(json['inboxState']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'episodeId': serializer.toJson<String>(episodeId),
      'played': serializer.toJson<bool>(played),
      'inboxState': serializer.toJson<int>(inboxState),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  EpisodeState copyWith({
    String? episodeId,
    bool? played,
    int? inboxState,
    int? updatedAt,
  }) => EpisodeState(
    episodeId: episodeId ?? this.episodeId,
    played: played ?? this.played,
    inboxState: inboxState ?? this.inboxState,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  EpisodeState copyWithCompanion(EpisodeStatesCompanion data) {
    return EpisodeState(
      episodeId: data.episodeId.present ? data.episodeId.value : this.episodeId,
      played: data.played.present ? data.played.value : this.played,
      inboxState: data.inboxState.present
          ? data.inboxState.value
          : this.inboxState,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EpisodeState(')
          ..write('episodeId: $episodeId, ')
          ..write('played: $played, ')
          ..write('inboxState: $inboxState, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(episodeId, played, inboxState, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EpisodeState &&
          other.episodeId == this.episodeId &&
          other.played == this.played &&
          other.inboxState == this.inboxState &&
          other.updatedAt == this.updatedAt);
}

class EpisodeStatesCompanion extends UpdateCompanion<EpisodeState> {
  final Value<String> episodeId;
  final Value<bool> played;
  final Value<int> inboxState;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const EpisodeStatesCompanion({
    this.episodeId = const Value.absent(),
    this.played = const Value.absent(),
    this.inboxState = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EpisodeStatesCompanion.insert({
    required String episodeId,
    this.played = const Value.absent(),
    this.inboxState = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : episodeId = Value(episodeId),
       updatedAt = Value(updatedAt);
  static Insertable<EpisodeState> custom({
    Expression<String>? episodeId,
    Expression<bool>? played,
    Expression<int>? inboxState,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (episodeId != null) 'episode_id': episodeId,
      if (played != null) 'played': played,
      if (inboxState != null) 'inbox_state': inboxState,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EpisodeStatesCompanion copyWith({
    Value<String>? episodeId,
    Value<bool>? played,
    Value<int>? inboxState,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return EpisodeStatesCompanion(
      episodeId: episodeId ?? this.episodeId,
      played: played ?? this.played,
      inboxState: inboxState ?? this.inboxState,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (episodeId.present) {
      map['episode_id'] = Variable<String>(episodeId.value);
    }
    if (played.present) {
      map['played'] = Variable<bool>(played.value);
    }
    if (inboxState.present) {
      map['inbox_state'] = Variable<int>(inboxState.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EpisodeStatesCompanion(')
          ..write('episodeId: $episodeId, ')
          ..write('played: $played, ')
          ..write('inboxState: $inboxState, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DislikedTracksTable extends DislikedTracks
    with TableInfo<$DislikedTracksTable, DislikedTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DislikedTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [trackId, deleted, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'disliked_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<DislikedTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId};
  @override
  DislikedTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DislikedTrack(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DislikedTracksTable createAlias(String alias) {
    return $DislikedTracksTable(attachedDatabase, alias);
  }
}

class DislikedTrack extends DataClass implements Insertable<DislikedTrack> {
  final String trackId;
  final bool deleted;
  final int updatedAt;
  const DislikedTrack({
    required this.trackId,
    required this.deleted,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['deleted'] = Variable<bool>(deleted);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  DislikedTracksCompanion toCompanion(bool nullToAbsent) {
    return DislikedTracksCompanion(
      trackId: Value(trackId),
      deleted: Value(deleted),
      updatedAt: Value(updatedAt),
    );
  }

  factory DislikedTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DislikedTrack(
      trackId: serializer.fromJson<String>(json['trackId']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'deleted': serializer.toJson<bool>(deleted),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  DislikedTrack copyWith({String? trackId, bool? deleted, int? updatedAt}) =>
      DislikedTrack(
        trackId: trackId ?? this.trackId,
        deleted: deleted ?? this.deleted,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  DislikedTrack copyWithCompanion(DislikedTracksCompanion data) {
    return DislikedTrack(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DislikedTrack(')
          ..write('trackId: $trackId, ')
          ..write('deleted: $deleted, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(trackId, deleted, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DislikedTrack &&
          other.trackId == this.trackId &&
          other.deleted == this.deleted &&
          other.updatedAt == this.updatedAt);
}

class DislikedTracksCompanion extends UpdateCompanion<DislikedTrack> {
  final Value<String> trackId;
  final Value<bool> deleted;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const DislikedTracksCompanion({
    this.trackId = const Value.absent(),
    this.deleted = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DislikedTracksCompanion.insert({
    required String trackId,
    this.deleted = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       updatedAt = Value(updatedAt);
  static Insertable<DislikedTrack> custom({
    Expression<String>? trackId,
    Expression<bool>? deleted,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (deleted != null) 'deleted': deleted,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DislikedTracksCompanion copyWith({
    Value<String>? trackId,
    Value<bool>? deleted,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return DislikedTracksCompanion(
      trackId: trackId ?? this.trackId,
      deleted: deleted ?? this.deleted,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DislikedTracksCompanion(')
          ..write('trackId: $trackId, ')
          ..write('deleted: $deleted, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FollowedArtistsTable extends FollowedArtists
    with TableInfo<$FollowedArtistsTable, FollowedArtist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FollowedArtistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _artistKeyMeta = const VerificationMeta(
    'artistKey',
  );
  @override
  late final GeneratedColumn<String> artistKey = GeneratedColumn<String>(
    'artist_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    artistKey,
    artistName,
    artistId,
    deleted,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'followed_artists';
  @override
  VerificationContext validateIntegrity(
    Insertable<FollowedArtist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('artist_key')) {
      context.handle(
        _artistKeyMeta,
        artistKey.isAcceptableOrUnknown(data['artist_key']!, _artistKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_artistKeyMeta);
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    } else if (isInserting) {
      context.missing(_artistNameMeta);
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {artistKey};
  @override
  FollowedArtist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FollowedArtist(
      artistKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_key'],
      )!,
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      )!,
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $FollowedArtistsTable createAlias(String alias) {
    return $FollowedArtistsTable(attachedDatabase, alias);
  }
}

class FollowedArtist extends DataClass implements Insertable<FollowedArtist> {
  final String artistKey;
  final String artistName;
  final String? artistId;
  final bool deleted;
  final int updatedAt;
  const FollowedArtist({
    required this.artistKey,
    required this.artistName,
    this.artistId,
    required this.deleted,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['artist_key'] = Variable<String>(artistKey);
    map['artist_name'] = Variable<String>(artistName);
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    map['deleted'] = Variable<bool>(deleted);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  FollowedArtistsCompanion toCompanion(bool nullToAbsent) {
    return FollowedArtistsCompanion(
      artistKey: Value(artistKey),
      artistName: Value(artistName),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      deleted: Value(deleted),
      updatedAt: Value(updatedAt),
    );
  }

  factory FollowedArtist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FollowedArtist(
      artistKey: serializer.fromJson<String>(json['artistKey']),
      artistName: serializer.fromJson<String>(json['artistName']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'artistKey': serializer.toJson<String>(artistKey),
      'artistName': serializer.toJson<String>(artistName),
      'artistId': serializer.toJson<String?>(artistId),
      'deleted': serializer.toJson<bool>(deleted),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  FollowedArtist copyWith({
    String? artistKey,
    String? artistName,
    Value<String?> artistId = const Value.absent(),
    bool? deleted,
    int? updatedAt,
  }) => FollowedArtist(
    artistKey: artistKey ?? this.artistKey,
    artistName: artistName ?? this.artistName,
    artistId: artistId.present ? artistId.value : this.artistId,
    deleted: deleted ?? this.deleted,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  FollowedArtist copyWithCompanion(FollowedArtistsCompanion data) {
    return FollowedArtist(
      artistKey: data.artistKey.present ? data.artistKey.value : this.artistKey,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FollowedArtist(')
          ..write('artistKey: $artistKey, ')
          ..write('artistName: $artistName, ')
          ..write('artistId: $artistId, ')
          ..write('deleted: $deleted, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(artistKey, artistName, artistId, deleted, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FollowedArtist &&
          other.artistKey == this.artistKey &&
          other.artistName == this.artistName &&
          other.artistId == this.artistId &&
          other.deleted == this.deleted &&
          other.updatedAt == this.updatedAt);
}

class FollowedArtistsCompanion extends UpdateCompanion<FollowedArtist> {
  final Value<String> artistKey;
  final Value<String> artistName;
  final Value<String?> artistId;
  final Value<bool> deleted;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const FollowedArtistsCompanion({
    this.artistKey = const Value.absent(),
    this.artistName = const Value.absent(),
    this.artistId = const Value.absent(),
    this.deleted = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FollowedArtistsCompanion.insert({
    required String artistKey,
    required String artistName,
    this.artistId = const Value.absent(),
    this.deleted = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : artistKey = Value(artistKey),
       artistName = Value(artistName),
       updatedAt = Value(updatedAt);
  static Insertable<FollowedArtist> custom({
    Expression<String>? artistKey,
    Expression<String>? artistName,
    Expression<String>? artistId,
    Expression<bool>? deleted,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (artistKey != null) 'artist_key': artistKey,
      if (artistName != null) 'artist_name': artistName,
      if (artistId != null) 'artist_id': artistId,
      if (deleted != null) 'deleted': deleted,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FollowedArtistsCompanion copyWith({
    Value<String>? artistKey,
    Value<String>? artistName,
    Value<String?>? artistId,
    Value<bool>? deleted,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return FollowedArtistsCompanion(
      artistKey: artistKey ?? this.artistKey,
      artistName: artistName ?? this.artistName,
      artistId: artistId ?? this.artistId,
      deleted: deleted ?? this.deleted,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (artistKey.present) {
      map['artist_key'] = Variable<String>(artistKey.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FollowedArtistsCompanion(')
          ..write('artistKey: $artistKey, ')
          ..write('artistName: $artistName, ')
          ..write('artistId: $artistId, ')
          ..write('deleted: $deleted, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PinnedItemsTableTable extends PinnedItemsTable
    with TableInfo<$PinnedItemsTableTable, PinnedItemsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PinnedItemsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subtitleMeta = const VerificationMeta(
    'subtitle',
  );
  @override
  late final GeneratedColumn<String> subtitle = GeneratedColumn<String>(
    'subtitle',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _feedUrlMeta = const VerificationMeta(
    'feedUrl',
  );
  @override
  late final GeneratedColumn<String> feedUrl = GeneratedColumn<String>(
    'feed_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    key,
    itemId,
    kind,
    title,
    subtitle,
    artworkUrl,
    artistId,
    albumId,
    feedUrl,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pinned_items_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<PinnedItemsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('subtitle')) {
      context.handle(
        _subtitleMeta,
        subtitle.isAcceptableOrUnknown(data['subtitle']!, _subtitleMeta),
      );
    } else if (isInserting) {
      context.missing(_subtitleMeta);
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('feed_url')) {
      context.handle(
        _feedUrlMeta,
        feedUrl.isAcceptableOrUnknown(data['feed_url']!, _feedUrlMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  PinnedItemsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PinnedItemsTableData(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      subtitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subtitle'],
      )!,
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      feedUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feed_url'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PinnedItemsTableTable createAlias(String alias) {
    return $PinnedItemsTableTable(attachedDatabase, alias);
  }
}

class PinnedItemsTableData extends DataClass
    implements Insertable<PinnedItemsTableData> {
  final String key;
  final String itemId;
  final String kind;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final String? artistId;
  final String? albumId;
  final String? feedUrl;
  final int updatedAt;
  const PinnedItemsTableData({
    required this.key,
    required this.itemId,
    required this.kind,
    required this.title,
    required this.subtitle,
    this.artworkUrl,
    this.artistId,
    this.albumId,
    this.feedUrl,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['item_id'] = Variable<String>(itemId);
    map['kind'] = Variable<String>(kind);
    map['title'] = Variable<String>(title);
    map['subtitle'] = Variable<String>(subtitle);
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    if (!nullToAbsent || feedUrl != null) {
      map['feed_url'] = Variable<String>(feedUrl);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PinnedItemsTableCompanion toCompanion(bool nullToAbsent) {
    return PinnedItemsTableCompanion(
      key: Value(key),
      itemId: Value(itemId),
      kind: Value(kind),
      title: Value(title),
      subtitle: Value(subtitle),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      feedUrl: feedUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(feedUrl),
      updatedAt: Value(updatedAt),
    );
  }

  factory PinnedItemsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PinnedItemsTableData(
      key: serializer.fromJson<String>(json['key']),
      itemId: serializer.fromJson<String>(json['itemId']),
      kind: serializer.fromJson<String>(json['kind']),
      title: serializer.fromJson<String>(json['title']),
      subtitle: serializer.fromJson<String>(json['subtitle']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      feedUrl: serializer.fromJson<String?>(json['feedUrl']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'itemId': serializer.toJson<String>(itemId),
      'kind': serializer.toJson<String>(kind),
      'title': serializer.toJson<String>(title),
      'subtitle': serializer.toJson<String>(subtitle),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'artistId': serializer.toJson<String?>(artistId),
      'albumId': serializer.toJson<String?>(albumId),
      'feedUrl': serializer.toJson<String?>(feedUrl),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  PinnedItemsTableData copyWith({
    String? key,
    String? itemId,
    String? kind,
    String? title,
    String? subtitle,
    Value<String?> artworkUrl = const Value.absent(),
    Value<String?> artistId = const Value.absent(),
    Value<String?> albumId = const Value.absent(),
    Value<String?> feedUrl = const Value.absent(),
    int? updatedAt,
  }) => PinnedItemsTableData(
    key: key ?? this.key,
    itemId: itemId ?? this.itemId,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    artistId: artistId.present ? artistId.value : this.artistId,
    albumId: albumId.present ? albumId.value : this.albumId,
    feedUrl: feedUrl.present ? feedUrl.value : this.feedUrl,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PinnedItemsTableData copyWithCompanion(PinnedItemsTableCompanion data) {
    return PinnedItemsTableData(
      key: data.key.present ? data.key.value : this.key,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      kind: data.kind.present ? data.kind.value : this.kind,
      title: data.title.present ? data.title.value : this.title,
      subtitle: data.subtitle.present ? data.subtitle.value : this.subtitle,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      feedUrl: data.feedUrl.present ? data.feedUrl.value : this.feedUrl,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PinnedItemsTableData(')
          ..write('key: $key, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('artistId: $artistId, ')
          ..write('albumId: $albumId, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    key,
    itemId,
    kind,
    title,
    subtitle,
    artworkUrl,
    artistId,
    albumId,
    feedUrl,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PinnedItemsTableData &&
          other.key == this.key &&
          other.itemId == this.itemId &&
          other.kind == this.kind &&
          other.title == this.title &&
          other.subtitle == this.subtitle &&
          other.artworkUrl == this.artworkUrl &&
          other.artistId == this.artistId &&
          other.albumId == this.albumId &&
          other.feedUrl == this.feedUrl &&
          other.updatedAt == this.updatedAt);
}

class PinnedItemsTableCompanion extends UpdateCompanion<PinnedItemsTableData> {
  final Value<String> key;
  final Value<String> itemId;
  final Value<String> kind;
  final Value<String> title;
  final Value<String> subtitle;
  final Value<String?> artworkUrl;
  final Value<String?> artistId;
  final Value<String?> albumId;
  final Value<String?> feedUrl;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const PinnedItemsTableCompanion({
    this.key = const Value.absent(),
    this.itemId = const Value.absent(),
    this.kind = const Value.absent(),
    this.title = const Value.absent(),
    this.subtitle = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.artistId = const Value.absent(),
    this.albumId = const Value.absent(),
    this.feedUrl = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PinnedItemsTableCompanion.insert({
    required String key,
    required String itemId,
    required String kind,
    required String title,
    required String subtitle,
    this.artworkUrl = const Value.absent(),
    this.artistId = const Value.absent(),
    this.albumId = const Value.absent(),
    this.feedUrl = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       itemId = Value(itemId),
       kind = Value(kind),
       title = Value(title),
       subtitle = Value(subtitle),
       updatedAt = Value(updatedAt);
  static Insertable<PinnedItemsTableData> custom({
    Expression<String>? key,
    Expression<String>? itemId,
    Expression<String>? kind,
    Expression<String>? title,
    Expression<String>? subtitle,
    Expression<String>? artworkUrl,
    Expression<String>? artistId,
    Expression<String>? albumId,
    Expression<String>? feedUrl,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (itemId != null) 'item_id': itemId,
      if (kind != null) 'kind': kind,
      if (title != null) 'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (artistId != null) 'artist_id': artistId,
      if (albumId != null) 'album_id': albumId,
      if (feedUrl != null) 'feed_url': feedUrl,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PinnedItemsTableCompanion copyWith({
    Value<String>? key,
    Value<String>? itemId,
    Value<String>? kind,
    Value<String>? title,
    Value<String>? subtitle,
    Value<String?>? artworkUrl,
    Value<String?>? artistId,
    Value<String?>? albumId,
    Value<String?>? feedUrl,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return PinnedItemsTableCompanion(
      key: key ?? this.key,
      itemId: itemId ?? this.itemId,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      artistId: artistId ?? this.artistId,
      albumId: albumId ?? this.albumId,
      feedUrl: feedUrl ?? this.feedUrl,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (subtitle.present) {
      map['subtitle'] = Variable<String>(subtitle.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (feedUrl.present) {
      map['feed_url'] = Variable<String>(feedUrl.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PinnedItemsTableCompanion(')
          ..write('key: $key, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('artistId: $artistId, ')
          ..write('albumId: $albumId, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PodcastAdSegmentsTable extends PodcastAdSegments
    with TableInfo<$PodcastAdSegmentsTable, PodcastAdSegment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PodcastAdSegmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _episodeIdMeta = const VerificationMeta(
    'episodeId',
  );
  @override
  late final GeneratedColumn<String> episodeId = GeneratedColumn<String>(
    'episode_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _feedUrlMeta = const VerificationMeta(
    'feedUrl',
  );
  @override
  late final GeneratedColumn<String> feedUrl = GeneratedColumn<String>(
    'feed_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMsMeta = const VerificationMeta(
    'startMs',
  );
  @override
  late final GeneratedColumn<int> startMs = GeneratedColumn<int>(
    'start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMsMeta = const VerificationMeta('endMs');
  @override
  late final GeneratedColumn<int> endMs = GeneratedColumn<int>(
    'end_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _snippetMeta = const VerificationMeta(
    'snippet',
  );
  @override
  late final GeneratedColumn<String> snippet = GeneratedColumn<String>(
    'snippet',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    episodeId,
    feedUrl,
    startMs,
    endMs,
    source,
    confidence,
    status,
    snippet,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'podcast_ad_segments';
  @override
  VerificationContext validateIntegrity(
    Insertable<PodcastAdSegment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('episode_id')) {
      context.handle(
        _episodeIdMeta,
        episodeId.isAcceptableOrUnknown(data['episode_id']!, _episodeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_episodeIdMeta);
    }
    if (data.containsKey('feed_url')) {
      context.handle(
        _feedUrlMeta,
        feedUrl.isAcceptableOrUnknown(data['feed_url']!, _feedUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_feedUrlMeta);
    }
    if (data.containsKey('start_ms')) {
      context.handle(
        _startMsMeta,
        startMs.isAcceptableOrUnknown(data['start_ms']!, _startMsMeta),
      );
    } else if (isInserting) {
      context.missing(_startMsMeta);
    }
    if (data.containsKey('end_ms')) {
      context.handle(
        _endMsMeta,
        endMs.isAcceptableOrUnknown(data['end_ms']!, _endMsMeta),
      );
    } else if (isInserting) {
      context.missing(_endMsMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('snippet')) {
      context.handle(
        _snippetMeta,
        snippet.isAcceptableOrUnknown(data['snippet']!, _snippetMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PodcastAdSegment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PodcastAdSegment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      episodeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_id'],
      )!,
      feedUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feed_url'],
      )!,
      startMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_ms'],
      )!,
      endMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_ms'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      snippet: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}snippet'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PodcastAdSegmentsTable createAlias(String alias) {
    return $PodcastAdSegmentsTable(attachedDatabase, alias);
  }
}

class PodcastAdSegment extends DataClass
    implements Insertable<PodcastAdSegment> {
  final String id;
  final String episodeId;
  final String feedUrl;
  final int startMs;
  final int endMs;
  final String source;
  final double confidence;
  final String status;
  final String snippet;
  final int createdAt;
  const PodcastAdSegment({
    required this.id,
    required this.episodeId,
    required this.feedUrl,
    required this.startMs,
    required this.endMs,
    required this.source,
    required this.confidence,
    required this.status,
    required this.snippet,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['episode_id'] = Variable<String>(episodeId);
    map['feed_url'] = Variable<String>(feedUrl);
    map['start_ms'] = Variable<int>(startMs);
    map['end_ms'] = Variable<int>(endMs);
    map['source'] = Variable<String>(source);
    map['confidence'] = Variable<double>(confidence);
    map['status'] = Variable<String>(status);
    map['snippet'] = Variable<String>(snippet);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  PodcastAdSegmentsCompanion toCompanion(bool nullToAbsent) {
    return PodcastAdSegmentsCompanion(
      id: Value(id),
      episodeId: Value(episodeId),
      feedUrl: Value(feedUrl),
      startMs: Value(startMs),
      endMs: Value(endMs),
      source: Value(source),
      confidence: Value(confidence),
      status: Value(status),
      snippet: Value(snippet),
      createdAt: Value(createdAt),
    );
  }

  factory PodcastAdSegment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PodcastAdSegment(
      id: serializer.fromJson<String>(json['id']),
      episodeId: serializer.fromJson<String>(json['episodeId']),
      feedUrl: serializer.fromJson<String>(json['feedUrl']),
      startMs: serializer.fromJson<int>(json['startMs']),
      endMs: serializer.fromJson<int>(json['endMs']),
      source: serializer.fromJson<String>(json['source']),
      confidence: serializer.fromJson<double>(json['confidence']),
      status: serializer.fromJson<String>(json['status']),
      snippet: serializer.fromJson<String>(json['snippet']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'episodeId': serializer.toJson<String>(episodeId),
      'feedUrl': serializer.toJson<String>(feedUrl),
      'startMs': serializer.toJson<int>(startMs),
      'endMs': serializer.toJson<int>(endMs),
      'source': serializer.toJson<String>(source),
      'confidence': serializer.toJson<double>(confidence),
      'status': serializer.toJson<String>(status),
      'snippet': serializer.toJson<String>(snippet),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  PodcastAdSegment copyWith({
    String? id,
    String? episodeId,
    String? feedUrl,
    int? startMs,
    int? endMs,
    String? source,
    double? confidence,
    String? status,
    String? snippet,
    int? createdAt,
  }) => PodcastAdSegment(
    id: id ?? this.id,
    episodeId: episodeId ?? this.episodeId,
    feedUrl: feedUrl ?? this.feedUrl,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    source: source ?? this.source,
    confidence: confidence ?? this.confidence,
    status: status ?? this.status,
    snippet: snippet ?? this.snippet,
    createdAt: createdAt ?? this.createdAt,
  );
  PodcastAdSegment copyWithCompanion(PodcastAdSegmentsCompanion data) {
    return PodcastAdSegment(
      id: data.id.present ? data.id.value : this.id,
      episodeId: data.episodeId.present ? data.episodeId.value : this.episodeId,
      feedUrl: data.feedUrl.present ? data.feedUrl.value : this.feedUrl,
      startMs: data.startMs.present ? data.startMs.value : this.startMs,
      endMs: data.endMs.present ? data.endMs.value : this.endMs,
      source: data.source.present ? data.source.value : this.source,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      status: data.status.present ? data.status.value : this.status,
      snippet: data.snippet.present ? data.snippet.value : this.snippet,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PodcastAdSegment(')
          ..write('id: $id, ')
          ..write('episodeId: $episodeId, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('source: $source, ')
          ..write('confidence: $confidence, ')
          ..write('status: $status, ')
          ..write('snippet: $snippet, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    episodeId,
    feedUrl,
    startMs,
    endMs,
    source,
    confidence,
    status,
    snippet,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PodcastAdSegment &&
          other.id == this.id &&
          other.episodeId == this.episodeId &&
          other.feedUrl == this.feedUrl &&
          other.startMs == this.startMs &&
          other.endMs == this.endMs &&
          other.source == this.source &&
          other.confidence == this.confidence &&
          other.status == this.status &&
          other.snippet == this.snippet &&
          other.createdAt == this.createdAt);
}

class PodcastAdSegmentsCompanion extends UpdateCompanion<PodcastAdSegment> {
  final Value<String> id;
  final Value<String> episodeId;
  final Value<String> feedUrl;
  final Value<int> startMs;
  final Value<int> endMs;
  final Value<String> source;
  final Value<double> confidence;
  final Value<String> status;
  final Value<String> snippet;
  final Value<int> createdAt;
  final Value<int> rowid;
  const PodcastAdSegmentsCompanion({
    this.id = const Value.absent(),
    this.episodeId = const Value.absent(),
    this.feedUrl = const Value.absent(),
    this.startMs = const Value.absent(),
    this.endMs = const Value.absent(),
    this.source = const Value.absent(),
    this.confidence = const Value.absent(),
    this.status = const Value.absent(),
    this.snippet = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PodcastAdSegmentsCompanion.insert({
    required String id,
    required String episodeId,
    required String feedUrl,
    required int startMs,
    required int endMs,
    required String source,
    this.confidence = const Value.absent(),
    this.status = const Value.absent(),
    this.snippet = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       episodeId = Value(episodeId),
       feedUrl = Value(feedUrl),
       startMs = Value(startMs),
       endMs = Value(endMs),
       source = Value(source),
       createdAt = Value(createdAt);
  static Insertable<PodcastAdSegment> custom({
    Expression<String>? id,
    Expression<String>? episodeId,
    Expression<String>? feedUrl,
    Expression<int>? startMs,
    Expression<int>? endMs,
    Expression<String>? source,
    Expression<double>? confidence,
    Expression<String>? status,
    Expression<String>? snippet,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (episodeId != null) 'episode_id': episodeId,
      if (feedUrl != null) 'feed_url': feedUrl,
      if (startMs != null) 'start_ms': startMs,
      if (endMs != null) 'end_ms': endMs,
      if (source != null) 'source': source,
      if (confidence != null) 'confidence': confidence,
      if (status != null) 'status': status,
      if (snippet != null) 'snippet': snippet,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PodcastAdSegmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? episodeId,
    Value<String>? feedUrl,
    Value<int>? startMs,
    Value<int>? endMs,
    Value<String>? source,
    Value<double>? confidence,
    Value<String>? status,
    Value<String>? snippet,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return PodcastAdSegmentsCompanion(
      id: id ?? this.id,
      episodeId: episodeId ?? this.episodeId,
      feedUrl: feedUrl ?? this.feedUrl,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      source: source ?? this.source,
      confidence: confidence ?? this.confidence,
      status: status ?? this.status,
      snippet: snippet ?? this.snippet,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (episodeId.present) {
      map['episode_id'] = Variable<String>(episodeId.value);
    }
    if (feedUrl.present) {
      map['feed_url'] = Variable<String>(feedUrl.value);
    }
    if (startMs.present) {
      map['start_ms'] = Variable<int>(startMs.value);
    }
    if (endMs.present) {
      map['end_ms'] = Variable<int>(endMs.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (snippet.present) {
      map['snippet'] = Variable<String>(snippet.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PodcastAdSegmentsCompanion(')
          ..write('id: $id, ')
          ..write('episodeId: $episodeId, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('source: $source, ')
          ..write('confidence: $confidence, ')
          ..write('status: $status, ')
          ..write('snippet: $snippet, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PodcastAdExamplesTable extends PodcastAdExamples
    with TableInfo<$PodcastAdExamplesTable, PodcastAdExample> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PodcastAdExamplesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _feedUrlMeta = const VerificationMeta(
    'feedUrl',
  );
  @override
  late final GeneratedColumn<String> feedUrl = GeneratedColumn<String>(
    'feed_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _episodeIdMeta = const VerificationMeta(
    'episodeId',
  );
  @override
  late final GeneratedColumn<String> episodeId = GeneratedColumn<String>(
    'episode_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isAdMeta = const VerificationMeta('isAd');
  @override
  late final GeneratedColumn<bool> isAd = GeneratedColumn<bool>(
    'is_ad',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_ad" IN (0, 1))',
    ),
  );
  static const VerificationMeta _snippetMeta = const VerificationMeta(
    'snippet',
  );
  @override
  late final GeneratedColumn<String> snippet = GeneratedColumn<String>(
    'snippet',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMsMeta = const VerificationMeta(
    'startMs',
  );
  @override
  late final GeneratedColumn<int> startMs = GeneratedColumn<int>(
    'start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMsMeta = const VerificationMeta('endMs');
  @override
  late final GeneratedColumn<int> endMs = GeneratedColumn<int>(
    'end_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    feedUrl,
    episodeId,
    isAd,
    snippet,
    startMs,
    endMs,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'podcast_ad_examples';
  @override
  VerificationContext validateIntegrity(
    Insertable<PodcastAdExample> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('feed_url')) {
      context.handle(
        _feedUrlMeta,
        feedUrl.isAcceptableOrUnknown(data['feed_url']!, _feedUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_feedUrlMeta);
    }
    if (data.containsKey('episode_id')) {
      context.handle(
        _episodeIdMeta,
        episodeId.isAcceptableOrUnknown(data['episode_id']!, _episodeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_episodeIdMeta);
    }
    if (data.containsKey('is_ad')) {
      context.handle(
        _isAdMeta,
        isAd.isAcceptableOrUnknown(data['is_ad']!, _isAdMeta),
      );
    } else if (isInserting) {
      context.missing(_isAdMeta);
    }
    if (data.containsKey('snippet')) {
      context.handle(
        _snippetMeta,
        snippet.isAcceptableOrUnknown(data['snippet']!, _snippetMeta),
      );
    } else if (isInserting) {
      context.missing(_snippetMeta);
    }
    if (data.containsKey('start_ms')) {
      context.handle(
        _startMsMeta,
        startMs.isAcceptableOrUnknown(data['start_ms']!, _startMsMeta),
      );
    } else if (isInserting) {
      context.missing(_startMsMeta);
    }
    if (data.containsKey('end_ms')) {
      context.handle(
        _endMsMeta,
        endMs.isAcceptableOrUnknown(data['end_ms']!, _endMsMeta),
      );
    } else if (isInserting) {
      context.missing(_endMsMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PodcastAdExample map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PodcastAdExample(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      feedUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feed_url'],
      )!,
      episodeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_id'],
      )!,
      isAd: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_ad'],
      )!,
      snippet: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}snippet'],
      )!,
      startMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_ms'],
      )!,
      endMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_ms'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PodcastAdExamplesTable createAlias(String alias) {
    return $PodcastAdExamplesTable(attachedDatabase, alias);
  }
}

class PodcastAdExample extends DataClass
    implements Insertable<PodcastAdExample> {
  final String id;
  final String feedUrl;
  final String episodeId;
  final bool isAd;
  final String snippet;
  final int startMs;
  final int endMs;
  final int createdAt;
  const PodcastAdExample({
    required this.id,
    required this.feedUrl,
    required this.episodeId,
    required this.isAd,
    required this.snippet,
    required this.startMs,
    required this.endMs,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['feed_url'] = Variable<String>(feedUrl);
    map['episode_id'] = Variable<String>(episodeId);
    map['is_ad'] = Variable<bool>(isAd);
    map['snippet'] = Variable<String>(snippet);
    map['start_ms'] = Variable<int>(startMs);
    map['end_ms'] = Variable<int>(endMs);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  PodcastAdExamplesCompanion toCompanion(bool nullToAbsent) {
    return PodcastAdExamplesCompanion(
      id: Value(id),
      feedUrl: Value(feedUrl),
      episodeId: Value(episodeId),
      isAd: Value(isAd),
      snippet: Value(snippet),
      startMs: Value(startMs),
      endMs: Value(endMs),
      createdAt: Value(createdAt),
    );
  }

  factory PodcastAdExample.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PodcastAdExample(
      id: serializer.fromJson<String>(json['id']),
      feedUrl: serializer.fromJson<String>(json['feedUrl']),
      episodeId: serializer.fromJson<String>(json['episodeId']),
      isAd: serializer.fromJson<bool>(json['isAd']),
      snippet: serializer.fromJson<String>(json['snippet']),
      startMs: serializer.fromJson<int>(json['startMs']),
      endMs: serializer.fromJson<int>(json['endMs']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'feedUrl': serializer.toJson<String>(feedUrl),
      'episodeId': serializer.toJson<String>(episodeId),
      'isAd': serializer.toJson<bool>(isAd),
      'snippet': serializer.toJson<String>(snippet),
      'startMs': serializer.toJson<int>(startMs),
      'endMs': serializer.toJson<int>(endMs),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  PodcastAdExample copyWith({
    String? id,
    String? feedUrl,
    String? episodeId,
    bool? isAd,
    String? snippet,
    int? startMs,
    int? endMs,
    int? createdAt,
  }) => PodcastAdExample(
    id: id ?? this.id,
    feedUrl: feedUrl ?? this.feedUrl,
    episodeId: episodeId ?? this.episodeId,
    isAd: isAd ?? this.isAd,
    snippet: snippet ?? this.snippet,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    createdAt: createdAt ?? this.createdAt,
  );
  PodcastAdExample copyWithCompanion(PodcastAdExamplesCompanion data) {
    return PodcastAdExample(
      id: data.id.present ? data.id.value : this.id,
      feedUrl: data.feedUrl.present ? data.feedUrl.value : this.feedUrl,
      episodeId: data.episodeId.present ? data.episodeId.value : this.episodeId,
      isAd: data.isAd.present ? data.isAd.value : this.isAd,
      snippet: data.snippet.present ? data.snippet.value : this.snippet,
      startMs: data.startMs.present ? data.startMs.value : this.startMs,
      endMs: data.endMs.present ? data.endMs.value : this.endMs,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PodcastAdExample(')
          ..write('id: $id, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('episodeId: $episodeId, ')
          ..write('isAd: $isAd, ')
          ..write('snippet: $snippet, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    feedUrl,
    episodeId,
    isAd,
    snippet,
    startMs,
    endMs,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PodcastAdExample &&
          other.id == this.id &&
          other.feedUrl == this.feedUrl &&
          other.episodeId == this.episodeId &&
          other.isAd == this.isAd &&
          other.snippet == this.snippet &&
          other.startMs == this.startMs &&
          other.endMs == this.endMs &&
          other.createdAt == this.createdAt);
}

class PodcastAdExamplesCompanion extends UpdateCompanion<PodcastAdExample> {
  final Value<String> id;
  final Value<String> feedUrl;
  final Value<String> episodeId;
  final Value<bool> isAd;
  final Value<String> snippet;
  final Value<int> startMs;
  final Value<int> endMs;
  final Value<int> createdAt;
  final Value<int> rowid;
  const PodcastAdExamplesCompanion({
    this.id = const Value.absent(),
    this.feedUrl = const Value.absent(),
    this.episodeId = const Value.absent(),
    this.isAd = const Value.absent(),
    this.snippet = const Value.absent(),
    this.startMs = const Value.absent(),
    this.endMs = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PodcastAdExamplesCompanion.insert({
    required String id,
    required String feedUrl,
    required String episodeId,
    required bool isAd,
    required String snippet,
    required int startMs,
    required int endMs,
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       feedUrl = Value(feedUrl),
       episodeId = Value(episodeId),
       isAd = Value(isAd),
       snippet = Value(snippet),
       startMs = Value(startMs),
       endMs = Value(endMs),
       createdAt = Value(createdAt);
  static Insertable<PodcastAdExample> custom({
    Expression<String>? id,
    Expression<String>? feedUrl,
    Expression<String>? episodeId,
    Expression<bool>? isAd,
    Expression<String>? snippet,
    Expression<int>? startMs,
    Expression<int>? endMs,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (feedUrl != null) 'feed_url': feedUrl,
      if (episodeId != null) 'episode_id': episodeId,
      if (isAd != null) 'is_ad': isAd,
      if (snippet != null) 'snippet': snippet,
      if (startMs != null) 'start_ms': startMs,
      if (endMs != null) 'end_ms': endMs,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PodcastAdExamplesCompanion copyWith({
    Value<String>? id,
    Value<String>? feedUrl,
    Value<String>? episodeId,
    Value<bool>? isAd,
    Value<String>? snippet,
    Value<int>? startMs,
    Value<int>? endMs,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return PodcastAdExamplesCompanion(
      id: id ?? this.id,
      feedUrl: feedUrl ?? this.feedUrl,
      episodeId: episodeId ?? this.episodeId,
      isAd: isAd ?? this.isAd,
      snippet: snippet ?? this.snippet,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (feedUrl.present) {
      map['feed_url'] = Variable<String>(feedUrl.value);
    }
    if (episodeId.present) {
      map['episode_id'] = Variable<String>(episodeId.value);
    }
    if (isAd.present) {
      map['is_ad'] = Variable<bool>(isAd.value);
    }
    if (snippet.present) {
      map['snippet'] = Variable<String>(snippet.value);
    }
    if (startMs.present) {
      map['start_ms'] = Variable<int>(startMs.value);
    }
    if (endMs.present) {
      map['end_ms'] = Variable<int>(endMs.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PodcastAdExamplesCompanion(')
          ..write('id: $id, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('episodeId: $episodeId, ')
          ..write('isAd: $isAd, ')
          ..write('snippet: $snippet, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PodcastAdFingerprintsTable extends PodcastAdFingerprints
    with TableInfo<$PodcastAdFingerprintsTable, PodcastAdFingerprint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PodcastAdFingerprintsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _feedUrlMeta = const VerificationMeta(
    'feedUrl',
  );
  @override
  late final GeneratedColumn<String> feedUrl = GeneratedColumn<String>(
    'feed_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _episodeIdMeta = const VerificationMeta(
    'episodeId',
  );
  @override
  late final GeneratedColumn<String> episodeId = GeneratedColumn<String>(
    'episode_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _signatureJsonMeta = const VerificationMeta(
    'signatureJson',
  );
  @override
  late final GeneratedColumn<String> signatureJson = GeneratedColumn<String>(
    'signature_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hitCountMeta = const VerificationMeta(
    'hitCount',
  );
  @override
  late final GeneratedColumn<int> hitCount = GeneratedColumn<int>(
    'hit_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    feedUrl,
    episodeId,
    label,
    durationMs,
    signatureJson,
    hitCount,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'podcast_ad_fingerprints';
  @override
  VerificationContext validateIntegrity(
    Insertable<PodcastAdFingerprint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('feed_url')) {
      context.handle(
        _feedUrlMeta,
        feedUrl.isAcceptableOrUnknown(data['feed_url']!, _feedUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_feedUrlMeta);
    }
    if (data.containsKey('episode_id')) {
      context.handle(
        _episodeIdMeta,
        episodeId.isAcceptableOrUnknown(data['episode_id']!, _episodeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_episodeIdMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('signature_json')) {
      context.handle(
        _signatureJsonMeta,
        signatureJson.isAcceptableOrUnknown(
          data['signature_json']!,
          _signatureJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_signatureJsonMeta);
    }
    if (data.containsKey('hit_count')) {
      context.handle(
        _hitCountMeta,
        hitCount.isAcceptableOrUnknown(data['hit_count']!, _hitCountMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PodcastAdFingerprint map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PodcastAdFingerprint(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      feedUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feed_url'],
      )!,
      episodeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_id'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      signatureJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}signature_json'],
      )!,
      hitCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hit_count'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PodcastAdFingerprintsTable createAlias(String alias) {
    return $PodcastAdFingerprintsTable(attachedDatabase, alias);
  }
}

class PodcastAdFingerprint extends DataClass
    implements Insertable<PodcastAdFingerprint> {
  final String id;
  final String feedUrl;
  final String episodeId;
  final String label;
  final int durationMs;
  final String signatureJson;
  final int hitCount;
  final int createdAt;
  const PodcastAdFingerprint({
    required this.id,
    required this.feedUrl,
    required this.episodeId,
    required this.label,
    required this.durationMs,
    required this.signatureJson,
    required this.hitCount,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['feed_url'] = Variable<String>(feedUrl);
    map['episode_id'] = Variable<String>(episodeId);
    map['label'] = Variable<String>(label);
    map['duration_ms'] = Variable<int>(durationMs);
    map['signature_json'] = Variable<String>(signatureJson);
    map['hit_count'] = Variable<int>(hitCount);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  PodcastAdFingerprintsCompanion toCompanion(bool nullToAbsent) {
    return PodcastAdFingerprintsCompanion(
      id: Value(id),
      feedUrl: Value(feedUrl),
      episodeId: Value(episodeId),
      label: Value(label),
      durationMs: Value(durationMs),
      signatureJson: Value(signatureJson),
      hitCount: Value(hitCount),
      createdAt: Value(createdAt),
    );
  }

  factory PodcastAdFingerprint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PodcastAdFingerprint(
      id: serializer.fromJson<String>(json['id']),
      feedUrl: serializer.fromJson<String>(json['feedUrl']),
      episodeId: serializer.fromJson<String>(json['episodeId']),
      label: serializer.fromJson<String>(json['label']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      signatureJson: serializer.fromJson<String>(json['signatureJson']),
      hitCount: serializer.fromJson<int>(json['hitCount']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'feedUrl': serializer.toJson<String>(feedUrl),
      'episodeId': serializer.toJson<String>(episodeId),
      'label': serializer.toJson<String>(label),
      'durationMs': serializer.toJson<int>(durationMs),
      'signatureJson': serializer.toJson<String>(signatureJson),
      'hitCount': serializer.toJson<int>(hitCount),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  PodcastAdFingerprint copyWith({
    String? id,
    String? feedUrl,
    String? episodeId,
    String? label,
    int? durationMs,
    String? signatureJson,
    int? hitCount,
    int? createdAt,
  }) => PodcastAdFingerprint(
    id: id ?? this.id,
    feedUrl: feedUrl ?? this.feedUrl,
    episodeId: episodeId ?? this.episodeId,
    label: label ?? this.label,
    durationMs: durationMs ?? this.durationMs,
    signatureJson: signatureJson ?? this.signatureJson,
    hitCount: hitCount ?? this.hitCount,
    createdAt: createdAt ?? this.createdAt,
  );
  PodcastAdFingerprint copyWithCompanion(PodcastAdFingerprintsCompanion data) {
    return PodcastAdFingerprint(
      id: data.id.present ? data.id.value : this.id,
      feedUrl: data.feedUrl.present ? data.feedUrl.value : this.feedUrl,
      episodeId: data.episodeId.present ? data.episodeId.value : this.episodeId,
      label: data.label.present ? data.label.value : this.label,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      signatureJson: data.signatureJson.present
          ? data.signatureJson.value
          : this.signatureJson,
      hitCount: data.hitCount.present ? data.hitCount.value : this.hitCount,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PodcastAdFingerprint(')
          ..write('id: $id, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('episodeId: $episodeId, ')
          ..write('label: $label, ')
          ..write('durationMs: $durationMs, ')
          ..write('signatureJson: $signatureJson, ')
          ..write('hitCount: $hitCount, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    feedUrl,
    episodeId,
    label,
    durationMs,
    signatureJson,
    hitCount,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PodcastAdFingerprint &&
          other.id == this.id &&
          other.feedUrl == this.feedUrl &&
          other.episodeId == this.episodeId &&
          other.label == this.label &&
          other.durationMs == this.durationMs &&
          other.signatureJson == this.signatureJson &&
          other.hitCount == this.hitCount &&
          other.createdAt == this.createdAt);
}

class PodcastAdFingerprintsCompanion
    extends UpdateCompanion<PodcastAdFingerprint> {
  final Value<String> id;
  final Value<String> feedUrl;
  final Value<String> episodeId;
  final Value<String> label;
  final Value<int> durationMs;
  final Value<String> signatureJson;
  final Value<int> hitCount;
  final Value<int> createdAt;
  final Value<int> rowid;
  const PodcastAdFingerprintsCompanion({
    this.id = const Value.absent(),
    this.feedUrl = const Value.absent(),
    this.episodeId = const Value.absent(),
    this.label = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.signatureJson = const Value.absent(),
    this.hitCount = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PodcastAdFingerprintsCompanion.insert({
    required String id,
    required String feedUrl,
    required String episodeId,
    required String label,
    required int durationMs,
    required String signatureJson,
    this.hitCount = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       feedUrl = Value(feedUrl),
       episodeId = Value(episodeId),
       label = Value(label),
       durationMs = Value(durationMs),
       signatureJson = Value(signatureJson),
       createdAt = Value(createdAt);
  static Insertable<PodcastAdFingerprint> custom({
    Expression<String>? id,
    Expression<String>? feedUrl,
    Expression<String>? episodeId,
    Expression<String>? label,
    Expression<int>? durationMs,
    Expression<String>? signatureJson,
    Expression<int>? hitCount,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (feedUrl != null) 'feed_url': feedUrl,
      if (episodeId != null) 'episode_id': episodeId,
      if (label != null) 'label': label,
      if (durationMs != null) 'duration_ms': durationMs,
      if (signatureJson != null) 'signature_json': signatureJson,
      if (hitCount != null) 'hit_count': hitCount,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PodcastAdFingerprintsCompanion copyWith({
    Value<String>? id,
    Value<String>? feedUrl,
    Value<String>? episodeId,
    Value<String>? label,
    Value<int>? durationMs,
    Value<String>? signatureJson,
    Value<int>? hitCount,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return PodcastAdFingerprintsCompanion(
      id: id ?? this.id,
      feedUrl: feedUrl ?? this.feedUrl,
      episodeId: episodeId ?? this.episodeId,
      label: label ?? this.label,
      durationMs: durationMs ?? this.durationMs,
      signatureJson: signatureJson ?? this.signatureJson,
      hitCount: hitCount ?? this.hitCount,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (feedUrl.present) {
      map['feed_url'] = Variable<String>(feedUrl.value);
    }
    if (episodeId.present) {
      map['episode_id'] = Variable<String>(episodeId.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (signatureJson.present) {
      map['signature_json'] = Variable<String>(signatureJson.value);
    }
    if (hitCount.present) {
      map['hit_count'] = Variable<int>(hitCount.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PodcastAdFingerprintsCompanion(')
          ..write('id: $id, ')
          ..write('feedUrl: $feedUrl, ')
          ..write('episodeId: $episodeId, ')
          ..write('label: $label, ')
          ..write('durationMs: $durationMs, ')
          ..write('signatureJson: $signatureJson, ')
          ..write('hitCount: $hitCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PodcastShowPriorsTable extends PodcastShowPriors
    with TableInfo<$PodcastShowPriorsTable, PodcastShowPrior> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PodcastShowPriorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _feedUrlMeta = const VerificationMeta(
    'feedUrl',
  );
  @override
  late final GeneratedColumn<String> feedUrl = GeneratedColumn<String>(
    'feed_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _avgIntroMsMeta = const VerificationMeta(
    'avgIntroMs',
  );
  @override
  late final GeneratedColumn<int> avgIntroMs = GeneratedColumn<int>(
    'avg_intro_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _avgOutroMsMeta = const VerificationMeta(
    'avgOutroMs',
  );
  @override
  late final GeneratedColumn<int> avgOutroMs = GeneratedColumn<int>(
    'avg_outro_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _adZonesJsonMeta = const VerificationMeta(
    'adZonesJson',
  );
  @override
  late final GeneratedColumn<String> adZonesJson = GeneratedColumn<String>(
    'ad_zones_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _musicBoundaryCountMeta =
      const VerificationMeta('musicBoundaryCount');
  @override
  late final GeneratedColumn<int> musicBoundaryCount = GeneratedColumn<int>(
    'music_boundary_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _silenceBoundaryCountMeta =
      const VerificationMeta('silenceBoundaryCount');
  @override
  late final GeneratedColumn<int> silenceBoundaryCount = GeneratedColumn<int>(
    'silence_boundary_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sampleCountMeta = const VerificationMeta(
    'sampleCount',
  );
  @override
  late final GeneratedColumn<int> sampleCount = GeneratedColumn<int>(
    'sample_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    feedUrl,
    avgIntroMs,
    avgOutroMs,
    adZonesJson,
    musicBoundaryCount,
    silenceBoundaryCount,
    sampleCount,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'podcast_show_priors';
  @override
  VerificationContext validateIntegrity(
    Insertable<PodcastShowPrior> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('feed_url')) {
      context.handle(
        _feedUrlMeta,
        feedUrl.isAcceptableOrUnknown(data['feed_url']!, _feedUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_feedUrlMeta);
    }
    if (data.containsKey('avg_intro_ms')) {
      context.handle(
        _avgIntroMsMeta,
        avgIntroMs.isAcceptableOrUnknown(
          data['avg_intro_ms']!,
          _avgIntroMsMeta,
        ),
      );
    }
    if (data.containsKey('avg_outro_ms')) {
      context.handle(
        _avgOutroMsMeta,
        avgOutroMs.isAcceptableOrUnknown(
          data['avg_outro_ms']!,
          _avgOutroMsMeta,
        ),
      );
    }
    if (data.containsKey('ad_zones_json')) {
      context.handle(
        _adZonesJsonMeta,
        adZonesJson.isAcceptableOrUnknown(
          data['ad_zones_json']!,
          _adZonesJsonMeta,
        ),
      );
    }
    if (data.containsKey('music_boundary_count')) {
      context.handle(
        _musicBoundaryCountMeta,
        musicBoundaryCount.isAcceptableOrUnknown(
          data['music_boundary_count']!,
          _musicBoundaryCountMeta,
        ),
      );
    }
    if (data.containsKey('silence_boundary_count')) {
      context.handle(
        _silenceBoundaryCountMeta,
        silenceBoundaryCount.isAcceptableOrUnknown(
          data['silence_boundary_count']!,
          _silenceBoundaryCountMeta,
        ),
      );
    }
    if (data.containsKey('sample_count')) {
      context.handle(
        _sampleCountMeta,
        sampleCount.isAcceptableOrUnknown(
          data['sample_count']!,
          _sampleCountMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {feedUrl};
  @override
  PodcastShowPrior map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PodcastShowPrior(
      feedUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feed_url'],
      )!,
      avgIntroMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}avg_intro_ms'],
      )!,
      avgOutroMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}avg_outro_ms'],
      )!,
      adZonesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ad_zones_json'],
      )!,
      musicBoundaryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}music_boundary_count'],
      )!,
      silenceBoundaryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}silence_boundary_count'],
      )!,
      sampleCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_count'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PodcastShowPriorsTable createAlias(String alias) {
    return $PodcastShowPriorsTable(attachedDatabase, alias);
  }
}

class PodcastShowPrior extends DataClass
    implements Insertable<PodcastShowPrior> {
  final String feedUrl;
  final int avgIntroMs;
  final int avgOutroMs;
  final String adZonesJson;
  final int musicBoundaryCount;
  final int silenceBoundaryCount;
  final int sampleCount;
  final int updatedAt;
  const PodcastShowPrior({
    required this.feedUrl,
    required this.avgIntroMs,
    required this.avgOutroMs,
    required this.adZonesJson,
    required this.musicBoundaryCount,
    required this.silenceBoundaryCount,
    required this.sampleCount,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['feed_url'] = Variable<String>(feedUrl);
    map['avg_intro_ms'] = Variable<int>(avgIntroMs);
    map['avg_outro_ms'] = Variable<int>(avgOutroMs);
    map['ad_zones_json'] = Variable<String>(adZonesJson);
    map['music_boundary_count'] = Variable<int>(musicBoundaryCount);
    map['silence_boundary_count'] = Variable<int>(silenceBoundaryCount);
    map['sample_count'] = Variable<int>(sampleCount);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PodcastShowPriorsCompanion toCompanion(bool nullToAbsent) {
    return PodcastShowPriorsCompanion(
      feedUrl: Value(feedUrl),
      avgIntroMs: Value(avgIntroMs),
      avgOutroMs: Value(avgOutroMs),
      adZonesJson: Value(adZonesJson),
      musicBoundaryCount: Value(musicBoundaryCount),
      silenceBoundaryCount: Value(silenceBoundaryCount),
      sampleCount: Value(sampleCount),
      updatedAt: Value(updatedAt),
    );
  }

  factory PodcastShowPrior.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PodcastShowPrior(
      feedUrl: serializer.fromJson<String>(json['feedUrl']),
      avgIntroMs: serializer.fromJson<int>(json['avgIntroMs']),
      avgOutroMs: serializer.fromJson<int>(json['avgOutroMs']),
      adZonesJson: serializer.fromJson<String>(json['adZonesJson']),
      musicBoundaryCount: serializer.fromJson<int>(json['musicBoundaryCount']),
      silenceBoundaryCount: serializer.fromJson<int>(
        json['silenceBoundaryCount'],
      ),
      sampleCount: serializer.fromJson<int>(json['sampleCount']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'feedUrl': serializer.toJson<String>(feedUrl),
      'avgIntroMs': serializer.toJson<int>(avgIntroMs),
      'avgOutroMs': serializer.toJson<int>(avgOutroMs),
      'adZonesJson': serializer.toJson<String>(adZonesJson),
      'musicBoundaryCount': serializer.toJson<int>(musicBoundaryCount),
      'silenceBoundaryCount': serializer.toJson<int>(silenceBoundaryCount),
      'sampleCount': serializer.toJson<int>(sampleCount),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  PodcastShowPrior copyWith({
    String? feedUrl,
    int? avgIntroMs,
    int? avgOutroMs,
    String? adZonesJson,
    int? musicBoundaryCount,
    int? silenceBoundaryCount,
    int? sampleCount,
    int? updatedAt,
  }) => PodcastShowPrior(
    feedUrl: feedUrl ?? this.feedUrl,
    avgIntroMs: avgIntroMs ?? this.avgIntroMs,
    avgOutroMs: avgOutroMs ?? this.avgOutroMs,
    adZonesJson: adZonesJson ?? this.adZonesJson,
    musicBoundaryCount: musicBoundaryCount ?? this.musicBoundaryCount,
    silenceBoundaryCount: silenceBoundaryCount ?? this.silenceBoundaryCount,
    sampleCount: sampleCount ?? this.sampleCount,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PodcastShowPrior copyWithCompanion(PodcastShowPriorsCompanion data) {
    return PodcastShowPrior(
      feedUrl: data.feedUrl.present ? data.feedUrl.value : this.feedUrl,
      avgIntroMs: data.avgIntroMs.present
          ? data.avgIntroMs.value
          : this.avgIntroMs,
      avgOutroMs: data.avgOutroMs.present
          ? data.avgOutroMs.value
          : this.avgOutroMs,
      adZonesJson: data.adZonesJson.present
          ? data.adZonesJson.value
          : this.adZonesJson,
      musicBoundaryCount: data.musicBoundaryCount.present
          ? data.musicBoundaryCount.value
          : this.musicBoundaryCount,
      silenceBoundaryCount: data.silenceBoundaryCount.present
          ? data.silenceBoundaryCount.value
          : this.silenceBoundaryCount,
      sampleCount: data.sampleCount.present
          ? data.sampleCount.value
          : this.sampleCount,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PodcastShowPrior(')
          ..write('feedUrl: $feedUrl, ')
          ..write('avgIntroMs: $avgIntroMs, ')
          ..write('avgOutroMs: $avgOutroMs, ')
          ..write('adZonesJson: $adZonesJson, ')
          ..write('musicBoundaryCount: $musicBoundaryCount, ')
          ..write('silenceBoundaryCount: $silenceBoundaryCount, ')
          ..write('sampleCount: $sampleCount, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    feedUrl,
    avgIntroMs,
    avgOutroMs,
    adZonesJson,
    musicBoundaryCount,
    silenceBoundaryCount,
    sampleCount,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PodcastShowPrior &&
          other.feedUrl == this.feedUrl &&
          other.avgIntroMs == this.avgIntroMs &&
          other.avgOutroMs == this.avgOutroMs &&
          other.adZonesJson == this.adZonesJson &&
          other.musicBoundaryCount == this.musicBoundaryCount &&
          other.silenceBoundaryCount == this.silenceBoundaryCount &&
          other.sampleCount == this.sampleCount &&
          other.updatedAt == this.updatedAt);
}

class PodcastShowPriorsCompanion extends UpdateCompanion<PodcastShowPrior> {
  final Value<String> feedUrl;
  final Value<int> avgIntroMs;
  final Value<int> avgOutroMs;
  final Value<String> adZonesJson;
  final Value<int> musicBoundaryCount;
  final Value<int> silenceBoundaryCount;
  final Value<int> sampleCount;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const PodcastShowPriorsCompanion({
    this.feedUrl = const Value.absent(),
    this.avgIntroMs = const Value.absent(),
    this.avgOutroMs = const Value.absent(),
    this.adZonesJson = const Value.absent(),
    this.musicBoundaryCount = const Value.absent(),
    this.silenceBoundaryCount = const Value.absent(),
    this.sampleCount = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PodcastShowPriorsCompanion.insert({
    required String feedUrl,
    this.avgIntroMs = const Value.absent(),
    this.avgOutroMs = const Value.absent(),
    this.adZonesJson = const Value.absent(),
    this.musicBoundaryCount = const Value.absent(),
    this.silenceBoundaryCount = const Value.absent(),
    this.sampleCount = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : feedUrl = Value(feedUrl),
       updatedAt = Value(updatedAt);
  static Insertable<PodcastShowPrior> custom({
    Expression<String>? feedUrl,
    Expression<int>? avgIntroMs,
    Expression<int>? avgOutroMs,
    Expression<String>? adZonesJson,
    Expression<int>? musicBoundaryCount,
    Expression<int>? silenceBoundaryCount,
    Expression<int>? sampleCount,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (feedUrl != null) 'feed_url': feedUrl,
      if (avgIntroMs != null) 'avg_intro_ms': avgIntroMs,
      if (avgOutroMs != null) 'avg_outro_ms': avgOutroMs,
      if (adZonesJson != null) 'ad_zones_json': adZonesJson,
      if (musicBoundaryCount != null)
        'music_boundary_count': musicBoundaryCount,
      if (silenceBoundaryCount != null)
        'silence_boundary_count': silenceBoundaryCount,
      if (sampleCount != null) 'sample_count': sampleCount,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PodcastShowPriorsCompanion copyWith({
    Value<String>? feedUrl,
    Value<int>? avgIntroMs,
    Value<int>? avgOutroMs,
    Value<String>? adZonesJson,
    Value<int>? musicBoundaryCount,
    Value<int>? silenceBoundaryCount,
    Value<int>? sampleCount,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return PodcastShowPriorsCompanion(
      feedUrl: feedUrl ?? this.feedUrl,
      avgIntroMs: avgIntroMs ?? this.avgIntroMs,
      avgOutroMs: avgOutroMs ?? this.avgOutroMs,
      adZonesJson: adZonesJson ?? this.adZonesJson,
      musicBoundaryCount: musicBoundaryCount ?? this.musicBoundaryCount,
      silenceBoundaryCount: silenceBoundaryCount ?? this.silenceBoundaryCount,
      sampleCount: sampleCount ?? this.sampleCount,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (feedUrl.present) {
      map['feed_url'] = Variable<String>(feedUrl.value);
    }
    if (avgIntroMs.present) {
      map['avg_intro_ms'] = Variable<int>(avgIntroMs.value);
    }
    if (avgOutroMs.present) {
      map['avg_outro_ms'] = Variable<int>(avgOutroMs.value);
    }
    if (adZonesJson.present) {
      map['ad_zones_json'] = Variable<String>(adZonesJson.value);
    }
    if (musicBoundaryCount.present) {
      map['music_boundary_count'] = Variable<int>(musicBoundaryCount.value);
    }
    if (silenceBoundaryCount.present) {
      map['silence_boundary_count'] = Variable<int>(silenceBoundaryCount.value);
    }
    if (sampleCount.present) {
      map['sample_count'] = Variable<int>(sampleCount.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PodcastShowPriorsCompanion(')
          ..write('feedUrl: $feedUrl, ')
          ..write('avgIntroMs: $avgIntroMs, ')
          ..write('avgOutroMs: $avgOutroMs, ')
          ..write('adZonesJson: $adZonesJson, ')
          ..write('musicBoundaryCount: $musicBoundaryCount, ')
          ..write('silenceBoundaryCount: $silenceBoundaryCount, ')
          ..write('sampleCount: $sampleCount, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PodcastLocalTranscriptsTable extends PodcastLocalTranscripts
    with TableInfo<$PodcastLocalTranscriptsTable, PodcastLocalTranscript> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PodcastLocalTranscriptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _episodeIdMeta = const VerificationMeta(
    'episodeId',
  );
  @override
  late final GeneratedColumn<String> episodeId = GeneratedColumn<String>(
    'episode_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cuesJsonMeta = const VerificationMeta(
    'cuesJson',
  );
  @override
  late final GeneratedColumn<String> cuesJson = GeneratedColumn<String>(
    'cues_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _offsetSummaryMeta = const VerificationMeta(
    'offsetSummary',
  );
  @override
  late final GeneratedColumn<String> offsetSummary = GeneratedColumn<String>(
    'offset_summary',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    episodeId,
    source,
    cuesJson,
    offsetSummary,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'podcast_local_transcripts';
  @override
  VerificationContext validateIntegrity(
    Insertable<PodcastLocalTranscript> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('episode_id')) {
      context.handle(
        _episodeIdMeta,
        episodeId.isAcceptableOrUnknown(data['episode_id']!, _episodeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_episodeIdMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('cues_json')) {
      context.handle(
        _cuesJsonMeta,
        cuesJson.isAcceptableOrUnknown(data['cues_json']!, _cuesJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_cuesJsonMeta);
    }
    if (data.containsKey('offset_summary')) {
      context.handle(
        _offsetSummaryMeta,
        offsetSummary.isAcceptableOrUnknown(
          data['offset_summary']!,
          _offsetSummaryMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {episodeId};
  @override
  PodcastLocalTranscript map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PodcastLocalTranscript(
      episodeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_id'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      cuesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cues_json'],
      )!,
      offsetSummary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}offset_summary'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PodcastLocalTranscriptsTable createAlias(String alias) {
    return $PodcastLocalTranscriptsTable(attachedDatabase, alias);
  }
}

class PodcastLocalTranscript extends DataClass
    implements Insertable<PodcastLocalTranscript> {
  final String episodeId;
  final String source;
  final String cuesJson;
  final String offsetSummary;
  final int updatedAt;
  const PodcastLocalTranscript({
    required this.episodeId,
    required this.source,
    required this.cuesJson,
    required this.offsetSummary,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['episode_id'] = Variable<String>(episodeId);
    map['source'] = Variable<String>(source);
    map['cues_json'] = Variable<String>(cuesJson);
    map['offset_summary'] = Variable<String>(offsetSummary);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PodcastLocalTranscriptsCompanion toCompanion(bool nullToAbsent) {
    return PodcastLocalTranscriptsCompanion(
      episodeId: Value(episodeId),
      source: Value(source),
      cuesJson: Value(cuesJson),
      offsetSummary: Value(offsetSummary),
      updatedAt: Value(updatedAt),
    );
  }

  factory PodcastLocalTranscript.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PodcastLocalTranscript(
      episodeId: serializer.fromJson<String>(json['episodeId']),
      source: serializer.fromJson<String>(json['source']),
      cuesJson: serializer.fromJson<String>(json['cuesJson']),
      offsetSummary: serializer.fromJson<String>(json['offsetSummary']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'episodeId': serializer.toJson<String>(episodeId),
      'source': serializer.toJson<String>(source),
      'cuesJson': serializer.toJson<String>(cuesJson),
      'offsetSummary': serializer.toJson<String>(offsetSummary),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  PodcastLocalTranscript copyWith({
    String? episodeId,
    String? source,
    String? cuesJson,
    String? offsetSummary,
    int? updatedAt,
  }) => PodcastLocalTranscript(
    episodeId: episodeId ?? this.episodeId,
    source: source ?? this.source,
    cuesJson: cuesJson ?? this.cuesJson,
    offsetSummary: offsetSummary ?? this.offsetSummary,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PodcastLocalTranscript copyWithCompanion(
    PodcastLocalTranscriptsCompanion data,
  ) {
    return PodcastLocalTranscript(
      episodeId: data.episodeId.present ? data.episodeId.value : this.episodeId,
      source: data.source.present ? data.source.value : this.source,
      cuesJson: data.cuesJson.present ? data.cuesJson.value : this.cuesJson,
      offsetSummary: data.offsetSummary.present
          ? data.offsetSummary.value
          : this.offsetSummary,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PodcastLocalTranscript(')
          ..write('episodeId: $episodeId, ')
          ..write('source: $source, ')
          ..write('cuesJson: $cuesJson, ')
          ..write('offsetSummary: $offsetSummary, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(episodeId, source, cuesJson, offsetSummary, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PodcastLocalTranscript &&
          other.episodeId == this.episodeId &&
          other.source == this.source &&
          other.cuesJson == this.cuesJson &&
          other.offsetSummary == this.offsetSummary &&
          other.updatedAt == this.updatedAt);
}

class PodcastLocalTranscriptsCompanion
    extends UpdateCompanion<PodcastLocalTranscript> {
  final Value<String> episodeId;
  final Value<String> source;
  final Value<String> cuesJson;
  final Value<String> offsetSummary;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const PodcastLocalTranscriptsCompanion({
    this.episodeId = const Value.absent(),
    this.source = const Value.absent(),
    this.cuesJson = const Value.absent(),
    this.offsetSummary = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PodcastLocalTranscriptsCompanion.insert({
    required String episodeId,
    required String source,
    required String cuesJson,
    this.offsetSummary = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : episodeId = Value(episodeId),
       source = Value(source),
       cuesJson = Value(cuesJson),
       updatedAt = Value(updatedAt);
  static Insertable<PodcastLocalTranscript> custom({
    Expression<String>? episodeId,
    Expression<String>? source,
    Expression<String>? cuesJson,
    Expression<String>? offsetSummary,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (episodeId != null) 'episode_id': episodeId,
      if (source != null) 'source': source,
      if (cuesJson != null) 'cues_json': cuesJson,
      if (offsetSummary != null) 'offset_summary': offsetSummary,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PodcastLocalTranscriptsCompanion copyWith({
    Value<String>? episodeId,
    Value<String>? source,
    Value<String>? cuesJson,
    Value<String>? offsetSummary,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return PodcastLocalTranscriptsCompanion(
      episodeId: episodeId ?? this.episodeId,
      source: source ?? this.source,
      cuesJson: cuesJson ?? this.cuesJson,
      offsetSummary: offsetSummary ?? this.offsetSummary,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (episodeId.present) {
      map['episode_id'] = Variable<String>(episodeId.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (cuesJson.present) {
      map['cues_json'] = Variable<String>(cuesJson.value);
    }
    if (offsetSummary.present) {
      map['offset_summary'] = Variable<String>(offsetSummary.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PodcastLocalTranscriptsCompanion(')
          ..write('episodeId: $episodeId, ')
          ..write('source: $source, ')
          ..write('cuesJson: $cuesJson, ')
          ..write('offsetSummary: $offsetSummary, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingMutationsTable extends PendingMutations
    with TableInfo<$PendingMutationsTable, PendingMutation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingMutationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, type, payloadJson, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_mutations';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingMutation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PendingMutation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingMutation(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PendingMutationsTable createAlias(String alias) {
    return $PendingMutationsTable(attachedDatabase, alias);
  }
}

class PendingMutation extends DataClass implements Insertable<PendingMutation> {
  final int id;
  final String type;
  final String payloadJson;
  final int createdAt;
  const PendingMutation({
    required this.id,
    required this.type,
    required this.payloadJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['type'] = Variable<String>(type);
    map['payload_json'] = Variable<String>(payloadJson);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  PendingMutationsCompanion toCompanion(bool nullToAbsent) {
    return PendingMutationsCompanion(
      id: Value(id),
      type: Value(type),
      payloadJson: Value(payloadJson),
      createdAt: Value(createdAt),
    );
  }

  factory PendingMutation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingMutation(
      id: serializer.fromJson<int>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'type': serializer.toJson<String>(type),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  PendingMutation copyWith({
    int? id,
    String? type,
    String? payloadJson,
    int? createdAt,
  }) => PendingMutation(
    id: id ?? this.id,
    type: type ?? this.type,
    payloadJson: payloadJson ?? this.payloadJson,
    createdAt: createdAt ?? this.createdAt,
  );
  PendingMutation copyWithCompanion(PendingMutationsCompanion data) {
    return PendingMutation(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingMutation(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, type, payloadJson, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingMutation &&
          other.id == this.id &&
          other.type == this.type &&
          other.payloadJson == this.payloadJson &&
          other.createdAt == this.createdAt);
}

class PendingMutationsCompanion extends UpdateCompanion<PendingMutation> {
  final Value<int> id;
  final Value<String> type;
  final Value<String> payloadJson;
  final Value<int> createdAt;
  const PendingMutationsCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  PendingMutationsCompanion.insert({
    this.id = const Value.absent(),
    required String type,
    required String payloadJson,
    required int createdAt,
  }) : type = Value(type),
       payloadJson = Value(payloadJson),
       createdAt = Value(createdAt);
  static Insertable<PendingMutation> custom({
    Expression<int>? id,
    Expression<String>? type,
    Expression<String>? payloadJson,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  PendingMutationsCompanion copyWith({
    Value<int>? id,
    Value<String>? type,
    Value<String>? payloadJson,
    Value<int>? createdAt,
  }) {
    return PendingMutationsCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      payloadJson: payloadJson ?? this.payloadJson,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingMutationsCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $AlbumsTable albums = $AlbumsTable(this);
  late final $ArtistsTable artists = $ArtistsTable(this);
  late final $PlaylistsTable playlists = $PlaylistsTable(this);
  late final $TracksTable tracks = $TracksTable(this);
  late final $PodcastsTable podcasts = $PodcastsTable(this);
  late final $PodcastEpisodesTable podcastEpisodes = $PodcastEpisodesTable(
    this,
  );
  late final $ResumePositionsTable resumePositions = $ResumePositionsTable(
    this,
  );
  late final $BookmarksTable bookmarks = $BookmarksTable(this);
  late final $DownloadsTable downloads = $DownloadsTable(this);
  late final $EpisodeStatesTable episodeStates = $EpisodeStatesTable(this);
  late final $DislikedTracksTable dislikedTracks = $DislikedTracksTable(this);
  late final $FollowedArtistsTable followedArtists = $FollowedArtistsTable(
    this,
  );
  late final $PinnedItemsTableTable pinnedItemsTable = $PinnedItemsTableTable(
    this,
  );
  late final $PodcastAdSegmentsTable podcastAdSegments =
      $PodcastAdSegmentsTable(this);
  late final $PodcastAdExamplesTable podcastAdExamples =
      $PodcastAdExamplesTable(this);
  late final $PodcastAdFingerprintsTable podcastAdFingerprints =
      $PodcastAdFingerprintsTable(this);
  late final $PodcastShowPriorsTable podcastShowPriors =
      $PodcastShowPriorsTable(this);
  late final $PodcastLocalTranscriptsTable podcastLocalTranscripts =
      $PodcastLocalTranscriptsTable(this);
  late final $PendingMutationsTable pendingMutations = $PendingMutationsTable(
    this,
  );
  late final Index idxAlbumsKindTitle = Index(
    'idx_albums_kind_title',
    'CREATE INDEX idx_albums_kind_title ON albums (kind, title)',
  );
  late final Index idxTracksAlbum = Index(
    'idx_tracks_album',
    'CREATE INDEX idx_tracks_album ON tracks (album_id)',
  );
  late final Index idxTracksKindTitle = Index(
    'idx_tracks_kind_title',
    'CREATE INDEX idx_tracks_kind_title ON tracks (kind, title)',
  );
  late final Index idxPodEpFeedPub = Index(
    'idx_pod_ep_feed_pub',
    'CREATE INDEX idx_pod_ep_feed_pub ON podcast_episodes (feed_url, published_at_ms)',
  );
  late final Index idxResumePositionsUpdated = Index(
    'idx_resume_positions_updated',
    'CREATE INDEX idx_resume_positions_updated ON resume_positions (updated_at)',
  );
  late final Index idxBookmarksTrack = Index(
    'idx_bookmarks_track',
    'CREATE INDEX idx_bookmarks_track ON bookmarks (track_id)',
  );
  late final Index idxDownloadsDownloadedAt = Index(
    'idx_downloads_downloaded_at',
    'CREATE INDEX idx_downloads_downloaded_at ON downloads (downloaded_at)',
  );
  late final Index idxDownloadsKind = Index(
    'idx_downloads_kind',
    'CREATE INDEX idx_downloads_kind ON downloads (kind)',
  );
  late final Index idxEpisodeStatesInbox = Index(
    'idx_episode_states_inbox',
    'CREATE INDEX idx_episode_states_inbox ON episode_states (inbox_state)',
  );
  late final Index idxAdSegmentsEpisode = Index(
    'idx_ad_segments_episode',
    'CREATE INDEX idx_ad_segments_episode ON podcast_ad_segments (episode_id)',
  );
  late final Index idxAdExamplesFeed = Index(
    'idx_ad_examples_feed',
    'CREATE INDEX idx_ad_examples_feed ON podcast_ad_examples (feed_url)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    albums,
    artists,
    playlists,
    tracks,
    podcasts,
    podcastEpisodes,
    resumePositions,
    bookmarks,
    downloads,
    episodeStates,
    dislikedTracks,
    followedArtists,
    pinnedItemsTable,
    podcastAdSegments,
    podcastAdExamples,
    podcastAdFingerprints,
    podcastShowPriors,
    podcastLocalTranscripts,
    pendingMutations,
    idxAlbumsKindTitle,
    idxTracksAlbum,
    idxTracksKindTitle,
    idxPodEpFeedPub,
    idxResumePositionsUpdated,
    idxBookmarksTrack,
    idxDownloadsDownloadedAt,
    idxDownloadsKind,
    idxEpisodeStatesInbox,
    idxAdSegmentsEpisode,
    idxAdExamplesFeed,
  ];
}

typedef $$AlbumsTableCreateCompanionBuilder = AlbumsCompanion Function({
  required String id,
  Value<String> serverId,
  required String title,
  required String artist,
  Value<String?> artistId,
  Value<String?> artworkUrl,
  Value<int?> year,
  required String kind,
  Value<String> source,
  Value<int?> trackCount,
  Value<int> durationMs,
  Value<int> resumeMs,
  Value<int> syncGeneration,
  Value<int> updatedAt,
  Value<int> rowid,
});
typedef $$AlbumsTableUpdateCompanionBuilder = AlbumsCompanion Function({
  Value<String> id,
  Value<String> serverId,
  Value<String> title,
  Value<String> artist,
  Value<String?> artistId,
  Value<String?> artworkUrl,
  Value<int?> year,
  Value<String> kind,
  Value<String> source,
  Value<int?> trackCount,
  Value<int> durationMs,
  Value<int> resumeMs,
  Value<int> syncGeneration,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$AlbumsTableFilterComposer
    extends Composer<_$AppDatabase, $AlbumsTable> {
  $$AlbumsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resumeMs => $composableBuilder(
    column: $table.resumeMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AlbumsTableOrderingComposer
    extends Composer<_$AppDatabase, $AlbumsTable> {
  $$AlbumsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resumeMs => $composableBuilder(
    column: $table.resumeMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AlbumsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AlbumsTable> {
  $$AlbumsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get resumeMs =>
      $composableBuilder(column: $table.resumeMs, builder: (column) => column);

  GeneratedColumn<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AlbumsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AlbumsTable,
          Album,
          $$AlbumsTableFilterComposer,
          $$AlbumsTableOrderingComposer,
          $$AlbumsTableAnnotationComposer,
          $$AlbumsTableCreateCompanionBuilder,
          $$AlbumsTableUpdateCompanionBuilder,
          (Album, BaseReferences<_$AppDatabase, $AlbumsTable, Album>),
          Album,
          PrefetchHooks Function()
        > {
  $$AlbumsTableTableManager(_$AppDatabase db, $AlbumsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AlbumsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AlbumsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AlbumsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> artist = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int?> trackCount = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> resumeMs = const Value.absent(),
                Value<int> syncGeneration = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumsCompanion(
                id: id,
                serverId: serverId,
                title: title,
                artist: artist,
                artistId: artistId,
                artworkUrl: artworkUrl,
                year: year,
                kind: kind,
                source: source,
                trackCount: trackCount,
                durationMs: durationMs,
                resumeMs: resumeMs,
                syncGeneration: syncGeneration,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> serverId = const Value.absent(),
                required String title,
                required String artist,
                Value<String?> artistId = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<int?> year = const Value.absent(),
                required String kind,
                Value<String> source = const Value.absent(),
                Value<int?> trackCount = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> resumeMs = const Value.absent(),
                Value<int> syncGeneration = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumsCompanion.insert(
                id: id,
                serverId: serverId,
                title: title,
                artist: artist,
                artistId: artistId,
                artworkUrl: artworkUrl,
                year: year,
                kind: kind,
                source: source,
                trackCount: trackCount,
                durationMs: durationMs,
                resumeMs: resumeMs,
                syncGeneration: syncGeneration,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AlbumsTable, Album>(table),
                  BaseReferences<_$AppDatabase, $AlbumsTable, Album>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AlbumsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AlbumsTable,
      Album,
      $$AlbumsTableFilterComposer,
      $$AlbumsTableOrderingComposer,
      $$AlbumsTableAnnotationComposer,
      $$AlbumsTableCreateCompanionBuilder,
      $$AlbumsTableUpdateCompanionBuilder,
      (Album, BaseReferences<_$AppDatabase, $AlbumsTable, Album>),
      Album,
      PrefetchHooks Function()
    >;
typedef $$ArtistsTableCreateCompanionBuilder = ArtistsCompanion Function({
  required String id,
  Value<String> serverId,
  required String name,
  Value<String?> artworkUrl,
  Value<String> source,
  Value<int?> albumCount,
  Value<int> syncGeneration,
  Value<int> updatedAt,
  Value<int> rowid,
});
typedef $$ArtistsTableUpdateCompanionBuilder = ArtistsCompanion Function({
  Value<String> id,
  Value<String> serverId,
  Value<String> name,
  Value<String?> artworkUrl,
  Value<String> source,
  Value<int?> albumCount,
  Value<int> syncGeneration,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$ArtistsTableFilterComposer
    extends Composer<_$AppDatabase, $ArtistsTable> {
  $$ArtistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ArtistsTableOrderingComposer
    extends Composer<_$AppDatabase, $ArtistsTable> {
  $$ArtistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ArtistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ArtistsTable> {
  $$ArtistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ArtistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ArtistsTable,
          Artist,
          $$ArtistsTableFilterComposer,
          $$ArtistsTableOrderingComposer,
          $$ArtistsTableAnnotationComposer,
          $$ArtistsTableCreateCompanionBuilder,
          $$ArtistsTableUpdateCompanionBuilder,
          (Artist, BaseReferences<_$AppDatabase, $ArtistsTable, Artist>),
          Artist,
          PrefetchHooks Function()
        > {
  $$ArtistsTableTableManager(_$AppDatabase db, $ArtistsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ArtistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ArtistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ArtistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int?> albumCount = const Value.absent(),
                Value<int> syncGeneration = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ArtistsCompanion(
                id: id,
                serverId: serverId,
                name: name,
                artworkUrl: artworkUrl,
                source: source,
                albumCount: albumCount,
                syncGeneration: syncGeneration,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> serverId = const Value.absent(),
                required String name,
                Value<String?> artworkUrl = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int?> albumCount = const Value.absent(),
                Value<int> syncGeneration = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ArtistsCompanion.insert(
                id: id,
                serverId: serverId,
                name: name,
                artworkUrl: artworkUrl,
                source: source,
                albumCount: albumCount,
                syncGeneration: syncGeneration,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ArtistsTable, Artist>(table),
                  BaseReferences<_$AppDatabase, $ArtistsTable, Artist>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ArtistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ArtistsTable,
      Artist,
      $$ArtistsTableFilterComposer,
      $$ArtistsTableOrderingComposer,
      $$ArtistsTableAnnotationComposer,
      $$ArtistsTableCreateCompanionBuilder,
      $$ArtistsTableUpdateCompanionBuilder,
      (Artist, BaseReferences<_$AppDatabase, $ArtistsTable, Artist>),
      Artist,
      PrefetchHooks Function()
    >;
typedef $$PlaylistsTableCreateCompanionBuilder = PlaylistsCompanion Function({
  required String id,
  Value<String> serverId,
  required String name,
  Value<String?> artworkUrl,
  Value<int?> trackCount,
  Value<int> durationMs,
  Value<int> syncGeneration,
  Value<int> updatedAt,
  Value<int> rowid,
});
typedef $$PlaylistsTableUpdateCompanionBuilder = PlaylistsCompanion Function({
  Value<String> id,
  Value<String> serverId,
  Value<String> name,
  Value<String?> artworkUrl,
  Value<int?> trackCount,
  Value<int> durationMs,
  Value<int> syncGeneration,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$PlaylistsTableFilterComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlaylistsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaylistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PlaylistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaylistsTable,
          Playlist,
          $$PlaylistsTableFilterComposer,
          $$PlaylistsTableOrderingComposer,
          $$PlaylistsTableAnnotationComposer,
          $$PlaylistsTableCreateCompanionBuilder,
          $$PlaylistsTableUpdateCompanionBuilder,
          (Playlist, BaseReferences<_$AppDatabase, $PlaylistsTable, Playlist>),
          Playlist,
          PrefetchHooks Function()
        > {
  $$PlaylistsTableTableManager(_$AppDatabase db, $PlaylistsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<int?> trackCount = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> syncGeneration = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistsCompanion(
                id: id,
                serverId: serverId,
                name: name,
                artworkUrl: artworkUrl,
                trackCount: trackCount,
                durationMs: durationMs,
                syncGeneration: syncGeneration,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> serverId = const Value.absent(),
                required String name,
                Value<String?> artworkUrl = const Value.absent(),
                Value<int?> trackCount = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> syncGeneration = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistsCompanion.insert(
                id: id,
                serverId: serverId,
                name: name,
                artworkUrl: artworkUrl,
                trackCount: trackCount,
                durationMs: durationMs,
                syncGeneration: syncGeneration,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaylistsTable, Playlist>(table),
                  BaseReferences<_$AppDatabase, $PlaylistsTable, Playlist>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlaylistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaylistsTable,
      Playlist,
      $$PlaylistsTableFilterComposer,
      $$PlaylistsTableOrderingComposer,
      $$PlaylistsTableAnnotationComposer,
      $$PlaylistsTableCreateCompanionBuilder,
      $$PlaylistsTableUpdateCompanionBuilder,
      (Playlist, BaseReferences<_$AppDatabase, $PlaylistsTable, Playlist>),
      Playlist,
      PrefetchHooks Function()
    >;
typedef $$TracksTableCreateCompanionBuilder = TracksCompanion Function({
  required String id,
  Value<String> serverId,
  required String title,
  required String artist,
  Value<String?> album,
  Value<String?> albumId,
  Value<String?> artistId,
  Value<String> source,
  Value<String?> externalUrl,
  Value<String?> artworkUrl,
  Value<int> durationMs,
  Value<int> resumeMs,
  required String kind,
  Value<bool> isFavorite,
  Value<int?> trackNumber,
  Value<double?> normalizationGain,
  Value<int> syncGeneration,
  Value<int> updatedAt,
  Value<int> rowid,
});
typedef $$TracksTableUpdateCompanionBuilder = TracksCompanion Function({
  Value<String> id,
  Value<String> serverId,
  Value<String> title,
  Value<String> artist,
  Value<String?> album,
  Value<String?> albumId,
  Value<String?> artistId,
  Value<String> source,
  Value<String?> externalUrl,
  Value<String?> artworkUrl,
  Value<int> durationMs,
  Value<int> resumeMs,
  Value<String> kind,
  Value<bool> isFavorite,
  Value<int?> trackNumber,
  Value<double?> normalizationGain,
  Value<int> syncGeneration,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$TracksTableFilterComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalUrl => $composableBuilder(
    column: $table.externalUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resumeMs => $composableBuilder(
    column: $table.resumeMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get normalizationGain => $composableBuilder(
    column: $table.normalizationGain,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TracksTableOrderingComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalUrl => $composableBuilder(
    column: $table.externalUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resumeMs => $composableBuilder(
    column: $table.resumeMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get normalizationGain => $composableBuilder(
    column: $table.normalizationGain,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TracksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get album =>
      $composableBuilder(column: $table.album, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get externalUrl => $composableBuilder(
    column: $table.externalUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get resumeMs =>
      $composableBuilder(column: $table.resumeMs, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => column,
  );

  GeneratedColumn<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => column,
  );

  GeneratedColumn<double> get normalizationGain => $composableBuilder(
    column: $table.normalizationGain,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncGeneration => $composableBuilder(
    column: $table.syncGeneration,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$TracksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TracksTable,
          Track,
          $$TracksTableFilterComposer,
          $$TracksTableOrderingComposer,
          $$TracksTableAnnotationComposer,
          $$TracksTableCreateCompanionBuilder,
          $$TracksTableUpdateCompanionBuilder,
          (Track, BaseReferences<_$AppDatabase, $TracksTable, Track>),
          Track,
          PrefetchHooks Function()
        > {
  $$TracksTableTableManager(_$AppDatabase db, $TracksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> artist = const Value.absent(),
                Value<String?> album = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> externalUrl = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> resumeMs = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<int?> trackNumber = const Value.absent(),
                Value<double?> normalizationGain = const Value.absent(),
                Value<int> syncGeneration = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TracksCompanion(
                id: id,
                serverId: serverId,
                title: title,
                artist: artist,
                album: album,
                albumId: albumId,
                artistId: artistId,
                source: source,
                externalUrl: externalUrl,
                artworkUrl: artworkUrl,
                durationMs: durationMs,
                resumeMs: resumeMs,
                kind: kind,
                isFavorite: isFavorite,
                trackNumber: trackNumber,
                normalizationGain: normalizationGain,
                syncGeneration: syncGeneration,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> serverId = const Value.absent(),
                required String title,
                required String artist,
                Value<String?> album = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> externalUrl = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> resumeMs = const Value.absent(),
                required String kind,
                Value<bool> isFavorite = const Value.absent(),
                Value<int?> trackNumber = const Value.absent(),
                Value<double?> normalizationGain = const Value.absent(),
                Value<int> syncGeneration = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TracksCompanion.insert(
                id: id,
                serverId: serverId,
                title: title,
                artist: artist,
                album: album,
                albumId: albumId,
                artistId: artistId,
                source: source,
                externalUrl: externalUrl,
                artworkUrl: artworkUrl,
                durationMs: durationMs,
                resumeMs: resumeMs,
                kind: kind,
                isFavorite: isFavorite,
                trackNumber: trackNumber,
                normalizationGain: normalizationGain,
                syncGeneration: syncGeneration,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TracksTable, Track>(table),
                  BaseReferences<_$AppDatabase, $TracksTable, Track>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TracksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TracksTable,
      Track,
      $$TracksTableFilterComposer,
      $$TracksTableOrderingComposer,
      $$TracksTableAnnotationComposer,
      $$TracksTableCreateCompanionBuilder,
      $$TracksTableUpdateCompanionBuilder,
      (Track, BaseReferences<_$AppDatabase, $TracksTable, Track>),
      Track,
      PrefetchHooks Function()
    >;
typedef $$PodcastsTableCreateCompanionBuilder = PodcastsCompanion Function({
  required String feedUrl,
  required String title,
  required String author,
  Value<String?> artworkUrl,
  Value<String?> description,
  Value<bool> autoDownload,
  Value<bool> autoAddToInbox,
  Value<double> defaultSpeed,
  Value<String?> etag,
  Value<String?> lastModified,
  Value<int> lastRefreshedAt,
  Value<int> updatedAt,
  Value<int> rowid,
});
typedef $$PodcastsTableUpdateCompanionBuilder = PodcastsCompanion Function({
  Value<String> feedUrl,
  Value<String> title,
  Value<String> author,
  Value<String?> artworkUrl,
  Value<String?> description,
  Value<bool> autoDownload,
  Value<bool> autoAddToInbox,
  Value<double> defaultSpeed,
  Value<String?> etag,
  Value<String?> lastModified,
  Value<int> lastRefreshedAt,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$PodcastsTableFilterComposer
    extends Composer<_$AppDatabase, $PodcastsTable> {
  $$PodcastsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoDownload => $composableBuilder(
    column: $table.autoDownload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoAddToInbox => $composableBuilder(
    column: $table.autoAddToInbox,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get defaultSpeed => $composableBuilder(
    column: $table.defaultSpeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get etag => $composableBuilder(
    column: $table.etag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastRefreshedAt => $composableBuilder(
    column: $table.lastRefreshedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PodcastsTableOrderingComposer
    extends Composer<_$AppDatabase, $PodcastsTable> {
  $$PodcastsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoDownload => $composableBuilder(
    column: $table.autoDownload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoAddToInbox => $composableBuilder(
    column: $table.autoAddToInbox,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get defaultSpeed => $composableBuilder(
    column: $table.defaultSpeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get etag => $composableBuilder(
    column: $table.etag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastRefreshedAt => $composableBuilder(
    column: $table.lastRefreshedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PodcastsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PodcastsTable> {
  $$PodcastsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get feedUrl =>
      $composableBuilder(column: $table.feedUrl, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get autoDownload => $composableBuilder(
    column: $table.autoDownload,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get autoAddToInbox => $composableBuilder(
    column: $table.autoAddToInbox,
    builder: (column) => column,
  );

  GeneratedColumn<double> get defaultSpeed => $composableBuilder(
    column: $table.defaultSpeed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get etag =>
      $composableBuilder(column: $table.etag, builder: (column) => column);

  GeneratedColumn<String> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastRefreshedAt => $composableBuilder(
    column: $table.lastRefreshedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PodcastsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PodcastsTable,
          Podcast,
          $$PodcastsTableFilterComposer,
          $$PodcastsTableOrderingComposer,
          $$PodcastsTableAnnotationComposer,
          $$PodcastsTableCreateCompanionBuilder,
          $$PodcastsTableUpdateCompanionBuilder,
          (Podcast, BaseReferences<_$AppDatabase, $PodcastsTable, Podcast>),
          Podcast,
          PrefetchHooks Function()
        > {
  $$PodcastsTableTableManager(_$AppDatabase db, $PodcastsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PodcastsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PodcastsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PodcastsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> feedUrl = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<bool> autoDownload = const Value.absent(),
                Value<bool> autoAddToInbox = const Value.absent(),
                Value<double> defaultSpeed = const Value.absent(),
                Value<String?> etag = const Value.absent(),
                Value<String?> lastModified = const Value.absent(),
                Value<int> lastRefreshedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastsCompanion(
                feedUrl: feedUrl,
                title: title,
                author: author,
                artworkUrl: artworkUrl,
                description: description,
                autoDownload: autoDownload,
                autoAddToInbox: autoAddToInbox,
                defaultSpeed: defaultSpeed,
                etag: etag,
                lastModified: lastModified,
                lastRefreshedAt: lastRefreshedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String feedUrl,
                required String title,
                required String author,
                Value<String?> artworkUrl = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<bool> autoDownload = const Value.absent(),
                Value<bool> autoAddToInbox = const Value.absent(),
                Value<double> defaultSpeed = const Value.absent(),
                Value<String?> etag = const Value.absent(),
                Value<String?> lastModified = const Value.absent(),
                Value<int> lastRefreshedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastsCompanion.insert(
                feedUrl: feedUrl,
                title: title,
                author: author,
                artworkUrl: artworkUrl,
                description: description,
                autoDownload: autoDownload,
                autoAddToInbox: autoAddToInbox,
                defaultSpeed: defaultSpeed,
                etag: etag,
                lastModified: lastModified,
                lastRefreshedAt: lastRefreshedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PodcastsTable, Podcast>(table),
                  BaseReferences<_$AppDatabase, $PodcastsTable, Podcast>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PodcastsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PodcastsTable,
      Podcast,
      $$PodcastsTableFilterComposer,
      $$PodcastsTableOrderingComposer,
      $$PodcastsTableAnnotationComposer,
      $$PodcastsTableCreateCompanionBuilder,
      $$PodcastsTableUpdateCompanionBuilder,
      (Podcast, BaseReferences<_$AppDatabase, $PodcastsTable, Podcast>),
      Podcast,
      PrefetchHooks Function()
    >;
typedef $$PodcastEpisodesTableCreateCompanionBuilder =
    PodcastEpisodesCompanion Function({
      required String id,
      required String feedUrl,
      required String title,
      required String artist,
      Value<String?> album,
      Value<String?> artworkUrl,
      Value<String?> externalUrl,
      Value<int> durationMs,
      Value<String?> description,
      Value<int?> publishedAtMs,
      Value<int> updatedAt,
      Value<int> rowid,
    });
typedef $$PodcastEpisodesTableUpdateCompanionBuilder =
    PodcastEpisodesCompanion Function({
      Value<String> id,
      Value<String> feedUrl,
      Value<String> title,
      Value<String> artist,
      Value<String?> album,
      Value<String?> artworkUrl,
      Value<String?> externalUrl,
      Value<int> durationMs,
      Value<String?> description,
      Value<int?> publishedAtMs,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$PodcastEpisodesTableFilterComposer
    extends Composer<_$AppDatabase, $PodcastEpisodesTable> {
  $$PodcastEpisodesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalUrl => $composableBuilder(
    column: $table.externalUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get publishedAtMs => $composableBuilder(
    column: $table.publishedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PodcastEpisodesTableOrderingComposer
    extends Composer<_$AppDatabase, $PodcastEpisodesTable> {
  $$PodcastEpisodesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalUrl => $composableBuilder(
    column: $table.externalUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get publishedAtMs => $composableBuilder(
    column: $table.publishedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PodcastEpisodesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PodcastEpisodesTable> {
  $$PodcastEpisodesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get feedUrl =>
      $composableBuilder(column: $table.feedUrl, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get album =>
      $composableBuilder(column: $table.album, builder: (column) => column);

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get externalUrl => $composableBuilder(
    column: $table.externalUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<int> get publishedAtMs => $composableBuilder(
    column: $table.publishedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PodcastEpisodesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PodcastEpisodesTable,
          PodcastEpisode,
          $$PodcastEpisodesTableFilterComposer,
          $$PodcastEpisodesTableOrderingComposer,
          $$PodcastEpisodesTableAnnotationComposer,
          $$PodcastEpisodesTableCreateCompanionBuilder,
          $$PodcastEpisodesTableUpdateCompanionBuilder,
          (
            PodcastEpisode,
            BaseReferences<
              _$AppDatabase,
              $PodcastEpisodesTable,
              PodcastEpisode
            >,
          ),
          PodcastEpisode,
          PrefetchHooks Function()
        > {
  $$PodcastEpisodesTableTableManager(
    _$AppDatabase db,
    $PodcastEpisodesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PodcastEpisodesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PodcastEpisodesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PodcastEpisodesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> feedUrl = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> artist = const Value.absent(),
                Value<String?> album = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<String?> externalUrl = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int?> publishedAtMs = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastEpisodesCompanion(
                id: id,
                feedUrl: feedUrl,
                title: title,
                artist: artist,
                album: album,
                artworkUrl: artworkUrl,
                externalUrl: externalUrl,
                durationMs: durationMs,
                description: description,
                publishedAtMs: publishedAtMs,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String feedUrl,
                required String title,
                required String artist,
                Value<String?> album = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<String?> externalUrl = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int?> publishedAtMs = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastEpisodesCompanion.insert(
                id: id,
                feedUrl: feedUrl,
                title: title,
                artist: artist,
                album: album,
                artworkUrl: artworkUrl,
                externalUrl: externalUrl,
                durationMs: durationMs,
                description: description,
                publishedAtMs: publishedAtMs,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PodcastEpisodesTable, PodcastEpisode>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PodcastEpisodesTable,
                    PodcastEpisode
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PodcastEpisodesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PodcastEpisodesTable,
      PodcastEpisode,
      $$PodcastEpisodesTableFilterComposer,
      $$PodcastEpisodesTableOrderingComposer,
      $$PodcastEpisodesTableAnnotationComposer,
      $$PodcastEpisodesTableCreateCompanionBuilder,
      $$PodcastEpisodesTableUpdateCompanionBuilder,
      (
        PodcastEpisode,
        BaseReferences<_$AppDatabase, $PodcastEpisodesTable, PodcastEpisode>,
      ),
      PodcastEpisode,
      PrefetchHooks Function()
    >;
typedef $$ResumePositionsTableCreateCompanionBuilder =
    ResumePositionsCompanion Function({
      required String trackId,
      Value<String> serverId,
      required int positionMs,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ResumePositionsTableUpdateCompanionBuilder =
    ResumePositionsCompanion Function({
      Value<String> trackId,
      Value<String> serverId,
      Value<int> positionMs,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ResumePositionsTableFilterComposer
    extends Composer<_$AppDatabase, $ResumePositionsTable> {
  $$ResumePositionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ResumePositionsTableOrderingComposer
    extends Composer<_$AppDatabase, $ResumePositionsTable> {
  $$ResumePositionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ResumePositionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ResumePositionsTable> {
  $$ResumePositionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ResumePositionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ResumePositionsTable,
          ResumePosition,
          $$ResumePositionsTableFilterComposer,
          $$ResumePositionsTableOrderingComposer,
          $$ResumePositionsTableAnnotationComposer,
          $$ResumePositionsTableCreateCompanionBuilder,
          $$ResumePositionsTableUpdateCompanionBuilder,
          (
            ResumePosition,
            BaseReferences<
              _$AppDatabase,
              $ResumePositionsTable,
              ResumePosition
            >,
          ),
          ResumePosition,
          PrefetchHooks Function()
        > {
  $$ResumePositionsTableTableManager(
    _$AppDatabase db,
    $ResumePositionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ResumePositionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ResumePositionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ResumePositionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ResumePositionsCompanion(
                trackId: trackId,
                serverId: serverId,
                positionMs: positionMs,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                Value<String> serverId = const Value.absent(),
                required int positionMs,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ResumePositionsCompanion.insert(
                trackId: trackId,
                serverId: serverId,
                positionMs: positionMs,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ResumePositionsTable, ResumePosition>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ResumePositionsTable,
                    ResumePosition
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ResumePositionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ResumePositionsTable,
      ResumePosition,
      $$ResumePositionsTableFilterComposer,
      $$ResumePositionsTableOrderingComposer,
      $$ResumePositionsTableAnnotationComposer,
      $$ResumePositionsTableCreateCompanionBuilder,
      $$ResumePositionsTableUpdateCompanionBuilder,
      (
        ResumePosition,
        BaseReferences<_$AppDatabase, $ResumePositionsTable, ResumePosition>,
      ),
      ResumePosition,
      PrefetchHooks Function()
    >;
typedef $$BookmarksTableCreateCompanionBuilder = BookmarksCompanion Function({
  required String id,
  required String trackId,
  Value<String> serverId,
  required int positionMs,
  required String note,
  required int createdAt,
  Value<int> rowid,
});
typedef $$BookmarksTableUpdateCompanionBuilder = BookmarksCompanion Function({
  Value<String> id,
  Value<String> trackId,
  Value<String> serverId,
  Value<int> positionMs,
  Value<String> note,
  Value<int> createdAt,
  Value<int> rowid,
});

class $$BookmarksTableFilterComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookmarksTableOrderingComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookmarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$BookmarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookmarksTable,
          Bookmark,
          $$BookmarksTableFilterComposer,
          $$BookmarksTableOrderingComposer,
          $$BookmarksTableAnnotationComposer,
          $$BookmarksTableCreateCompanionBuilder,
          $$BookmarksTableUpdateCompanionBuilder,
          (Bookmark, BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>),
          Bookmark,
          PrefetchHooks Function()
        > {
  $$BookmarksTableTableManager(_$AppDatabase db, $BookmarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookmarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookmarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookmarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookmarksCompanion(
                id: id,
                trackId: trackId,
                serverId: serverId,
                positionMs: positionMs,
                note: note,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String trackId,
                Value<String> serverId = const Value.absent(),
                required int positionMs,
                required String note,
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => BookmarksCompanion.insert(
                id: id,
                trackId: trackId,
                serverId: serverId,
                positionMs: positionMs,
                note: note,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookmarksTable, Bookmark>(table),
                  BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookmarksTable,
      Bookmark,
      $$BookmarksTableFilterComposer,
      $$BookmarksTableOrderingComposer,
      $$BookmarksTableAnnotationComposer,
      $$BookmarksTableCreateCompanionBuilder,
      $$BookmarksTableUpdateCompanionBuilder,
      (Bookmark, BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>),
      Bookmark,
      PrefetchHooks Function()
    >;
typedef $$DownloadsTableCreateCompanionBuilder = DownloadsCompanion Function({
  required String trackId,
  Value<String> serverId,
  required String title,
  required String artist,
  Value<String?> album,
  Value<String?> albumId,
  Value<String?> artistId,
  Value<String?> artworkUrl,
  required String relativePath,
  required int sizeBytes,
  required String kind,
  Value<int> durationMs,
  Value<bool> isSmart,
  required int downloadedAt,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$DownloadsTableUpdateCompanionBuilder = DownloadsCompanion Function({
  Value<String> trackId,
  Value<String> serverId,
  Value<String> title,
  Value<String> artist,
  Value<String?> album,
  Value<String?> albumId,
  Value<String?> artistId,
  Value<String?> artworkUrl,
  Value<String> relativePath,
  Value<int> sizeBytes,
  Value<String> kind,
  Value<int> durationMs,
  Value<bool> isSmart,
  Value<int> downloadedAt,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$DownloadsTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get relativePath => $composableBuilder(
    column: $table.relativePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSmart => $composableBuilder(
    column: $table.isSmart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DownloadsTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get relativePath => $composableBuilder(
    column: $table.relativePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSmart => $composableBuilder(
    column: $table.isSmart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DownloadsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get album =>
      $composableBuilder(column: $table.album, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get relativePath => $composableBuilder(
    column: $table.relativePath,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSmart =>
      $composableBuilder(column: $table.isSmart, builder: (column) => column);

  GeneratedColumn<int> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DownloadsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadsTable,
          Download,
          $$DownloadsTableFilterComposer,
          $$DownloadsTableOrderingComposer,
          $$DownloadsTableAnnotationComposer,
          $$DownloadsTableCreateCompanionBuilder,
          $$DownloadsTableUpdateCompanionBuilder,
          (Download, BaseReferences<_$AppDatabase, $DownloadsTable, Download>),
          Download,
          PrefetchHooks Function()
        > {
  $$DownloadsTableTableManager(_$AppDatabase db, $DownloadsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> artist = const Value.absent(),
                Value<String?> album = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<String> relativePath = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<bool> isSmart = const Value.absent(),
                Value<int> downloadedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion(
                trackId: trackId,
                serverId: serverId,
                title: title,
                artist: artist,
                album: album,
                albumId: albumId,
                artistId: artistId,
                artworkUrl: artworkUrl,
                relativePath: relativePath,
                sizeBytes: sizeBytes,
                kind: kind,
                durationMs: durationMs,
                isSmart: isSmart,
                downloadedAt: downloadedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                Value<String> serverId = const Value.absent(),
                required String title,
                required String artist,
                Value<String?> album = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                required String relativePath,
                required int sizeBytes,
                required String kind,
                Value<int> durationMs = const Value.absent(),
                Value<bool> isSmart = const Value.absent(),
                required int downloadedAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion.insert(
                trackId: trackId,
                serverId: serverId,
                title: title,
                artist: artist,
                album: album,
                albumId: albumId,
                artistId: artistId,
                artworkUrl: artworkUrl,
                relativePath: relativePath,
                sizeBytes: sizeBytes,
                kind: kind,
                durationMs: durationMs,
                isSmart: isSmart,
                downloadedAt: downloadedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadsTable, Download>(table),
                  BaseReferences<_$AppDatabase, $DownloadsTable, Download>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DownloadsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadsTable,
      Download,
      $$DownloadsTableFilterComposer,
      $$DownloadsTableOrderingComposer,
      $$DownloadsTableAnnotationComposer,
      $$DownloadsTableCreateCompanionBuilder,
      $$DownloadsTableUpdateCompanionBuilder,
      (Download, BaseReferences<_$AppDatabase, $DownloadsTable, Download>),
      Download,
      PrefetchHooks Function()
    >;
typedef $$EpisodeStatesTableCreateCompanionBuilder =
    EpisodeStatesCompanion Function({
      required String episodeId,
      Value<bool> played,
      Value<int> inboxState,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$EpisodeStatesTableUpdateCompanionBuilder =
    EpisodeStatesCompanion Function({
      Value<String> episodeId,
      Value<bool> played,
      Value<int> inboxState,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$EpisodeStatesTableFilterComposer
    extends Composer<_$AppDatabase, $EpisodeStatesTable> {
  $$EpisodeStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get played => $composableBuilder(
    column: $table.played,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get inboxState => $composableBuilder(
    column: $table.inboxState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EpisodeStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $EpisodeStatesTable> {
  $$EpisodeStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get played => $composableBuilder(
    column: $table.played,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get inboxState => $composableBuilder(
    column: $table.inboxState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EpisodeStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $EpisodeStatesTable> {
  $$EpisodeStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get episodeId =>
      $composableBuilder(column: $table.episodeId, builder: (column) => column);

  GeneratedColumn<bool> get played =>
      $composableBuilder(column: $table.played, builder: (column) => column);

  GeneratedColumn<int> get inboxState => $composableBuilder(
    column: $table.inboxState,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$EpisodeStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EpisodeStatesTable,
          EpisodeState,
          $$EpisodeStatesTableFilterComposer,
          $$EpisodeStatesTableOrderingComposer,
          $$EpisodeStatesTableAnnotationComposer,
          $$EpisodeStatesTableCreateCompanionBuilder,
          $$EpisodeStatesTableUpdateCompanionBuilder,
          (
            EpisodeState,
            BaseReferences<_$AppDatabase, $EpisodeStatesTable, EpisodeState>,
          ),
          EpisodeState,
          PrefetchHooks Function()
        > {
  $$EpisodeStatesTableTableManager(_$AppDatabase db, $EpisodeStatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EpisodeStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EpisodeStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EpisodeStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> episodeId = const Value.absent(),
                Value<bool> played = const Value.absent(),
                Value<int> inboxState = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EpisodeStatesCompanion(
                episodeId: episodeId,
                played: played,
                inboxState: inboxState,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String episodeId,
                Value<bool> played = const Value.absent(),
                Value<int> inboxState = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => EpisodeStatesCompanion.insert(
                episodeId: episodeId,
                played: played,
                inboxState: inboxState,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EpisodeStatesTable, EpisodeState>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EpisodeStatesTable,
                    EpisodeState
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EpisodeStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EpisodeStatesTable,
      EpisodeState,
      $$EpisodeStatesTableFilterComposer,
      $$EpisodeStatesTableOrderingComposer,
      $$EpisodeStatesTableAnnotationComposer,
      $$EpisodeStatesTableCreateCompanionBuilder,
      $$EpisodeStatesTableUpdateCompanionBuilder,
      (
        EpisodeState,
        BaseReferences<_$AppDatabase, $EpisodeStatesTable, EpisodeState>,
      ),
      EpisodeState,
      PrefetchHooks Function()
    >;
typedef $$DislikedTracksTableCreateCompanionBuilder =
    DislikedTracksCompanion Function({
      required String trackId,
      Value<bool> deleted,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$DislikedTracksTableUpdateCompanionBuilder =
    DislikedTracksCompanion Function({
      Value<String> trackId,
      Value<bool> deleted,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$DislikedTracksTableFilterComposer
    extends Composer<_$AppDatabase, $DislikedTracksTable> {
  $$DislikedTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DislikedTracksTableOrderingComposer
    extends Composer<_$AppDatabase, $DislikedTracksTable> {
  $$DislikedTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DislikedTracksTableAnnotationComposer
    extends Composer<_$AppDatabase, $DislikedTracksTable> {
  $$DislikedTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DislikedTracksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DislikedTracksTable,
          DislikedTrack,
          $$DislikedTracksTableFilterComposer,
          $$DislikedTracksTableOrderingComposer,
          $$DislikedTracksTableAnnotationComposer,
          $$DislikedTracksTableCreateCompanionBuilder,
          $$DislikedTracksTableUpdateCompanionBuilder,
          (
            DislikedTrack,
            BaseReferences<_$AppDatabase, $DislikedTracksTable, DislikedTrack>,
          ),
          DislikedTrack,
          PrefetchHooks Function()
        > {
  $$DislikedTracksTableTableManager(
    _$AppDatabase db,
    $DislikedTracksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DislikedTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DislikedTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DislikedTracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DislikedTracksCompanion(
                trackId: trackId,
                deleted: deleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                Value<bool> deleted = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DislikedTracksCompanion.insert(
                trackId: trackId,
                deleted: deleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DislikedTracksTable, DislikedTrack>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DislikedTracksTable,
                    DislikedTrack
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DislikedTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DislikedTracksTable,
      DislikedTrack,
      $$DislikedTracksTableFilterComposer,
      $$DislikedTracksTableOrderingComposer,
      $$DislikedTracksTableAnnotationComposer,
      $$DislikedTracksTableCreateCompanionBuilder,
      $$DislikedTracksTableUpdateCompanionBuilder,
      (
        DislikedTrack,
        BaseReferences<_$AppDatabase, $DislikedTracksTable, DislikedTrack>,
      ),
      DislikedTrack,
      PrefetchHooks Function()
    >;
typedef $$FollowedArtistsTableCreateCompanionBuilder =
    FollowedArtistsCompanion Function({
      required String artistKey,
      required String artistName,
      Value<String?> artistId,
      Value<bool> deleted,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$FollowedArtistsTableUpdateCompanionBuilder =
    FollowedArtistsCompanion Function({
      Value<String> artistKey,
      Value<String> artistName,
      Value<String?> artistId,
      Value<bool> deleted,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$FollowedArtistsTableFilterComposer
    extends Composer<_$AppDatabase, $FollowedArtistsTable> {
  $$FollowedArtistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get artistKey => $composableBuilder(
    column: $table.artistKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FollowedArtistsTableOrderingComposer
    extends Composer<_$AppDatabase, $FollowedArtistsTable> {
  $$FollowedArtistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get artistKey => $composableBuilder(
    column: $table.artistKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FollowedArtistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FollowedArtistsTable> {
  $$FollowedArtistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get artistKey =>
      $composableBuilder(column: $table.artistKey, builder: (column) => column);

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$FollowedArtistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FollowedArtistsTable,
          FollowedArtist,
          $$FollowedArtistsTableFilterComposer,
          $$FollowedArtistsTableOrderingComposer,
          $$FollowedArtistsTableAnnotationComposer,
          $$FollowedArtistsTableCreateCompanionBuilder,
          $$FollowedArtistsTableUpdateCompanionBuilder,
          (
            FollowedArtist,
            BaseReferences<
              _$AppDatabase,
              $FollowedArtistsTable,
              FollowedArtist
            >,
          ),
          FollowedArtist,
          PrefetchHooks Function()
        > {
  $$FollowedArtistsTableTableManager(
    _$AppDatabase db,
    $FollowedArtistsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FollowedArtistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FollowedArtistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FollowedArtistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> artistKey = const Value.absent(),
                Value<String> artistName = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FollowedArtistsCompanion(
                artistKey: artistKey,
                artistName: artistName,
                artistId: artistId,
                deleted: deleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String artistKey,
                required String artistName,
                Value<String?> artistId = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => FollowedArtistsCompanion.insert(
                artistKey: artistKey,
                artistName: artistName,
                artistId: artistId,
                deleted: deleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FollowedArtistsTable, FollowedArtist>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FollowedArtistsTable,
                    FollowedArtist
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FollowedArtistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FollowedArtistsTable,
      FollowedArtist,
      $$FollowedArtistsTableFilterComposer,
      $$FollowedArtistsTableOrderingComposer,
      $$FollowedArtistsTableAnnotationComposer,
      $$FollowedArtistsTableCreateCompanionBuilder,
      $$FollowedArtistsTableUpdateCompanionBuilder,
      (
        FollowedArtist,
        BaseReferences<_$AppDatabase, $FollowedArtistsTable, FollowedArtist>,
      ),
      FollowedArtist,
      PrefetchHooks Function()
    >;
typedef $$PinnedItemsTableTableCreateCompanionBuilder =
    PinnedItemsTableCompanion Function({
      required String key,
      required String itemId,
      required String kind,
      required String title,
      required String subtitle,
      Value<String?> artworkUrl,
      Value<String?> artistId,
      Value<String?> albumId,
      Value<String?> feedUrl,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$PinnedItemsTableTableUpdateCompanionBuilder =
    PinnedItemsTableCompanion Function({
      Value<String> key,
      Value<String> itemId,
      Value<String> kind,
      Value<String> title,
      Value<String> subtitle,
      Value<String?> artworkUrl,
      Value<String?> artistId,
      Value<String?> albumId,
      Value<String?> feedUrl,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$PinnedItemsTableTableFilterComposer
    extends Composer<_$AppDatabase, $PinnedItemsTableTable> {
  $$PinnedItemsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PinnedItemsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $PinnedItemsTableTable> {
  $$PinnedItemsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PinnedItemsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $PinnedItemsTableTable> {
  $$PinnedItemsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get subtitle =>
      $composableBuilder(column: $table.subtitle, builder: (column) => column);

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get feedUrl =>
      $composableBuilder(column: $table.feedUrl, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PinnedItemsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PinnedItemsTableTable,
          PinnedItemsTableData,
          $$PinnedItemsTableTableFilterComposer,
          $$PinnedItemsTableTableOrderingComposer,
          $$PinnedItemsTableTableAnnotationComposer,
          $$PinnedItemsTableTableCreateCompanionBuilder,
          $$PinnedItemsTableTableUpdateCompanionBuilder,
          (
            PinnedItemsTableData,
            BaseReferences<
              _$AppDatabase,
              $PinnedItemsTableTable,
              PinnedItemsTableData
            >,
          ),
          PinnedItemsTableData,
          PrefetchHooks Function()
        > {
  $$PinnedItemsTableTableTableManager(
    _$AppDatabase db,
    $PinnedItemsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PinnedItemsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PinnedItemsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PinnedItemsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> subtitle = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> feedUrl = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PinnedItemsTableCompanion(
                key: key,
                itemId: itemId,
                kind: kind,
                title: title,
                subtitle: subtitle,
                artworkUrl: artworkUrl,
                artistId: artistId,
                albumId: albumId,
                feedUrl: feedUrl,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String itemId,
                required String kind,
                required String title,
                required String subtitle,
                Value<String?> artworkUrl = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> feedUrl = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PinnedItemsTableCompanion.insert(
                key: key,
                itemId: itemId,
                kind: kind,
                title: title,
                subtitle: subtitle,
                artworkUrl: artworkUrl,
                artistId: artistId,
                albumId: albumId,
                feedUrl: feedUrl,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PinnedItemsTableTable, PinnedItemsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $PinnedItemsTableTable,
                    PinnedItemsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PinnedItemsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PinnedItemsTableTable,
      PinnedItemsTableData,
      $$PinnedItemsTableTableFilterComposer,
      $$PinnedItemsTableTableOrderingComposer,
      $$PinnedItemsTableTableAnnotationComposer,
      $$PinnedItemsTableTableCreateCompanionBuilder,
      $$PinnedItemsTableTableUpdateCompanionBuilder,
      (
        PinnedItemsTableData,
        BaseReferences<
          _$AppDatabase,
          $PinnedItemsTableTable,
          PinnedItemsTableData
        >,
      ),
      PinnedItemsTableData,
      PrefetchHooks Function()
    >;
typedef $$PodcastAdSegmentsTableCreateCompanionBuilder =
    PodcastAdSegmentsCompanion Function({
      required String id,
      required String episodeId,
      required String feedUrl,
      required int startMs,
      required int endMs,
      required String source,
      Value<double> confidence,
      Value<String> status,
      Value<String> snippet,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$PodcastAdSegmentsTableUpdateCompanionBuilder =
    PodcastAdSegmentsCompanion Function({
      Value<String> id,
      Value<String> episodeId,
      Value<String> feedUrl,
      Value<int> startMs,
      Value<int> endMs,
      Value<String> source,
      Value<double> confidence,
      Value<String> status,
      Value<String> snippet,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$PodcastAdSegmentsTableFilterComposer
    extends Composer<_$AppDatabase, $PodcastAdSegmentsTable> {
  $$PodcastAdSegmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get snippet => $composableBuilder(
    column: $table.snippet,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PodcastAdSegmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $PodcastAdSegmentsTable> {
  $$PodcastAdSegmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get snippet => $composableBuilder(
    column: $table.snippet,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PodcastAdSegmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PodcastAdSegmentsTable> {
  $$PodcastAdSegmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get episodeId =>
      $composableBuilder(column: $table.episodeId, builder: (column) => column);

  GeneratedColumn<String> get feedUrl =>
      $composableBuilder(column: $table.feedUrl, builder: (column) => column);

  GeneratedColumn<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => column);

  GeneratedColumn<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get snippet =>
      $composableBuilder(column: $table.snippet, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PodcastAdSegmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PodcastAdSegmentsTable,
          PodcastAdSegment,
          $$PodcastAdSegmentsTableFilterComposer,
          $$PodcastAdSegmentsTableOrderingComposer,
          $$PodcastAdSegmentsTableAnnotationComposer,
          $$PodcastAdSegmentsTableCreateCompanionBuilder,
          $$PodcastAdSegmentsTableUpdateCompanionBuilder,
          (
            PodcastAdSegment,
            BaseReferences<
              _$AppDatabase,
              $PodcastAdSegmentsTable,
              PodcastAdSegment
            >,
          ),
          PodcastAdSegment,
          PrefetchHooks Function()
        > {
  $$PodcastAdSegmentsTableTableManager(
    _$AppDatabase db,
    $PodcastAdSegmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PodcastAdSegmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PodcastAdSegmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PodcastAdSegmentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> episodeId = const Value.absent(),
                Value<String> feedUrl = const Value.absent(),
                Value<int> startMs = const Value.absent(),
                Value<int> endMs = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> snippet = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastAdSegmentsCompanion(
                id: id,
                episodeId: episodeId,
                feedUrl: feedUrl,
                startMs: startMs,
                endMs: endMs,
                source: source,
                confidence: confidence,
                status: status,
                snippet: snippet,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String episodeId,
                required String feedUrl,
                required int startMs,
                required int endMs,
                required String source,
                Value<double> confidence = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> snippet = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PodcastAdSegmentsCompanion.insert(
                id: id,
                episodeId: episodeId,
                feedUrl: feedUrl,
                startMs: startMs,
                endMs: endMs,
                source: source,
                confidence: confidence,
                status: status,
                snippet: snippet,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PodcastAdSegmentsTable, PodcastAdSegment>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PodcastAdSegmentsTable,
                    PodcastAdSegment
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PodcastAdSegmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PodcastAdSegmentsTable,
      PodcastAdSegment,
      $$PodcastAdSegmentsTableFilterComposer,
      $$PodcastAdSegmentsTableOrderingComposer,
      $$PodcastAdSegmentsTableAnnotationComposer,
      $$PodcastAdSegmentsTableCreateCompanionBuilder,
      $$PodcastAdSegmentsTableUpdateCompanionBuilder,
      (
        PodcastAdSegment,
        BaseReferences<
          _$AppDatabase,
          $PodcastAdSegmentsTable,
          PodcastAdSegment
        >,
      ),
      PodcastAdSegment,
      PrefetchHooks Function()
    >;
typedef $$PodcastAdExamplesTableCreateCompanionBuilder =
    PodcastAdExamplesCompanion Function({
      required String id,
      required String feedUrl,
      required String episodeId,
      required bool isAd,
      required String snippet,
      required int startMs,
      required int endMs,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$PodcastAdExamplesTableUpdateCompanionBuilder =
    PodcastAdExamplesCompanion Function({
      Value<String> id,
      Value<String> feedUrl,
      Value<String> episodeId,
      Value<bool> isAd,
      Value<String> snippet,
      Value<int> startMs,
      Value<int> endMs,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$PodcastAdExamplesTableFilterComposer
    extends Composer<_$AppDatabase, $PodcastAdExamplesTable> {
  $$PodcastAdExamplesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isAd => $composableBuilder(
    column: $table.isAd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get snippet => $composableBuilder(
    column: $table.snippet,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PodcastAdExamplesTableOrderingComposer
    extends Composer<_$AppDatabase, $PodcastAdExamplesTable> {
  $$PodcastAdExamplesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isAd => $composableBuilder(
    column: $table.isAd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get snippet => $composableBuilder(
    column: $table.snippet,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PodcastAdExamplesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PodcastAdExamplesTable> {
  $$PodcastAdExamplesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get feedUrl =>
      $composableBuilder(column: $table.feedUrl, builder: (column) => column);

  GeneratedColumn<String> get episodeId =>
      $composableBuilder(column: $table.episodeId, builder: (column) => column);

  GeneratedColumn<bool> get isAd =>
      $composableBuilder(column: $table.isAd, builder: (column) => column);

  GeneratedColumn<String> get snippet =>
      $composableBuilder(column: $table.snippet, builder: (column) => column);

  GeneratedColumn<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => column);

  GeneratedColumn<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PodcastAdExamplesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PodcastAdExamplesTable,
          PodcastAdExample,
          $$PodcastAdExamplesTableFilterComposer,
          $$PodcastAdExamplesTableOrderingComposer,
          $$PodcastAdExamplesTableAnnotationComposer,
          $$PodcastAdExamplesTableCreateCompanionBuilder,
          $$PodcastAdExamplesTableUpdateCompanionBuilder,
          (
            PodcastAdExample,
            BaseReferences<
              _$AppDatabase,
              $PodcastAdExamplesTable,
              PodcastAdExample
            >,
          ),
          PodcastAdExample,
          PrefetchHooks Function()
        > {
  $$PodcastAdExamplesTableTableManager(
    _$AppDatabase db,
    $PodcastAdExamplesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PodcastAdExamplesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PodcastAdExamplesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PodcastAdExamplesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> feedUrl = const Value.absent(),
                Value<String> episodeId = const Value.absent(),
                Value<bool> isAd = const Value.absent(),
                Value<String> snippet = const Value.absent(),
                Value<int> startMs = const Value.absent(),
                Value<int> endMs = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastAdExamplesCompanion(
                id: id,
                feedUrl: feedUrl,
                episodeId: episodeId,
                isAd: isAd,
                snippet: snippet,
                startMs: startMs,
                endMs: endMs,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String feedUrl,
                required String episodeId,
                required bool isAd,
                required String snippet,
                required int startMs,
                required int endMs,
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PodcastAdExamplesCompanion.insert(
                id: id,
                feedUrl: feedUrl,
                episodeId: episodeId,
                isAd: isAd,
                snippet: snippet,
                startMs: startMs,
                endMs: endMs,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PodcastAdExamplesTable, PodcastAdExample>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PodcastAdExamplesTable,
                    PodcastAdExample
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PodcastAdExamplesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PodcastAdExamplesTable,
      PodcastAdExample,
      $$PodcastAdExamplesTableFilterComposer,
      $$PodcastAdExamplesTableOrderingComposer,
      $$PodcastAdExamplesTableAnnotationComposer,
      $$PodcastAdExamplesTableCreateCompanionBuilder,
      $$PodcastAdExamplesTableUpdateCompanionBuilder,
      (
        PodcastAdExample,
        BaseReferences<
          _$AppDatabase,
          $PodcastAdExamplesTable,
          PodcastAdExample
        >,
      ),
      PodcastAdExample,
      PrefetchHooks Function()
    >;
typedef $$PodcastAdFingerprintsTableCreateCompanionBuilder =
    PodcastAdFingerprintsCompanion Function({
      required String id,
      required String feedUrl,
      required String episodeId,
      required String label,
      required int durationMs,
      required String signatureJson,
      Value<int> hitCount,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$PodcastAdFingerprintsTableUpdateCompanionBuilder =
    PodcastAdFingerprintsCompanion Function({
      Value<String> id,
      Value<String> feedUrl,
      Value<String> episodeId,
      Value<String> label,
      Value<int> durationMs,
      Value<String> signatureJson,
      Value<int> hitCount,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$PodcastAdFingerprintsTableFilterComposer
    extends Composer<_$AppDatabase, $PodcastAdFingerprintsTable> {
  $$PodcastAdFingerprintsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get signatureJson => $composableBuilder(
    column: $table.signatureJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hitCount => $composableBuilder(
    column: $table.hitCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PodcastAdFingerprintsTableOrderingComposer
    extends Composer<_$AppDatabase, $PodcastAdFingerprintsTable> {
  $$PodcastAdFingerprintsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get signatureJson => $composableBuilder(
    column: $table.signatureJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hitCount => $composableBuilder(
    column: $table.hitCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PodcastAdFingerprintsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PodcastAdFingerprintsTable> {
  $$PodcastAdFingerprintsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get feedUrl =>
      $composableBuilder(column: $table.feedUrl, builder: (column) => column);

  GeneratedColumn<String> get episodeId =>
      $composableBuilder(column: $table.episodeId, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get signatureJson => $composableBuilder(
    column: $table.signatureJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get hitCount =>
      $composableBuilder(column: $table.hitCount, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PodcastAdFingerprintsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PodcastAdFingerprintsTable,
          PodcastAdFingerprint,
          $$PodcastAdFingerprintsTableFilterComposer,
          $$PodcastAdFingerprintsTableOrderingComposer,
          $$PodcastAdFingerprintsTableAnnotationComposer,
          $$PodcastAdFingerprintsTableCreateCompanionBuilder,
          $$PodcastAdFingerprintsTableUpdateCompanionBuilder,
          (
            PodcastAdFingerprint,
            BaseReferences<
              _$AppDatabase,
              $PodcastAdFingerprintsTable,
              PodcastAdFingerprint
            >,
          ),
          PodcastAdFingerprint,
          PrefetchHooks Function()
        > {
  $$PodcastAdFingerprintsTableTableManager(
    _$AppDatabase db,
    $PodcastAdFingerprintsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PodcastAdFingerprintsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$PodcastAdFingerprintsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PodcastAdFingerprintsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> feedUrl = const Value.absent(),
                Value<String> episodeId = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> signatureJson = const Value.absent(),
                Value<int> hitCount = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastAdFingerprintsCompanion(
                id: id,
                feedUrl: feedUrl,
                episodeId: episodeId,
                label: label,
                durationMs: durationMs,
                signatureJson: signatureJson,
                hitCount: hitCount,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String feedUrl,
                required String episodeId,
                required String label,
                required int durationMs,
                required String signatureJson,
                Value<int> hitCount = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PodcastAdFingerprintsCompanion.insert(
                id: id,
                feedUrl: feedUrl,
                episodeId: episodeId,
                label: label,
                durationMs: durationMs,
                signatureJson: signatureJson,
                hitCount: hitCount,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $PodcastAdFingerprintsTable,
                    PodcastAdFingerprint
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PodcastAdFingerprintsTable,
                    PodcastAdFingerprint
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PodcastAdFingerprintsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PodcastAdFingerprintsTable,
      PodcastAdFingerprint,
      $$PodcastAdFingerprintsTableFilterComposer,
      $$PodcastAdFingerprintsTableOrderingComposer,
      $$PodcastAdFingerprintsTableAnnotationComposer,
      $$PodcastAdFingerprintsTableCreateCompanionBuilder,
      $$PodcastAdFingerprintsTableUpdateCompanionBuilder,
      (
        PodcastAdFingerprint,
        BaseReferences<
          _$AppDatabase,
          $PodcastAdFingerprintsTable,
          PodcastAdFingerprint
        >,
      ),
      PodcastAdFingerprint,
      PrefetchHooks Function()
    >;
typedef $$PodcastShowPriorsTableCreateCompanionBuilder =
    PodcastShowPriorsCompanion Function({
      required String feedUrl,
      Value<int> avgIntroMs,
      Value<int> avgOutroMs,
      Value<String> adZonesJson,
      Value<int> musicBoundaryCount,
      Value<int> silenceBoundaryCount,
      Value<int> sampleCount,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$PodcastShowPriorsTableUpdateCompanionBuilder =
    PodcastShowPriorsCompanion Function({
      Value<String> feedUrl,
      Value<int> avgIntroMs,
      Value<int> avgOutroMs,
      Value<String> adZonesJson,
      Value<int> musicBoundaryCount,
      Value<int> silenceBoundaryCount,
      Value<int> sampleCount,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$PodcastShowPriorsTableFilterComposer
    extends Composer<_$AppDatabase, $PodcastShowPriorsTable> {
  $$PodcastShowPriorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get avgIntroMs => $composableBuilder(
    column: $table.avgIntroMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get avgOutroMs => $composableBuilder(
    column: $table.avgOutroMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get adZonesJson => $composableBuilder(
    column: $table.adZonesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get musicBoundaryCount => $composableBuilder(
    column: $table.musicBoundaryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get silenceBoundaryCount => $composableBuilder(
    column: $table.silenceBoundaryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleCount => $composableBuilder(
    column: $table.sampleCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PodcastShowPriorsTableOrderingComposer
    extends Composer<_$AppDatabase, $PodcastShowPriorsTable> {
  $$PodcastShowPriorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get feedUrl => $composableBuilder(
    column: $table.feedUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get avgIntroMs => $composableBuilder(
    column: $table.avgIntroMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get avgOutroMs => $composableBuilder(
    column: $table.avgOutroMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get adZonesJson => $composableBuilder(
    column: $table.adZonesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get musicBoundaryCount => $composableBuilder(
    column: $table.musicBoundaryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get silenceBoundaryCount => $composableBuilder(
    column: $table.silenceBoundaryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleCount => $composableBuilder(
    column: $table.sampleCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PodcastShowPriorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PodcastShowPriorsTable> {
  $$PodcastShowPriorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get feedUrl =>
      $composableBuilder(column: $table.feedUrl, builder: (column) => column);

  GeneratedColumn<int> get avgIntroMs => $composableBuilder(
    column: $table.avgIntroMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get avgOutroMs => $composableBuilder(
    column: $table.avgOutroMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get adZonesJson => $composableBuilder(
    column: $table.adZonesJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get musicBoundaryCount => $composableBuilder(
    column: $table.musicBoundaryCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get silenceBoundaryCount => $composableBuilder(
    column: $table.silenceBoundaryCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sampleCount => $composableBuilder(
    column: $table.sampleCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PodcastShowPriorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PodcastShowPriorsTable,
          PodcastShowPrior,
          $$PodcastShowPriorsTableFilterComposer,
          $$PodcastShowPriorsTableOrderingComposer,
          $$PodcastShowPriorsTableAnnotationComposer,
          $$PodcastShowPriorsTableCreateCompanionBuilder,
          $$PodcastShowPriorsTableUpdateCompanionBuilder,
          (
            PodcastShowPrior,
            BaseReferences<
              _$AppDatabase,
              $PodcastShowPriorsTable,
              PodcastShowPrior
            >,
          ),
          PodcastShowPrior,
          PrefetchHooks Function()
        > {
  $$PodcastShowPriorsTableTableManager(
    _$AppDatabase db,
    $PodcastShowPriorsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PodcastShowPriorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PodcastShowPriorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PodcastShowPriorsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> feedUrl = const Value.absent(),
                Value<int> avgIntroMs = const Value.absent(),
                Value<int> avgOutroMs = const Value.absent(),
                Value<String> adZonesJson = const Value.absent(),
                Value<int> musicBoundaryCount = const Value.absent(),
                Value<int> silenceBoundaryCount = const Value.absent(),
                Value<int> sampleCount = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastShowPriorsCompanion(
                feedUrl: feedUrl,
                avgIntroMs: avgIntroMs,
                avgOutroMs: avgOutroMs,
                adZonesJson: adZonesJson,
                musicBoundaryCount: musicBoundaryCount,
                silenceBoundaryCount: silenceBoundaryCount,
                sampleCount: sampleCount,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String feedUrl,
                Value<int> avgIntroMs = const Value.absent(),
                Value<int> avgOutroMs = const Value.absent(),
                Value<String> adZonesJson = const Value.absent(),
                Value<int> musicBoundaryCount = const Value.absent(),
                Value<int> silenceBoundaryCount = const Value.absent(),
                Value<int> sampleCount = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PodcastShowPriorsCompanion.insert(
                feedUrl: feedUrl,
                avgIntroMs: avgIntroMs,
                avgOutroMs: avgOutroMs,
                adZonesJson: adZonesJson,
                musicBoundaryCount: musicBoundaryCount,
                silenceBoundaryCount: silenceBoundaryCount,
                sampleCount: sampleCount,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PodcastShowPriorsTable, PodcastShowPrior>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PodcastShowPriorsTable,
                    PodcastShowPrior
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PodcastShowPriorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PodcastShowPriorsTable,
      PodcastShowPrior,
      $$PodcastShowPriorsTableFilterComposer,
      $$PodcastShowPriorsTableOrderingComposer,
      $$PodcastShowPriorsTableAnnotationComposer,
      $$PodcastShowPriorsTableCreateCompanionBuilder,
      $$PodcastShowPriorsTableUpdateCompanionBuilder,
      (
        PodcastShowPrior,
        BaseReferences<
          _$AppDatabase,
          $PodcastShowPriorsTable,
          PodcastShowPrior
        >,
      ),
      PodcastShowPrior,
      PrefetchHooks Function()
    >;
typedef $$PodcastLocalTranscriptsTableCreateCompanionBuilder =
    PodcastLocalTranscriptsCompanion Function({
      required String episodeId,
      required String source,
      required String cuesJson,
      Value<String> offsetSummary,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$PodcastLocalTranscriptsTableUpdateCompanionBuilder =
    PodcastLocalTranscriptsCompanion Function({
      Value<String> episodeId,
      Value<String> source,
      Value<String> cuesJson,
      Value<String> offsetSummary,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$PodcastLocalTranscriptsTableFilterComposer
    extends Composer<_$AppDatabase, $PodcastLocalTranscriptsTable> {
  $$PodcastLocalTranscriptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cuesJson => $composableBuilder(
    column: $table.cuesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get offsetSummary => $composableBuilder(
    column: $table.offsetSummary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PodcastLocalTranscriptsTableOrderingComposer
    extends Composer<_$AppDatabase, $PodcastLocalTranscriptsTable> {
  $$PodcastLocalTranscriptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cuesJson => $composableBuilder(
    column: $table.cuesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get offsetSummary => $composableBuilder(
    column: $table.offsetSummary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PodcastLocalTranscriptsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PodcastLocalTranscriptsTable> {
  $$PodcastLocalTranscriptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get episodeId =>
      $composableBuilder(column: $table.episodeId, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get cuesJson =>
      $composableBuilder(column: $table.cuesJson, builder: (column) => column);

  GeneratedColumn<String> get offsetSummary => $composableBuilder(
    column: $table.offsetSummary,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PodcastLocalTranscriptsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PodcastLocalTranscriptsTable,
          PodcastLocalTranscript,
          $$PodcastLocalTranscriptsTableFilterComposer,
          $$PodcastLocalTranscriptsTableOrderingComposer,
          $$PodcastLocalTranscriptsTableAnnotationComposer,
          $$PodcastLocalTranscriptsTableCreateCompanionBuilder,
          $$PodcastLocalTranscriptsTableUpdateCompanionBuilder,
          (
            PodcastLocalTranscript,
            BaseReferences<
              _$AppDatabase,
              $PodcastLocalTranscriptsTable,
              PodcastLocalTranscript
            >,
          ),
          PodcastLocalTranscript,
          PrefetchHooks Function()
        > {
  $$PodcastLocalTranscriptsTableTableManager(
    _$AppDatabase db,
    $PodcastLocalTranscriptsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PodcastLocalTranscriptsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$PodcastLocalTranscriptsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PodcastLocalTranscriptsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> episodeId = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> cuesJson = const Value.absent(),
                Value<String> offsetSummary = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PodcastLocalTranscriptsCompanion(
                episodeId: episodeId,
                source: source,
                cuesJson: cuesJson,
                offsetSummary: offsetSummary,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String episodeId,
                required String source,
                required String cuesJson,
                Value<String> offsetSummary = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PodcastLocalTranscriptsCompanion.insert(
                episodeId: episodeId,
                source: source,
                cuesJson: cuesJson,
                offsetSummary: offsetSummary,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $PodcastLocalTranscriptsTable,
                    PodcastLocalTranscript
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PodcastLocalTranscriptsTable,
                    PodcastLocalTranscript
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PodcastLocalTranscriptsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PodcastLocalTranscriptsTable,
      PodcastLocalTranscript,
      $$PodcastLocalTranscriptsTableFilterComposer,
      $$PodcastLocalTranscriptsTableOrderingComposer,
      $$PodcastLocalTranscriptsTableAnnotationComposer,
      $$PodcastLocalTranscriptsTableCreateCompanionBuilder,
      $$PodcastLocalTranscriptsTableUpdateCompanionBuilder,
      (
        PodcastLocalTranscript,
        BaseReferences<
          _$AppDatabase,
          $PodcastLocalTranscriptsTable,
          PodcastLocalTranscript
        >,
      ),
      PodcastLocalTranscript,
      PrefetchHooks Function()
    >;
typedef $$PendingMutationsTableCreateCompanionBuilder =
    PendingMutationsCompanion Function({
      Value<int> id,
      required String type,
      required String payloadJson,
      required int createdAt,
    });
typedef $$PendingMutationsTableUpdateCompanionBuilder =
    PendingMutationsCompanion Function({
      Value<int> id,
      Value<String> type,
      Value<String> payloadJson,
      Value<int> createdAt,
    });

class $$PendingMutationsTableFilterComposer
    extends Composer<_$AppDatabase, $PendingMutationsTable> {
  $$PendingMutationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingMutationsTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingMutationsTable> {
  $$PendingMutationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingMutationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingMutationsTable> {
  $$PendingMutationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PendingMutationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingMutationsTable,
          PendingMutation,
          $$PendingMutationsTableFilterComposer,
          $$PendingMutationsTableOrderingComposer,
          $$PendingMutationsTableAnnotationComposer,
          $$PendingMutationsTableCreateCompanionBuilder,
          $$PendingMutationsTableUpdateCompanionBuilder,
          (
            PendingMutation,
            BaseReferences<
              _$AppDatabase,
              $PendingMutationsTable,
              PendingMutation
            >,
          ),
          PendingMutation,
          PrefetchHooks Function()
        > {
  $$PendingMutationsTableTableManager(
    _$AppDatabase db,
    $PendingMutationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingMutationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingMutationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingMutationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
              }) => PendingMutationsCompanion(
                id: id,
                type: type,
                payloadJson: payloadJson,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String type,
                required String payloadJson,
                required int createdAt,
              }) => PendingMutationsCompanion.insert(
                id: id,
                type: type,
                payloadJson: payloadJson,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PendingMutationsTable, PendingMutation>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PendingMutationsTable,
                    PendingMutation
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingMutationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingMutationsTable,
      PendingMutation,
      $$PendingMutationsTableFilterComposer,
      $$PendingMutationsTableOrderingComposer,
      $$PendingMutationsTableAnnotationComposer,
      $$PendingMutationsTableCreateCompanionBuilder,
      $$PendingMutationsTableUpdateCompanionBuilder,
      (
        PendingMutation,
        BaseReferences<_$AppDatabase, $PendingMutationsTable, PendingMutation>,
      ),
      PendingMutation,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$AlbumsTableTableManager get albums =>
      $$AlbumsTableTableManager(_db, _db.albums);
  $$ArtistsTableTableManager get artists =>
      $$ArtistsTableTableManager(_db, _db.artists);
  $$PlaylistsTableTableManager get playlists =>
      $$PlaylistsTableTableManager(_db, _db.playlists);
  $$TracksTableTableManager get tracks =>
      $$TracksTableTableManager(_db, _db.tracks);
  $$PodcastsTableTableManager get podcasts =>
      $$PodcastsTableTableManager(_db, _db.podcasts);
  $$PodcastEpisodesTableTableManager get podcastEpisodes =>
      $$PodcastEpisodesTableTableManager(_db, _db.podcastEpisodes);
  $$ResumePositionsTableTableManager get resumePositions =>
      $$ResumePositionsTableTableManager(_db, _db.resumePositions);
  $$BookmarksTableTableManager get bookmarks =>
      $$BookmarksTableTableManager(_db, _db.bookmarks);
  $$DownloadsTableTableManager get downloads =>
      $$DownloadsTableTableManager(_db, _db.downloads);
  $$EpisodeStatesTableTableManager get episodeStates =>
      $$EpisodeStatesTableTableManager(_db, _db.episodeStates);
  $$DislikedTracksTableTableManager get dislikedTracks =>
      $$DislikedTracksTableTableManager(_db, _db.dislikedTracks);
  $$FollowedArtistsTableTableManager get followedArtists =>
      $$FollowedArtistsTableTableManager(_db, _db.followedArtists);
  $$PinnedItemsTableTableTableManager get pinnedItemsTable =>
      $$PinnedItemsTableTableTableManager(_db, _db.pinnedItemsTable);
  $$PodcastAdSegmentsTableTableManager get podcastAdSegments =>
      $$PodcastAdSegmentsTableTableManager(_db, _db.podcastAdSegments);
  $$PodcastAdExamplesTableTableManager get podcastAdExamples =>
      $$PodcastAdExamplesTableTableManager(_db, _db.podcastAdExamples);
  $$PodcastAdFingerprintsTableTableManager get podcastAdFingerprints =>
      $$PodcastAdFingerprintsTableTableManager(_db, _db.podcastAdFingerprints);
  $$PodcastShowPriorsTableTableManager get podcastShowPriors =>
      $$PodcastShowPriorsTableTableManager(_db, _db.podcastShowPriors);
  $$PodcastLocalTranscriptsTableTableManager get podcastLocalTranscripts =>
      $$PodcastLocalTranscriptsTableTableManager(
        _db,
        _db.podcastLocalTranscripts,
      );
  $$PendingMutationsTableTableManager get pendingMutations =>
      $$PendingMutationsTableTableManager(_db, _db.pendingMutations);
}
