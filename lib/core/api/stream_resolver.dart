import '../downloads/download_manager.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import 'jellyfin_client.dart';

enum StreamTarget { local, cast, download }

class ResolvedStream {
  const ResolvedStream({
    required this.url,
    this.fallbackUrl,
    this.headers = const {},
    this.isLocalFile = false,
  });

  final String url;
  final String? fallbackUrl;
  final Map<String, String> headers;
  final bool isLocalFile;
}

/// Resolves playback, Cast, and download URLs on demand so tokens, server URLs,
/// and streaming quality settings never live inside models or SQLite rows.
class StreamResolver {
  StreamResolver({
    required this.jellyfin,
    this.downloads,
    required this.qualityProvider,
  });

  final JellyfinClient jellyfin;
  final DownloadManager? downloads;
  final StreamingQuality Function() qualityProvider;

  ResolvedStream resolve(
    AudioTrack track, {
    required StreamTarget target,
    StreamingQuality? qualityOverride,
  }) {
    if (target == StreamTarget.local) {
      final localPath = downloads?.getLocalPath(track.id);
      if (localPath != null) {
        return ResolvedStream(url: localPath, isLocalFile: true);
      }
    }

    if (track.source != MediaSource.jellyfin) {
      return ResolvedStream(url: track.externalUrl ?? '');
    }

    if (!jellyfin.isAuthenticated) {
      return const ResolvedStream(url: '');
    }

    return switch (target) {
      StreamTarget.local => ResolvedStream(
          url: jellyfin.streamUrl(
            track.id,
            quality: qualityOverride ?? qualityProvider(),
          ),
          fallbackUrl: jellyfin.directStreamUrl(track.id),
          headers: jellyfin.streamHeaders,
        ),
      StreamTarget.cast => ResolvedStream(
          url: track.kind == MediaKind.audiobook
              ? jellyfin.castAudiobookUrl(track.id)
              : jellyfin.streamUrl(
                  track.id,
                  quality: StreamingQuality.original,
                  includeApiKey: true,
                ),
        ),
      StreamTarget.download => ResolvedStream(
          url: jellyfin.directStreamUrl(track.id),
          headers: jellyfin.streamHeaders,
        ),
    };
  }
}
