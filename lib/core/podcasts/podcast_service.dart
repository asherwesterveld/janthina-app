import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';
import '../models/media_models.dart';

class PodcastFeedResult {
  const PodcastFeedResult({
    required this.show,
    required this.episodes,
  });

  final PodcastShow show;
  final List<AudioTrack> episodes;
}

class PodcastService {
  PodcastService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: {'User-Agent': 'Janthina/0.1.0'},
              ),
            );

  final Dio _dio;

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
    if (rawText == null || rawText.isEmpty) return [];
    final decoded = jsonDecode(rawText) as Map<String, dynamic>;
    final results = (decoded['results'] as List<dynamic>?) ?? [];
    final shows = <PodcastShow>[];
    for (final raw in results) {
      final item = raw as Map<String, dynamic>;
      final feedUrl = item['feedUrl'] as String?;
      if (feedUrl == null || feedUrl.isEmpty) continue;
      shows.add(
        PodcastShow(
          feedUrl: feedUrl,
          title: (item['collectionName'] as String?) ??
              (item['trackName'] as String?) ??
              'Podcast',
          author: (item['artistName'] as String?) ?? '',
          artworkUrl: (item['artworkUrl600'] as String?) ??
              (item['artworkUrl100'] as String?),
        ),
      );
    }
    return shows;
  }

  Future<PodcastFeedResult> fetchFeed(String feedUrl) async {
    final res = await _dio.get<String>(
      feedUrl.trim(),
      options: Options(responseType: ResponseType.plain),
    );
    final doc = XmlDocument.parse(res.data!);
    final channel = doc.findAllElements('channel').first;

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
      feedUrl: feedUrl.trim(),
      title: title,
      author: author,
      artworkUrl: showArt,
      description: description,
    );

    final episodes = <AudioTrack>[];
    for (final item in channel.findElements('item')) {
      final enclosure = item.findElements('enclosure').firstOrNull;
      final audioUrl = enclosure?.getAttribute('url');
      if (audioUrl == null || audioUrl.isEmpty) continue;

      final epTitle = _textOf(item, 'title') ?? 'Untitled Episode';
      final guid = _textOf(item, 'guid') ?? audioUrl;
      final epDesc = _stripHtml(
        _textOf(item, 'summary', namespace: '*') ??
            _textOf(item, 'description') ??
            '',
      );
      final durationStr = _textOf(item, 'duration', namespace: '*');
      final pubDateStr = _textOf(item, 'pubDate');

      String? epArt = showArt;
      for (final el in item.childElements) {
        if (el.name.local == 'image') {
          final href = el.getAttribute('href');
          if (href != null && href.isNotEmpty) {
            epArt = href;
            break;
          }
        }
      }

      episodes.add(
        AudioTrack(
          id: stableEpisodeId('$guid|$audioUrl'),
          title: epTitle,
          artist: title,
          album: title,
          streamUrl: audioUrl,
          artworkUrl: epArt,
          duration: _parseDuration(durationStr),
          kind: MediaKind.podcast,
          description: epDesc,
          publishedAt: _parseRfc822Date(pubDateStr),
        ),
      );
    }

    return PodcastFeedResult(show: show, episodes: episodes);
  }

  String? _textOf(XmlElement parent, String localName, {String? namespace}) {
    for (final el in parent.childElements) {
      if (el.name.local == localName) {
        final text = el.innerText.trim();
        if (text.isNotEmpty) return text;
      }
    }
    return null;
  }

  Duration _parseDuration(String? raw) {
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

  DateTime? _parseRfc822Date(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return DateFormat('EEE, dd MMM yyyy HH:mm:ss', 'en_US').parse(
        raw.replaceAll(RegExp(r'\s+[A-Z]{2,5}$|\s+[+-]\d{4}$'), '').trim(),
      );
    } catch (_) {
      return DateTime.tryParse(raw);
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
      if (url != null && url.trim().isNotEmpty) {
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
        } catch (_) {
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

  String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
