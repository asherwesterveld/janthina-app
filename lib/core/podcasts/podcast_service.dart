import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';

import '../logging/app_logger.dart';
import '../models/media_models.dart';
import '../storage/library_db.dart';
import '../utils/url_utils.dart';

class Podcast20Extras {
  const Podcast20Extras({
    this.chaptersUrl,
    this.transcriptUrl,
    this.transcriptType,
    this.formattedDescription,
  });

  final String? chaptersUrl;
  final String? transcriptUrl;
  final String? transcriptType;
  final String? formattedDescription;
}

class PodcastChapter {
  const PodcastChapter({
    required this.title,
    required this.startTime,
    this.imgUrl,
    this.url,
  });

  final String title;
  final Duration startTime;
  final String? imgUrl;
  final String? url;
}

class TranscriptCue {
  const TranscriptCue({
    required this.startTime,
    required this.text,
    this.speaker,
  });

  final Duration startTime;
  final String text;
  final String? speaker;
}

class PodcastFeedResult {
  const PodcastFeedResult({
    this.show,
    this.episodes = const [],
    this.extras = const {},
    this.notModified = false,
    this.totalItemCount = 0,
    this.etag,
    this.lastModified,
  });

  final PodcastShow? show;
  final List<AudioTrack> episodes;
  final Map<String, Podcast20Extras> extras;
  final bool notModified;
  final int totalItemCount;
  final String? etag;
  final String? lastModified;

  /// True when the feed contained items/entries, yet none had a usable audio
  /// enclosure — signalling a likely broken feed update rather than an empty
  /// podcast.
  bool get allItemsRejected => totalItemCount > 0 && episodes.isEmpty;
}

