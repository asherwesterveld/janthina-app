import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/media_models.dart';
import '../../core/podcasts/podcast_service.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';

class LongFormInfoPanel extends ConsumerStatefulWidget {
  const LongFormInfoPanel({
    super.key,
    required this.track,
    required this.fg,
    required this.fgMuted,
    required this.accent,
  });

  final AudioTrack track;
  final Color fg;
  final Color fgMuted;
  final Color accent;

  @override
  ConsumerState<LongFormInfoPanel> createState() => _LongFormInfoPanelState();
}

class _LongFormInfoPanelState extends ConsumerState<LongFormInfoPanel> {
  Future<(Podcast20Extras?, List<PodcastComment>)>? _podFuture;
  Future<AudiobookDetails?>? _bookDetailsFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LongFormInfoPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) {
      _load();
    }
  }

  void _load() {
    if (widget.track.kind == MediaKind.podcast) {
      _podFuture = _loadPodcastInfo();
    } else if (widget.track.kind == MediaKind.audiobook) {
      final bookId = widget.track.albumId ?? widget.track.id;
      final jf = ref.read(jellyfinClientProvider);
      _bookDetailsFuture = jf.getAudiobookDetails(
        AlbumItem(
          id: bookId,
          title: widget.track.album ?? widget.track.title,
          artist: widget.track.artist,
          kind: MediaKind.audiobook,
        ),
      );
    }
  }

  Future<(Podcast20Extras?, List<PodcastComment>)> _loadPodcastInfo() async {
    final svc = ref.read(podcastServiceProvider);
    var extras = svc.extrasForEpisode(widget.track.id);
    if (extras == null) {
      final show = ref.read(podcastsProvider).cast<PodcastShow?>().firstWhere(
            (s) => s!.title.toLowerCase() == widget.track.artist.toLowerCase(),
            orElse: () => null,
          );
      if (show != null) {
        extras = await svc.fetchEpisodeExtras(show, widget.track.id);
      }
    }
    final comments = await svc.fetchSocialComments(extras);
    return (extras, comments);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.track.kind == MediaKind.audiobook) {
      return _buildAudiobookInfo();
    }
    return _buildPodcastInfo();
  }

  Widget _buildPodcastInfo() {
    final ep = widget.track;
    final dateText = ep.publishedAt != null
        ? DateFormat.yMMMd().format(ep.publishedAt!.toLocal())
        : null;

    return FutureBuilder<(Podcast20Extras?, List<PodcastComment>)>(
      future: _podFuture,
      builder: (context, snap) {
        final extras = snap.data?.$1;
        final comments = snap.data?.$2 ?? const <PodcastComment>[];
        final notes = (extras?.formattedDescription?.isNotEmpty == true)
            ? extras!.formattedDescription!
            : (ep.description != null && ep.description!.isNotEmpty)
                ? ep.description!
                : 'No show notes available for this episode.';
        final hasCommentLinks = extras != null &&
            (extras.commentsUrl != null || extras.socialInteract.isNotEmpty);

        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Text(
              ep.title,
              style: TextStyle(
                color: widget.fg,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                ep.artist,
                ?dateText,
                if (ep.duration > Duration.zero) formatDuration(ep.duration),
              ].join(' • '),
              style: TextStyle(color: widget.fgMuted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Text(
              'Show Notes',
              style: TextStyle(
                color: widget.fg,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            _LinkifiedText(
              text: notes,
              style: TextStyle(color: widget.fg, fontSize: 13.5, height: 1.5),
              linkColor: widget.accent,
            ),
            const SizedBox(height: 20),
            Text(
              'Comments & Discussion (Podcast 2.0)',
              style: TextStyle(
                color: widget.fg,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (snap.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              for (final c in comments)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.authorHandle.isNotEmpty
                                    ? '${c.authorName} (@${c.authorHandle})'
                                    : c.authorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: widget.accent,
                                ),
                              ),
                            ),
                            if (c.createdAt != null)
                              Text(
                                DateFormat.MMMd().format(c.createdAt!.toLocal()),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: widget.fgMuted,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        _LinkifiedText(
                          text: c.content,
                          style: TextStyle(
                            fontSize: 13,
                            color: widget.fg,
                            height: 1.4,
                          ),
                          linkColor: widget.accent,
                        ),
                      ],
                    ),
                  ),
                ),
              if (!hasCommentLinks && comments.isEmpty)
                Text(
                  'This RSS feed does not publish Podcast 2.0 comments or ActivityPub socialInteract links.',
                  style: TextStyle(color: widget.fgMuted, fontSize: 13),
                )
              else if (extras != null) ...[
                if (extras.commentsUrl != null)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(Icons.forum_outlined, color: widget.accent),
                      title: const Text('Episode Comments'),
                      subtitle: Text(
                        extras.commentsUrl!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                      onTap: () => launchUrl(
                        Uri.parse(extras.commentsUrl!),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ),
                for (final s in extras.socialInteract)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        Icons.alternate_email_rounded,
                        color: widget.accent,
                      ),
                      title: Text('${s.protocol} discussion'),
                      subtitle: Text(
                        s.accountId != null ? '${s.accountId} • ${s.uri}' : s.uri,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                      onTap: () => launchUrl(
                        Uri.parse(s.uri),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ),
              ],
            ],
          ],
        );
      },
    );
  }

  Widget _buildAudiobookInfo() {
    return FutureBuilder<AudiobookDetails?>(
      future: _bookDetailsFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final details = snap.data;
        final meta = <(String, String)>[
          ('Book', widget.track.album ?? widget.track.title),
          ('Author', widget.track.artist),
          if (details != null && details.narrators.isNotEmpty)
            ('Narrators', details.narrators.join(', ')),
          if (details?.publisher != null) ('Publisher', details!.publisher!),
          if (details?.book.year != null) ('Year', '${details!.book.year}'),
          if (details?.language != null) ('Language', details!.language!),
          if (widget.track.duration > Duration.zero)
            ('Duration', formatDuration(widget.track.duration)),
          if (details != null && details.sizeBytes > 0)
            (
              'Size',
              '${(details.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
            ),
        ];

        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            for (final (k, v) in meta)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(
                        k,
                        style: TextStyle(
                          color: widget.fgMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        v,
                        style: TextStyle(
                          color: widget.fg,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (details?.overview != null &&
                details!.overview!.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Description',
                style: TextStyle(
                  color: widget.fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              SelectableText(
                details.overview!,
                style: TextStyle(
                  color: widget.fg,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _LinkifiedText extends StatefulWidget {
  const _LinkifiedText({
    required this.text,
    required this.style,
    required this.linkColor,
  });

  final String text;
  final TextStyle style;
  final Color linkColor;

  @override
  State<_LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<_LinkifiedText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final regex = RegExp(r'https?://[^\s<>()\[\]]+');
    final spans = <InlineSpan>[];
    var last = 0;

    for (final m in regex.allMatches(widget.text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      }
      var url = m.group(0)!;
      var suffix = '';
      while (url.isNotEmpty &&
          (url.endsWith('.') ||
              url.endsWith(',') ||
              url.endsWith(';') ||
              url.endsWith(':'))) {
        suffix = url[url.length - 1] + suffix;
        url = url.substring(0, url.length - 1);
      }
      final rec = TapGestureRecognizer()
        ..onTap = () {
          final uri = Uri.tryParse(url);
          if (uri != null) {
            launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        };
      _recognizers.add(rec);
      spans.add(
        TextSpan(
          text: url,
          style: widget.style.copyWith(
            color: widget.linkColor,
            decoration: TextDecoration.underline,
            decorationColor: widget.linkColor,
          ),
          recognizer: rec,
        ),
      );
      if (suffix.isNotEmpty) {
        spans.add(TextSpan(text: suffix));
      }
      last = m.end;
    }

    if (last < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(last)));
    }

    return SelectableText.rich(
      TextSpan(style: widget.style, children: spans),
    );
  }
}
