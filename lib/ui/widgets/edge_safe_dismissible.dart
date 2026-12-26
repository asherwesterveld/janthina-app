import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Shared horizontal dismiss threshold across all lists (Library, Queue,
/// Playlists, Albums, Search, and Podcast Inbox) so swipes are deliberate.
const double kDefaultSwipeDismissThreshold = 0.62;

/// Shared tinted swipe-action background row used across list tiles and queues.
class SwipeActionBackground extends StatelessWidget {
  const SwipeActionBackground({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.alignment,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final isLeft = alignment == Alignment.centerLeft;
    return Container(
      alignment: alignment,
      padding: EdgeInsets.only(
        left: isLeft ? AppSpacing.lg : 0,
        right: isLeft ? 0 : AppSpacing.lg,
      ),
      color: color.withValues(alpha: 0.22),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLeft) ...[
            Icon(icon, color: color),
            const SizedBox(width: AppSpacing.sm),
          ],
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
          if (!isLeft) ...[
            const SizedBox(width: AppSpacing.sm),
            Icon(icon, color: color),
          ],
        ],
      ),
    );
  }
}

/// Shared [EdgeSafeDismissible] pre-configured for Play Next (swipe right) and
/// Add to Queue (swipe left) actions.
class QueueSwipeDismissible extends StatelessWidget {
  const QueueSwipeDismissible({
    required super.key,
    required this.child,
    this.onPlayNext,
    this.onAddToQueue,
    this.direction = DismissDirection.horizontal,
    this.playNextLabel,
    this.addToQueueLabel,
    this.playNextIcon = Icons.queue_play_next_rounded,
    this.addToQueueIcon = Icons.add_to_queue_rounded,
    this.hapticFeedback = true,
  });

  final Widget child;
  final Future<void> Function()? onPlayNext;
  final Future<void> Function()? onAddToQueue;
  final DismissDirection direction;
  final String? playNextLabel;
  final String? addToQueueLabel;
  final IconData playNextIcon;
  final IconData addToQueueIcon;
  final bool hapticFeedback;

  @override
  Widget build(BuildContext context) {
    if (onPlayNext == null && onAddToQueue == null) {
      return child;
    }
    final effectiveDirection = switch (direction) {
      DismissDirection.horizontal when onPlayNext == null =>
        DismissDirection.endToStart,
      DismissDirection.horizontal when onAddToQueue == null =>
        DismissDirection.startToEnd,
      _ => direction,
    };
    final scheme = Theme.of(context).colorScheme;
    final l10n = l10nOf(context);
    return EdgeSafeDismissible(
      key: key!,
      direction: effectiveDirection,
      background: onPlayNext != null
          ? SwipeActionBackground(
              icon: playNextIcon,
              label: playNextLabel ?? l10n.playNextLabel,
              color: scheme.primary,
              alignment: Alignment.centerLeft,
            )
          : const SizedBox.shrink(),
      secondaryBackground: onAddToQueue != null
          ? SwipeActionBackground(
              icon: addToQueueIcon,
              label: addToQueueLabel ?? l10n.addToQueueLabel,
              color: scheme.secondary,
              alignment: Alignment.centerRight,
            )
          : const SizedBox.shrink(),
      confirmDismiss: (dir) async {
        if (hapticFeedback) {
          unawaited(HapticFeedback.lightImpact());
        }
        if (dir == DismissDirection.startToEnd && onPlayNext != null) {
          await onPlayNext!();
        } else if (dir == DismissDirection.endToStart && onAddToQueue != null) {
          await onAddToQueue!();
        }
        return false;
      },
      child: child,
    );
  }
}

/// A [Dismissible] wrapper that ignores horizontal swipes starting within the
/// Android system edge-back gesture zone (`36px` from either screen edge) so
/// navigating back by swiping from the edge never accidentally triggers a row
/// swipe action (like "Add to queue").
class EdgeSafeDismissible extends StatefulWidget {
  const EdgeSafeDismissible({
    required super.key,
    required this.child,
    this.background,
    this.secondaryBackground,
    this.confirmDismiss,
    this.onDismissed,
    this.direction = DismissDirection.horizontal,
    this.edgeMargin = 36.0,
  });

  final Widget child;
  final Widget? background;
  final Widget? secondaryBackground;
  final ConfirmDismissCallback? confirmDismiss;
  final DismissDirectionCallback? onDismissed;
  final DismissDirection direction;
  final double edgeMargin;

  @override
  State<EdgeSafeDismissible> createState() => _EdgeSafeDismissibleState();
}

class _EdgeSafeDismissibleState extends State<EdgeSafeDismissible> {
  bool _edgeGesture = false;
  bool _activeDragWasEdge = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        final w = MediaQuery.sizeOf(context).width;
        final x = event.position.dx;
        final isEdge = x < widget.edgeMargin || x > w - widget.edgeMargin;
        _activeDragWasEdge = isEdge;
        if (isEdge != _edgeGesture) {
          setState(() => _edgeGesture = isEdge);
        }
      },
      onPointerUp: (_) {
        if (_edgeGesture) setState(() => _edgeGesture = false);
      },
      onPointerCancel: (_) {
        if (_edgeGesture) setState(() => _edgeGesture = false);
      },
      child: Dismissible(
        key: ValueKey(widget.key),
        direction: _edgeGesture ? DismissDirection.none : widget.direction,
        dismissThresholds: const {
          DismissDirection.startToEnd: kDefaultSwipeDismissThreshold,
          DismissDirection.endToStart: kDefaultSwipeDismissThreshold,
        },
        background: widget.background,
        secondaryBackground: widget.secondaryBackground,
        confirmDismiss: (direction) async {
          if (_activeDragWasEdge) return false;
          return widget.confirmDismiss?.call(direction) ?? true;
        },
        onDismissed: widget.onDismissed,
        child: widget.child,
      ),
    );
  }
}
