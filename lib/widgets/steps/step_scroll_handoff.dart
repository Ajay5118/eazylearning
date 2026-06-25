import 'package:flutter/material.dart';

/// Forwards downward overscroll (at scroll top) to the lesson [PageView] so
/// students can return to the previous step even when step content scrolls.
class StepScrollHandoff extends StatelessWidget {
  const StepScrollHandoff({
    super.key,
    required this.child,
    this.onPreviousStep,
  });

  final Widget child;
  final VoidCallback? onPreviousStep;

  @override
  Widget build(BuildContext context) {
    if (onPreviousStep == null) return child;

    return NotificationListener<OverscrollNotification>(
      onNotification: (notification) {
        if (notification.overscroll >= 0) return false;
        final atTop =
            notification.metrics.pixels <= notification.metrics.minScrollExtent + 1;
        if (!atTop) return false;
        onPreviousStep!();
        return true;
      },
      child: child,
    );
  }
}
