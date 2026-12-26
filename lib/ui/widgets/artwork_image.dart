import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/models/media_models.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';

String? highResArtworkUrl(String? url) {
  if (url == null || url.isEmpty) return url;
  return url
      .replaceAll(RegExp(r'fillWidth=\d+'), 'maxWidth=1200')
      .replaceAll(RegExp(r'quality=\d+'), 'quality=95');
}

const List<double> grayscaleColorMatrix = <double>[
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

class GrayscaleIf extends StatelessWidget {
  const GrayscaleIf({super.key, required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(grayscaleColorMatrix),
      child: child,
    );
  }
}

class ArtworkImage extends StatelessWidget {
  const ArtworkImage({
    super.key,
    required this.url,
    this.size = 56,
    this.height,
    this.radius = 8,
    this.kind = MediaKind.music,
    this.circular = false,
    this.fadeInDuration = const Duration(milliseconds: 180),
    this.cacheWidth,
  });

  final String? url;
  final double size;
  final double? height;
  final double radius;
  final MediaKind kind;
  final bool circular;
  final Duration fadeInDuration;
  final int? cacheWidth;

  IconData get _placeholderIcon => switch (kind) {
    MediaKind.music => Icons.music_note_rounded,
    MediaKind.audiobook => Icons.menu_book_rounded,
    MediaKind.podcast => Icons.podcasts_rounded,
  };

  int _bucketCachePx(double logicalPx, double dpr) {
    final raw = (logicalPx * dpr).round();
    return raw <= 192
        ? 192
        : raw <= 384
        ? 384
        : raw <= 768
        ? 768
        : 1200;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveHeight = height ?? size;
    final minDim = size < effectiveHeight ? size : effectiveHeight;
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: size,
      height: effectiveHeight,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(radius),
      ),
      child: Icon(
        _placeholderIcon,
        size: minDim * 0.42,
        color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
      ),
    );

    if (url == null || url!.isEmpty) return placeholder;

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheW =
        cacheWidth ??
        (effectiveHeight > size ? null : _bucketCachePx(size, dpr));
    final cacheH = (cacheWidth == null && effectiveHeight > size)
        ? _bucketCachePx(effectiveHeight, dpr)
        : null;

    final image = CachedNetworkImage(
      imageUrl: url!,
      width: size,
      height: effectiveHeight,
      memCacheWidth: cacheW,
      memCacheHeight: cacheH,
      fit: BoxFit.cover,
      fadeInDuration: fadeInDuration,
      fadeOutDuration: Duration.zero,
      useOldImageOnUrlChange: true,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );

    if (circular) {
      return ClipOval(child: image);
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }
}

final ValueNotifier<({String url, String? title, MediaKind kind})?>
fullScreenArtworkNotifier = ValueNotifier(null);

bool dismissFullScreenArtworkIfOpen() {
  if (fullScreenArtworkNotifier.value == null) return false;
  fullScreenArtworkNotifier.value = null;
  return true;
}

void showFullScreenArtwork(
  BuildContext context, {
  required String? url,
  String? title,
  MediaKind kind = MediaKind.music,
}) {
  if (url == null || url.isEmpty) return;
  fullScreenArtworkNotifier.value = (url: url, title: title, kind: kind);
}

class FullScreenArtworkOverlay extends StatefulWidget {
  const FullScreenArtworkOverlay({super.key});

  @override
  State<FullScreenArtworkOverlay> createState() =>
      _FullScreenArtworkOverlayState();
}

class _FullScreenArtworkOverlayState extends State<FullScreenArtworkOverlay>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async => dismissFullScreenArtworkIfOpen();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<
      ({String url, String? title, MediaKind kind})?
    >(
      valueListenable: fullScreenArtworkNotifier,
      builder: (ctx, payload, _) {
        if (payload == null) return const SizedBox.shrink();
        final size = MediaQuery.sizeOf(ctx).shortestSide - 32;
        return SizedBox.expand(
          child: Material(
            color: AppTheme.scrimBlack.withValues(alpha: 0.94),
            child: SafeArea(
              child: Stack(
                children: [
                  Semantics(
                    button: true,
                    label: l10nOf(ctx).artworkCloseFullScreenSemantics,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => fullScreenArtworkNotifier.value = null,
                      child: InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 5.0,
                        clipBehavior: Clip.none,
                        child: SizedBox.expand(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: GestureDetector(
                                onTap: () {},
                                child: ArtworkImage(
                                  url: highResArtworkUrl(payload.url),
                                  size: size,
                                  radius: 12,
                                  kind: payload.kind,
                                  cacheWidth: 1600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppTheme.mediaOverlayFg,
                        size: 28,
                      ),
                      tooltip: l10nOf(ctx).commonClose,
                      onPressed: () => fullScreenArtworkNotifier.value = null,
                    ),
                  ),
                  if (payload.title != null && payload.title!.trim().isNotEmpty)
                    Positioned(
                      left: 24,
                      right: 24,
                      bottom: 20,
                      child: IgnorePointer(
                        child: Text(
                          payload.title!,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.mediaOverlayFgMuted,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
