import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class LinkifiedText extends StatefulWidget {
  const LinkifiedText({
    super.key,
    required this.text,
    required this.style,
    required this.linkColor,
    this.onTimestampTap,
  });

  final String text;
  final TextStyle style;
  final Color linkColor;
  final ValueChanged<Duration>? onTimestampTap;

  @override
  State<LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<LinkifiedText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  Duration? _parseTimestamp(String token) {
    final parts = token.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0]);
      final s = int.tryParse(parts[1]);
      if (m == null || s == null || s >= 60) return null;
      return Duration(minutes: m, seconds: s);
    }
    if (parts.length == 3) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final s = int.tryParse(parts[2]);
      if (h == null || m == null || s == null || m >= 60 || s >= 60) {
        return null;
      }
      return Duration(hours: h, minutes: m, seconds: s);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final pattern = widget.onTimestampTap != null
        ? RegExp(
            r'https?://[^\s<>()\[\]]+|\b(?:\d{1,2}:)?\d{1,2}:\d{2}\b',
          )
        : RegExp(r'https?://[^\s<>()\[\]]+');
    final spans = <InlineSpan>[];
    var last = 0;

    for (final m in pattern.allMatches(widget.text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      }
      final raw = m.group(0)!;
      if (raw.startsWith('http://') || raw.startsWith('https://')) {
        var url = raw;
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
      } else {
        final dur = _parseTimestamp(raw);
        if (dur != null && widget.onTimestampTap != null) {
          final rec = TapGestureRecognizer()
            ..onTap = () => widget.onTimestampTap!(dur);
          _recognizers.add(rec);
          spans.add(
            TextSpan(
              text: raw,
              style: widget.style.copyWith(
                color: widget.linkColor,
                fontWeight: FontWeight.w700,
              ),
              recognizer: rec,
            ),
          );
        } else {
          spans.add(TextSpan(text: raw));
        }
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
