import 'package:flutter/material.dart';

/// Shared horizontal dismiss threshold across all lists (Library, Queue,
/// Playlists, Albums, Search, and Podcast Inbox) so swipes are deliberate.
const double kDefaultSwipeDismissThreshold = 0.62;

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

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        final w = MediaQuery.sizeOf(context).width;
        final x = event.position.dx;
        final isEdge = x < widget.edgeMargin || x > w - widget.edgeMargin;
        if (isEdge != _edgeGesture) {
          setState(() => _edgeGesture = isEdge);
        }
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
        confirmDismiss: widget.confirmDismiss,
        onDismissed: widget.onDismissed,
        child: widget.child,
      ),
    );
  }
}
