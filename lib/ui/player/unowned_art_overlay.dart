import 'package:flutter/material.dart';
import '../../core/models/media_models.dart';
import '../widgets/external_links.dart';

class UnownedArtOverlay extends StatelessWidget {
  const UnownedArtOverlay({super.key, required this.track});

  final AudioTrack track;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: 0.78),
            ],
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => showRequestStubSnackbar(context, track.title),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Request'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => showOpenInAnotherAppSheet(
                  context,
                  '${track.title} ${track.artist}',
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Open in app'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