class PodcastService {
  PodcastService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
              headers: {'User-Agent': 'Janthina/0.1.0'},
            ),
          );

  final Dio _dio;
  final Map<String, Podcast20Extras> _extrasByEpisodeId = {};
  final Map<String, Future<PodcastFeedResult?>> _inFlightRefreshes = {};

  Podcast20Extras? extrasForEpisode(String episodeId) =>
      _extrasByEpisodeId[episodeId];

  Future<Podcast20Extras?> fetchEpisodeExtras(
    PodcastShow show,
    String episodeId,
  ) async {
    final cached = _extrasByEpisodeId[episodeId];
    if (cached != null) return cached;
    try {
      await fetchFeed(show.feedUrl);
      return _extrasByEpisodeId[episodeId];
    } catch (e) {
      AppLogger.instance.log(
        'Podcast fetchEpisodeExtras failed (${show.feedUrl}): $e',
        level: 'D',
      );
      return null;
    }
  }

  /// Deterministic 64-bit FNV-1a episode ID so IDs stay stable across restarts
  /// and short enough for filesystem download paths.
  static String stableEpisodeId(String input) {
    var hash = BigInt.parse('cbf29ce484222325', radix: 16);
    final prime = BigInt.parse('100000001b3', radix: 16);
    final mask = BigInt.parse('ffffffffffffffff', radix: 16);
    for (final byte in utf8.encode(input)) {
      hash = (hash ^ BigInt.from(byte)) & mask;
      hash = (hash * prime) & mask;
    }
    return 'pod:${hash.toRadixString(16).padLeft(16, '0')}';
  }

  Future<List<PodcastShow>> searchPodcasts(String query) async {
    if (query.trim().isEmpty) return [];
    final res = await _dio.get<String>(
      'https://itunes.apple.com/search',
      queryParameters: {
        'term': query.trim(),
        'media': 'podcast',
        'entity': 'podcast',
        'limit': 20,
      },
      options: Options(responseType: ResponseType.plain),
    );
    final rawText = res.data;
    if (rawText == null || rawText.trim().isEmpty) return const [];
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawText);
    } on FormatException catch (e) {
      AppLogger.instance.log(
        'Podcast searchPodcasts invalid JSON: $e',
        level: 'W',
      );
      return const [];
    }
    if (decoded is! Map<dynamic, dynamic>) {
      AppLogger.instance.log(
        'Podcast searchPodcasts unexpected JSON root: ${decoded.runtimeType}',
        level: 'W',
      );
      return const [];
    }
    final rawResults = decoded['results'];
    if (rawResults is! List<dynamic>) return const [];
    final shows = <PodcastShow>[];
    for (final raw in rawResults) {
      if (raw is! Map<dynamic, dynamic>) continue;
      final item = Map<String, dynamic>.from(raw);
      final feedUrl = (item['feedUrl'] as String?)?.trim();
      if (feedUrl == null || feedUrl.isEmpty) continue;
      shows.add(
        PodcastShow(
          feedUrl: feedUrl,
          title:
              (item['collectionName'] as String?) ??
              (item['trackName'] as String?) ??
              'Podcast',
          author: (item['artistName'] as String?) ?? '',
          artworkUrl:
              (item['artworkUrl600'] as String?) ??
              (item['artworkUrl100'] as String?),
        ),
      );
    }
    return shows;
  }

  /// Decodes raw RSS bytes, transparently gunzipping only when bytes carry
  /// the gzip magic header (`0x1F 0x8B`), with UTF-8 fallback on bad data.
  static String decodeFeedBytes(List<int> bytes) {
    if (bytes.length >= 2 && bytes[0] == 0x1F && bytes[1] == 0x8B) {
      try {
        return utf8.decode(gzip.decode(bytes), allowMalformed: true);
      } catch (e) {
        AppLogger.instance.log(
          'Podcast feed gzip decode failed, falling back to raw UTF-8: $e',
          level: 'W',
        );
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  Future<({int statusCode, String body, String? etag, String? lastModified})>
  _fetchFeedRawIdentity(
    String url, {
    String? etag,
    String? ifModifiedSince,
  }) async {
    final client = HttpClient()..autoUncompress = false;
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.followRedirects = true;
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      req.headers.set(HttpHeaders.userAgentHeader, 'Janthina/1.0');
      if (etag != null && etag.isNotEmpty) {
        req.headers.set(HttpHeaders.ifNoneMatchHeader, etag);
      }
      if (ifModifiedSince != null && ifModifiedSince.isNotEmpty) {
        req.headers.set(HttpHeaders.ifModifiedSinceHeader, ifModifiedSince);
      }
      final resp = await req.close();
      final resEtag = resp.headers.value(HttpHeaders.etagHeader);
      final resLastMod = resp.headers.value(HttpHeaders.lastModifiedHeader);
      if (resp.statusCode == 304) {
        await resp.drain<void>();
        return (
          statusCode: 304,
          body: '',
          etag: resEtag,
          lastModified: resLastMod,
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        await resp.drain<void>();
        throw HttpException(
          'HTTP ${resp.statusCode}',
          uri: Uri.tryParse(url),
        );
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in resp) {
        builder.add(chunk);
      }
      return (
        statusCode: resp.statusCode,
        body: decodeFeedBytes(builder.takeBytes()),
        etag: resEtag,
        lastModified: resLastMod,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<PodcastFeedResult> fetchFeed(
    String feedUrl, {
    String? etag,
    String? ifModifiedSince,
  }) async {
    final trimmedUrl = feedUrl.trim();
    final headers = <String, dynamic>{};
    if (etag != null && etag.isNotEmpty) {
      headers['If-None-Match'] = etag;
    }
    if (ifModifiedSince != null && ifModifiedSince.isNotEmpty) {
      headers['If-Modified-Since'] = ifModifiedSince;
    }
    late final String rawXml;
    String? resEtag;
    String? resLastMod;
    try {
      final res = await _dio.get<String>(
        trimmedUrl,
        options: Options(
          responseType: ResponseType.plain,
          headers: headers.isEmpty ? null : headers,
          validateStatus: (s) =>
              s != null && ((s >= 200 && s < 300) || s == 304),
        ),
      );
      resEtag = res.headers.value('etag');
      resLastMod = res.headers.value('last-modified');
      if (res.statusCode == 304) {
        return PodcastFeedResult(
          notModified: true,
          etag: resEtag ?? etag,
          lastModified: resLastMod ?? ifModifiedSince,
        );
      }
      rawXml = res.data ?? '';
    } on DioException catch (e) {
      final isFilterError =
          e.error is FormatException || e.toString().contains('Filter error');
      if (!isFilterError) rethrow;
      AppLogger.instance.log(
        'RSS feed gzip/filter error for ${AppLogger.sanitizeUrlForLog(trimmedUrl)}, retrying uncompressed',
        level: 'W',
      );
      final fallback = await _fetchFeedRawIdentity(
        trimmedUrl,
        etag: etag,
        ifModifiedSince: ifModifiedSince,
      );
      resEtag = fallback.etag;
      resLastMod = fallback.lastModified;
      if (fallback.statusCode == 304) {
        return PodcastFeedResult(
          notModified: true,
          etag: resEtag ?? etag,
          lastModified: resLastMod ?? ifModifiedSince,
        );
      }
      rawXml = fallback.body;
    }
    final parsed = await Isolate.run(() => _parseFeedXml(rawXml, trimmedUrl));
    if (parsed.extras.isNotEmpty) {
      _extrasByEpisodeId.addAll(parsed.extras);
    }
    return PodcastFeedResult(
      show: parsed.show,
      episodes: parsed.episodes,
      extras: parsed.extras,
      totalItemCount: parsed.totalItemCount,
      etag: resEtag,
      lastModified: resLastMod,
    );
  }

  Future<PodcastFeedResult?> refreshFeedIntoDb(
    String feedUrl,
    LibraryDb db,
  ) async {
    final key = feedUrl.trim();
    final existing = _inFlightRefreshes[key];
    if (existing != null) return existing;
    final future = _refreshFeedIntoDbImpl(key, db);
    _inFlightRefreshes[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightRefreshes[key], future)) {
        unawaited(_inFlightRefreshes.remove(key));
      }
    }
  }

  Future<PodcastFeedResult?> _refreshFeedIntoDbImpl(
    String feedUrl,
    LibraryDb db,
  ) async {
    final cache = await db.getPodcastHttpCache(feedUrl);
    final result = await fetchFeed(
      feedUrl,
      etag: cache.etag,
      ifModifiedSince: cache.lastModified,
    );
    if (result.notModified) return result;
    if (result.allItemsRejected) {
      AppLogger.instance.log(
        'Podcast feed returned ${result.totalItemCount} item(s) with no usable '
        'enclosures (${AppLogger.sanitizeUrlForLog(feedUrl)}); keeping cached episodes',
        level: 'W',
      );
      return result;
    }
    final subscribed = await db.hasPodcast(feedUrl);
    if (subscribed) {
      if (result.show != null) {
        await db.updatePodcastMetadataFromFeed(result.show!);
      }
      await db.replacePodcastEpisodes(feedUrl, result.episodes);
      await db.updatePodcastHttpCache(
        feedUrl,
        etag: result.etag,
        lastModified: result.lastModified,
      );
    }
    return result;
  }

  /// Refreshes multiple feeds with bounded concurrency (default 4) while
  /// sharing in-flight requests per feed URL and logging redacted errors.
  Future<void> refreshFeedsBounded(
    List<String> feedUrls,
    LibraryDb db, {
    int maxConcurrency = 4,
  }) async {
    if (feedUrls.isEmpty) return;
    final unique = feedUrls
        .map((u) => u.trim())
        .where((u) => u.isNotEmpty)
        .toSet()
        .toList();
    if (unique.isEmpty) return;
    final limit = maxConcurrency < 1
        ? 1
        : (maxConcurrency > unique.length ? unique.length : maxConcurrency);
    var nextIdx = 0;

    Future<void> worker() async {
      while (true) {
        if (nextIdx >= unique.length) return;
        final url = unique[nextIdx++];
        try {
          await refreshFeedIntoDb(url, db);
        } catch (e) {
          AppLogger.instance.log(
            'Podcast inbox refresh failed (${AppLogger.sanitizeUrlForLog(url)}): '
            '${AppLogger.summarizeErrorForLog(e)}',
            level: 'W',
          );
        }
      }
    }

    await Future.wait([for (var i = 0; i < limit; i++) worker()]);
  }

  static PodcastFeedResult _parseFeedXml(String rawXml, String feedUrl) {
    if (rawXml.trim().isEmpty) {
      throw const FormatException('Empty podcast feed');
    }
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(rawXml);
    } on XmlException catch (e) {
      throw FormatException('Malformed podcast XML: ${e.message}');
    }
    final channel = doc.findAllElements('channel').firstOrNull;
    if (channel == null) {
      final atomFeed = doc.findAllElements('feed').firstOrNull;
      if (atomFeed != null) {
        return _parseAtomFeed(atomFeed, feedUrl);
      }
      throw const FormatException(
        'Invalid podcast feed: missing RSS <channel> or Atom <feed> element',
      );
    }

    final title = _textOf(channel, 'title') ?? 'Podcast';
    final author =
        _textOf(channel, 'author', namespace: '*') ??
        _textOf(channel, 'managingEditor') ??
        '';
    final description = _stripHtml(_textOf(channel, 'description') ?? '');

    String? showArt;
    for (final el in channel.childElements) {
      if (el.name.local == 'image') {
        final href = el.getAttribute('href');
        if (href != null && href.isNotEmpty) {
          showArt = href;
          break;
        }
        final urlChild = _textOf(el, 'url');
        if (urlChild != null && urlChild.isNotEmpty) {
          showArt = urlChild;
          break;
        }
      }
    }

    final show = PodcastShow(
      feedUrl: feedUrl,
      title: title,
      author: author,
      artworkUrl: showArt,
      description: description,
    );

    final episodes = <AudioTrack>[];
    final extras = <String, Podcast20Extras>{};
    var totalItemCount = 0;
    for (final item in channel.findElements('item')) {
      totalItemCount++;
      final enclosure = item.findElements('enclosure').firstOrNull;
      final audioUrl = enclosure?.getAttribute('url');
      if (audioUrl == null || audioUrl.isEmpty) continue;

      final epTitle = _textOf(item, 'title') ?? 'Untitled Episode';
      final rawGuid = _textOf(item, 'guid')?.trim();
      final idSeed = (rawGuid != null && rawGuid.isNotEmpty)
          ? rawGuid
          : audioUrl;
      final epId = stableEpisodeId('$feedUrl|$idSeed');
      final encodedHtml = _textOf(item, 'encoded', namespace: '*');
      final descHtml = _textOf(item, 'description');
      final summaryHtml = _textOf(item, 'summary', namespace: '*');
      final rawRichDesc = [encodedHtml, descHtml, summaryHtml]
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .fold<String>('', (best, s) => s.length > best.length ? s : best);
      final epDesc = _formatShowNotesHtml(rawRichDesc);
      final durationStr = _textOf(item, 'duration', namespace: '*');
      final pubDateStr = _textOf(item, 'pubDate');

      String? epArt = showArt;
      String? chaptersUrl;
      String? transcriptUrl;
      String? transcriptType;

      for (final el in item.childElements) {
        final local = el.name.local;
        if (local == 'image' && epArt == showArt) {
          final href = el.getAttribute('href');
          if (href != null && href.isNotEmpty) {
            epArt = href;
          }
        } else if (local == 'chapters') {
          final url = el.getAttribute('url');
          if (url != null && url.isNotEmpty) {
            chaptersUrl ??= url;
          }
        } else if (local == 'transcript') {
          final url = el.getAttribute('url');
          final type = el.getAttribute('type');
          if (url != null && url.isNotEmpty) {
            // Prefer VTT / SRT / JSON over plain HTML if multiple are listed.
            if (transcriptUrl == null ||
                (type != null &&
                    (type.contains('vtt') ||
                        type.contains('srt') ||
                        type.contains('json')))) {
              transcriptUrl = url;
              transcriptType = type;
            }
          }
        }
      }

      extras[epId] = Podcast20Extras(
        chaptersUrl: chaptersUrl,
        transcriptUrl: transcriptUrl,
        transcriptType: transcriptType,
        formattedDescription: epDesc.isNotEmpty ? epDesc : null,
      );

      episodes.add(
        AudioTrack(
          id: epId,
          title: epTitle,
          artist: title,
          album: title,
          albumId: feedUrl,
          source: MediaSource.podcast,
          externalUrl: audioUrl,
          artworkUrl: epArt,
          duration: _parseDuration(durationStr),
          kind: MediaKind.podcast,
          description: epDesc,
          publishedAt: parseRfc822Date(pubDateStr),
        ),
      );
    }

    return PodcastFeedResult(
      show: show,
      episodes: episodes,
      extras: extras,
      totalItemCount: totalItemCount,
    );
  }

  static PodcastFeedResult _parseAtomFeed(XmlElement feed, String feedUrl) {
    final title = _textOf(feed, 'title') ?? 'Podcast';
    var author = '';
    for (final el in feed.childElements) {
      if (el.name.local == 'author') {
        author = _textOf(el, 'name') ?? el.innerText.trim();
        if (author.isNotEmpty) break;
      }
    }
    final description = _stripHtml(
      _textOf(feed, 'subtitle') ?? _textOf(feed, 'tagline') ?? '',
    );

    String? showArt;
    for (final el in feed.childElements) {
      final local = el.name.local;
      if (local == 'image') {
        final href = el.getAttribute('href');
        if (href != null && href.isNotEmpty) {
          showArt = href;
          break;
        }
      } else if (local == 'logo' || local == 'icon') {
        final txt = el.innerText.trim();
        if (txt.isNotEmpty) {
          showArt = txt;
          break;
        }
      }
    }

    final show = PodcastShow(
      feedUrl: feedUrl,
      title: title,
      author: author,
      artworkUrl: showArt,
      description: description,
    );

    final episodes = <AudioTrack>[];
    final extras = <String, Podcast20Extras>{};
    var totalEntryCount = 0;
    for (final entry in feed.childElements.where(
      (el) => el.name.local == 'entry',
    )) {
      totalEntryCount++;
      String? audioUrl;
      String? epArt = showArt;
      for (final el in entry.childElements) {
        final local = el.name.local;
        if (local == 'link') {
          final rel = (el.getAttribute('rel') ?? '').toLowerCase();
          final type = (el.getAttribute('type') ?? '').toLowerCase();
          final href = el.getAttribute('href');
          if (href != null &&
              href.isNotEmpty &&
              (rel == 'enclosure' || type.startsWith('audio/'))) {
            audioUrl ??= href;
          }
        } else if (local == 'enclosure' && audioUrl == null) {
          final url = el.getAttribute('url');
          if (url != null && url.isNotEmpty) {
            audioUrl = url;
          }
        } else if (local == 'image' && epArt == showArt) {
          final href = el.getAttribute('href');
          if (href != null && href.isNotEmpty) {
            epArt = href;
          }
        }
      }
      if (audioUrl == null || audioUrl.isEmpty) continue;

      final epTitle = _textOf(entry, 'title') ?? 'Untitled Episode';
      final rawId = _textOf(entry, 'id')?.trim();
      final idSeed = (rawId != null && rawId.isNotEmpty) ? rawId : audioUrl;
      final epId = stableEpisodeId('$feedUrl|$idSeed');
      final rawDesc =
          _textOf(entry, 'content') ?? _textOf(entry, 'summary') ?? '';
      final epDesc = _formatShowNotesHtml(rawDesc);
      final durationStr = _textOf(entry, 'duration');
      final pubStr = _textOf(entry, 'published') ?? _textOf(entry, 'updated');

      extras[epId] = Podcast20Extras(
        formattedDescription: epDesc.isNotEmpty ? epDesc : null,
      );
      episodes.add(
        AudioTrack(
          id: epId,
          title: epTitle,
          artist: title,
          album: title,
          albumId: feedUrl,
          source: MediaSource.podcast,
          externalUrl: audioUrl,
          artworkUrl: epArt,
          duration: _parseDuration(durationStr),
          kind: MediaKind.podcast,
          description: epDesc,
          publishedAt: pubStr != null
              ? DateTime.tryParse(pubStr)?.toUtc()
              : null,
        ),
      );
    }

    return PodcastFeedResult(
      show: show,
      episodes: episodes,
      extras: extras,
      totalItemCount: totalEntryCount,
    );
  }

  static String? _textOf(
    XmlElement parent,
    String localName, {
    String? namespace,
  }) {
    for (final el in parent.childElements) {
      if (el.name.local == localName) {
        final text = el.innerText.trim();
        if (text.isNotEmpty) return text;
      }
    }
    return null;
  }

  static Duration _parseDuration(String? raw) {
    if (raw == null || raw.isEmpty) return Duration.zero;
    final trimmed = raw.trim();
    if (!trimmed.contains(':')) {
      final secs = int.tryParse(trimmed) ?? 0;
      return Duration(seconds: secs);
    }
    final parts = trimmed.split(':').map((e) => int.tryParse(e) ?? 0).toList();
    if (parts.length == 3) {
      return Duration(hours: parts[0], minutes: parts[1], seconds: parts[2]);
    }
    if (parts.length == 2) {
      return Duration(minutes: parts[0], seconds: parts[1]);
    }
    return Duration.zero;
  }

  static const Map<String, int> _tzOffsetsMinutes = {
    'GMT': 0,
    'UTC': 0,
    'UT': 0,
    'Z': 0,
    'EST': -300,
    'EDT': -240,
    'CST': -360,
    'CDT': -300,
    'MST': -420,
    'MDT': -360,
    'PST': -480,
    'PDT': -420,
    'CET': 60,
    'CEST': 120,
    'BST': 60,
  };

  /// Parses RFC-822 dates preserving numeric (`+0200`, `-0700`) and common
  /// named timezone offsets, returning a UTC [DateTime].
  static DateTime? parseRfc822Date(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final trimmed = raw.trim();
    try {
      var offsetMinutes = 0;
      var withoutTz = trimmed;
      final numMatch = RegExp(r'\s+([+-])(\d{2})(\d{2})$').firstMatch(trimmed);
      if (numMatch != null) {
        final sign = numMatch.group(1) == '-' ? -1 : 1;
        final hours = int.parse(numMatch.group(2)!);
        final mins = int.parse(numMatch.group(3)!);
        offsetMinutes = sign * (hours * 60 + mins);
        withoutTz = trimmed.substring(0, numMatch.start).trim();
      } else {
        final namedMatch = RegExp(r'\s+([A-Z]{1,5})$').firstMatch(trimmed);
        if (namedMatch != null) {
          final zone = namedMatch.group(1)!;
          offsetMinutes = _tzOffsetsMinutes[zone] ?? 0;
          withoutTz = trimmed.substring(0, namedMatch.start).trim();
        }
      }
      final local = DateFormat(
        'EEE, dd MMM yyyy HH:mm:ss',
        'en_US',
      ).parseUtc(withoutTz);
      return local.subtract(Duration(minutes: offsetMinutes));
    } catch (e) {
      AppLogger.instance.log(
        'Podcast parseRfc822Date fallback for "$trimmed": $e',
        level: 'D',
      );
      return DateTime.tryParse(trimmed)?.toUtc();
    }
  }

  String exportOpml(List<PodcastShow> shows) {
    final buf = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<opml version="2.0">')
      ..writeln('  <head><title>Janthina Podcasts</title></head>')
      ..writeln('  <body>');
    for (final s in shows) {
      final title = _escapeXml(s.title);
      final url = _escapeXml(s.feedUrl);
      buf.writeln('    <outline type="rss" text="$title" xmlUrl="$url" />');
    }
    buf
      ..writeln('  </body>')
      ..writeln('</opml>');
    return buf.toString();
  }

  List<String> parseOpmlFeedUrls(String opmlXml) {
    final doc = XmlDocument.parse(opmlXml);
    final urls = <String>[];
    for (final el in doc.findAllElements('outline')) {
      final url = el.getAttribute('xmlUrl') ?? el.getAttribute('xmlurl');
      if (url != null && isSafeHttpUrl(url)) {
        urls.add(url.trim());
      }
    }
    return urls;
  }

  Future<List<AudioTrack>> fetchInbox(List<PodcastShow> shows) async {
    if (shows.isEmpty) return [];
    final results = await Future.wait(
      shows.map((s) async {
        try {
          final feed = await fetchFeed(s.feedUrl);
          return feed.episodes.take(5).toList();
        } catch (e) {
          AppLogger.instance.log(
            'Podcast fetchInbox feed failed (${s.feedUrl}): $e',
            level: 'W',
          );
          return <AudioTrack>[];
        }
      }),
    );
    final all = results.expand((e) => e).toList();
    all.sort((a, b) {
      final da = a.publishedAt ?? DateTime(1970);
      final db = b.publishedAt ?? DateTime(1970);
      return db.compareTo(da);
    });
    return all;
  }

  String _escapeXml(String input) => input
      .replaceAll('&', '&amp;')
      .replaceAll('"', '&quot;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  Future<List<PodcastChapter>> fetchChapters(
    AudioTrack episode,
    Podcast20Extras? extras,
  ) async {
    final url = extras?.chaptersUrl;
    if (url != null && url.isNotEmpty) {
      try {
        final res = await _dio.get<dynamic>(url);
        final data = res.data is String
            ? jsonDecode(res.data as String)
            : res.data;
        if (data is Map<String, dynamic>) {
          final rawChapters = (data['chapters'] as List<dynamic>?) ?? const [];
          final out = <PodcastChapter>[];
          for (final raw in rawChapters.whereType<Map<String, dynamic>>()) {
            final sec = (raw['startTime'] as num?)?.toDouble() ?? 0;
            final title = (raw['title'] as String?)?.trim();
            if (title == null || title.isEmpty) continue;
            out.add(
              PodcastChapter(
                title: title,
                startTime: Duration(milliseconds: (sec * 1000).round()),
                imgUrl: raw['img'] as String?,
                url: raw['url'] as String?,
              ),
            );
          }
          if (out.isNotEmpty) return out;
        }
      } catch (e) {
        AppLogger.instance.log(
          'Podcast fetchChapters failed (${AppLogger.sanitizeUrlForLog(url)}): '
          '${AppLogger.summarizeErrorForLog(e)}',
          level: 'D',
        );
      }
    }

    // Fallback: parse timestamps in episode description like `00:12:34 Topic` or `12:34 - Topic`
    final desc = episode.description ?? '';
    if (desc.isEmpty) return const [];
    final regex = RegExp(
      r'(?:^|\s)(\d{1,2}:)?(\d{1,2}):(\d{2})(?:\s*[-–—]?\s*)([^\n\r]{3,80})',
    );
    final chapters = <PodcastChapter>[];
    for (final m in regex.allMatches(desc)) {
      final hrs = m.group(1) != null
          ? int.tryParse(m.group(1)!.replaceAll(':', '')) ?? 0
          : 0;
      final mins = int.tryParse(m.group(2) ?? '0') ?? 0;
      final secs = int.tryParse(m.group(3) ?? '0') ?? 0;
      final label = (m.group(4) ?? '').trim();
      if (label.isEmpty) continue;
      chapters.add(
        PodcastChapter(
          title: label,
          startTime: Duration(hours: hrs, minutes: mins, seconds: secs),
        ),
      );
    }
    return chapters;
  }

  Future<List<TranscriptCue>> fetchTranscript(Podcast20Extras? extras) async {
    final url = extras?.transcriptUrl;
    if (url == null || url.isEmpty) return const [];
    try {
      final res = await _dio.get<String>(
        url,
        options: Options(responseType: ResponseType.plain),
      );
      final body = res.data ?? '';
      if (body.trim().isEmpty) return const [];
      final type = (extras?.transcriptType ?? '').toLowerCase();

      if (type.contains('json') || body.trimLeft().startsWith('{')) {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) {
          final segments = (decoded['segments'] as List<dynamic>?) ?? const [];
          return segments
              .whereType<Map<String, dynamic>>()
              .map((s) {
                final sec = (s['startTime'] as num?)?.toDouble() ?? 0;
                return TranscriptCue(
                  startTime: Duration(milliseconds: (sec * 1000).round()),
                  text: ((s['body'] ?? s['text']) as String?)?.trim() ?? '',
                  speaker: s['speaker'] as String?,
                );
              })
              .where((c) => c.text.isNotEmpty)
              .toList();
        }
      }

      if (body.contains('-->')) {
        final cues = <TranscriptCue>[];
        final blocks = body.split(RegExp(r'\r?\n\r?\n'));
        final tsRegex = RegExp(
          r'(?:(\d{1,2}):)?(\d{2}):(\d{2})[.,](\d{3})\s*-->',
        );
        for (final block in blocks) {
          final lines = block.trim().split(RegExp(r'\r?\n'));
          final tsLineIdx = lines.indexWhere((l) => l.contains('-->'));
          if (tsLineIdx < 0) continue;
          final m = tsRegex.firstMatch(lines[tsLineIdx]);
          if (m == null) continue;
          final hrs = int.tryParse(m.group(1) ?? '0') ?? 0;
          final mins = int.tryParse(m.group(2) ?? '0') ?? 0;
          final secs = int.tryParse(m.group(3) ?? '0') ?? 0;
          final ms = int.tryParse(m.group(4) ?? '0') ?? 0;
          final text = _stripHtml(lines.sublist(tsLineIdx + 1).join(' '));
          if (text.isEmpty) continue;
          cues.add(
            TranscriptCue(
              startTime: Duration(
                hours: hrs,
                minutes: mins,
                seconds: secs,
                milliseconds: ms,
              ),
              text: text,
            ),
          );
        }
        if (cues.isNotEmpty) return cues;
      }

      return body
          .split(RegExp(r'\r?\n'))
          .map((l) => _stripHtml(l))
          .where((l) => l.isNotEmpty)
          .map((l) => TranscriptCue(startTime: Duration.zero, text: l))
          .toList();
    } catch (e) {
      AppLogger.instance.log(
        'Podcast fetchTranscript failed (${AppLogger.sanitizeUrlForLog(url)}): '
        '${AppLogger.summarizeErrorForLog(e)}',
        level: 'D',
      );
      return const [];
    }
  }

  static String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&rsquo;', '’')
        .replaceAll('&lsquo;', '‘')
        .replaceAll('&rdquo;', '”')
        .replaceAll('&ldquo;', '“')
        .replaceAll('&mdash;', '—')
        .replaceAll('&ndash;', '–')
        .replaceAll('&hellip;', '…')
        .replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
          final code = int.tryParse(m.group(1)!);
          return code != null ? String.fromCharCode(code) : m.group(0)!;
        })
        .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
          final code = int.tryParse(m.group(1)!, radix: 16);
          return code != null ? String.fromCharCode(code) : m.group(0)!;
        });
  }

  static String _formatShowNotesHtml(String input) {
    if (input.trim().isEmpty) return '';
    var text = input.replaceAllMapped(
      RegExp(
        r'''<a\s+[^>]*href=["'](https?://[^"']+)["'][^>]*>(.*?)</a>''',
        caseSensitive: false,
        dotAll: true,
      ),
      (m) {
        final href = m.group(1)!.trim();
        final label = _decodeHtmlEntities(
          m.group(2)!.replaceAll(RegExp(r'<[^>]*>'), '').trim(),
        );
        if (label.isEmpty || label.contains(href)) return ' $href ';
        return ' $label ($href) ';
      },
    );
    text = text
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(
          RegExp(r'</(p|div|h[1-6]|blockquote)>', caseSensitive: false),
          '\n\n',
        )
        .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '\n• ')
        .replaceAll(RegExp(r'</li>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<[^>]*>'), '');
    text = _decodeHtmlEntities(text);
    text = text
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .replaceAll(RegExp(r'\n[ \t]+'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
    return text;
  }

  static String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
