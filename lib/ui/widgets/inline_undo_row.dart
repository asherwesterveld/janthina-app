import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'edge_safe_dismissible.dart';

/// Wraps a vertical list row with a destructive left-swipe action that replaces
/// the row inline with a confirmation bar + `UNDO` button and auto-commits
/// after 5 seconds (or immediately on widget disposal).
class SwipeWithInlineUndo extends StatefulWidget {
  const SwipeWithInlineUndo({
    required super.key,
    required this.child,
    required this.undoLabel,
    this.onCommit,
    this.onRequestRemoval,
    this.countdown,
    this.onUndo,
    this.swipeLeftTint = AppTheme.statusDanger,
    this.swipeLeftIcon = Icons.delete_outline_rounded,
    this.swipeLeftLabel,
    this.rightBackground,
    this.onSwipeRight,
    this.enabled = true,
  }) : assert((onCommit == null) != (onRequestRemoval == null)),
       assert((countdown == null) == (onUndo == null));

  final Widget child;
  final String undoLabel;
  final VoidCallback? onCommit;

  /// An owning screen can manage the window across row recycling and sorting.
  /// In that mode the row only forwards gestures and renders the countdown.
  final VoidCallback? onRequestRemoval;
  final Animation<double>? countdown;
  final VoidCallback? onUndo;
  final Color swipeLeftTint;
  final IconData swipeLeftIcon;
  final String? swipeLeftLabel;

  /// Optional non-removing right-swipe background (apply & snap back).
  final Widget? rightBackground;
  final VoidCallback? onSwipeRight;
  final bool enabled;

  @override
  State<SwipeWithInlineUndo> createState() => _SwipeWithInlineUndoState();
}

class _SwipeWithInlineUndoState extends State<SwipeWithInlineUndo>
    with SingleTickerProviderStateMixin {
  static const _undoDuration = Duration(seconds: 5);

  bool _pendingRemoval = false;
  bool _committed = false;
  Timer? _timer;
  late final AnimationController _countdownCtrl;

  @override
  void initState() {
    super.initState();
    _countdownCtrl = AnimationController(vsync: this, duration: _undoDuration);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_pendingRemoval && !_committed) {
      _committed = true;
      widget.onCommit!();
    }
    _countdownCtrl.dispose();
    super.dispose();
  }

  void _startPendingRemoval() {
    if (_pendingRemoval) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() => _pendingRemoval = true);
    _countdownCtrl.forward(from: 0.0);
    _timer?.cancel();
    _timer = Timer(_undoDuration, _commitNow);
  }

  void _undo() {
    _timer?.cancel();
    _countdownCtrl.stop();
    if (!mounted) return;
    setState(() => _pendingRemoval = false);
  }

  void _commitNow() {
    _timer?.cancel();
    if (_committed) return;
    _committed = true;
    widget.onCommit!();
  }

  @override
  Widget build(BuildContext context) {
    if (_committed) return const SizedBox.shrink();

    final countdown = widget.countdown ?? _countdownCtrl;
    if (_pendingRemoval || widget.countdown != null) {
      return AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          color: widget.swipeLeftTint.withValues(alpha: 0.18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Icon(
                      widget.swipeLeftIcon,
                      size: 20,
                      color: widget.swipeLeftTint,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.undoLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: widget.onUndo ?? _undo,
                      child: Text(
                        l10nOf(context).commonUndoCaps,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: widget.swipeLeftTint,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedBuilder(
                animation: countdown,
                builder: (context, _) {
                  return LinearProgressIndicator(
                    value: (1.0 - countdown.value).clamp(0.0, 1.0),
                    minHeight: 2,
                    backgroundColor: AppTheme.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      widget.swipeLeftTint,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    }

    if (!widget.enabled) return widget.child;

    final hasRight =
        widget.onSwipeRight != null && widget.rightBackground != null;

    return EdgeSafeDismissible(
      key: widget.key!,
      direction: hasRight
          ? DismissDirection.horizontal
          : DismissDirection.endToStart,
      background: widget.rightBackground ?? const SizedBox.shrink(),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: widget.swipeLeftTint.withValues(alpha: 0.22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.swipeLeftLabel ?? l10nOf(context).commonRemove,
              style: TextStyle(
                color: widget.swipeLeftTint,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Icon(widget.swipeLeftIcon, color: widget.swipeLeftTint),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd &&
            widget.onSwipeRight != null) {
          unawaited(HapticFeedback.lightImpact());
          widget.onSwipeRight!();
          return false;
        }
        if (direction == DismissDirection.endToStart) {
          final request = widget.onRequestRemoval;
          if (request != null) {
            unawaited(HapticFeedback.mediumImpact());
            request();
          } else {
            _startPendingRemoval();
          }
          return false;
        }
        return false;
      },
      child: widget.child,
    );
  }
}
