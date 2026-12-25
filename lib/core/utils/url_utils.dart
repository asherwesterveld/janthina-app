import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../logging/app_logger.dart';

/// Returns true if [raw] is a valid `http` or `https` URL with a non-empty host.
bool isSafeHttpUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return false;
  final scheme = uri.scheme.toLowerCase();
  return (scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty;
}

/// Validates and launches an external HTTP(S) URL safely.
///
/// Logs any invalid URL or launch error via [AppLogger] and optionally displays
/// a [SnackBar] when [context] is mounted.
Future<bool> safeLaunchUrl(
  String raw, {
  BuildContext? context,
  LaunchMode mode = LaunchMode.externalApplication,
}) async {
  if (!isSafeHttpUrl(raw)) {
    AppLogger.instance.log(
      'Blocked unsafe or invalid URL: $raw',
      level: 'W',
    );
    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open invalid link')),
      );
    }
    return false;
  }
  final uri = Uri.parse(raw.trim());
  try {
    final launched = await launchUrl(uri, mode: mode);
    if (!launched) {
      AppLogger.instance.log('launchUrl returned false for $uri', level: 'W');
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open link')),
        );
      }
    }
    return launched;
  } catch (e) {
    AppLogger.instance.log('Failed to launch $uri: $e', level: 'W');
    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open link')),
      );
    }
    return false;
  }
}
