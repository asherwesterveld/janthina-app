/// Null kind exists only in legacy ItemIds snapshots, never in a write.
typedef RecommendationExclusion = ({String? kind, String id});

const exclusionKinds = {'song', 'album', 'artist'};
final _guid = RegExp(
  r'^(?:[0-9a-f]{32}|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$',
);

String? exclusionId(String value) {
  final id = value.trim().toLowerCase();
  return _guid.hasMatch(id) ? id.replaceAll('-', '') : null;
}

RecommendationExclusion? parseExclusion(String value, [String? itemKind]) {
  final id = exclusionId(value);
  final kind = itemKind?.trim().toLowerCase();
  if (id == null || (kind != null && !exclusionKinds.contains(kind))) {
    return null;
  }
  return (kind: kind, id: id);
}
