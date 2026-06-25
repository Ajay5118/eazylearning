import 'package:flutter/material.dart';

/// Consistent full-viewport layout for a single lesson step: an optional
/// type badge at the top, the step body centered (scrollable when tall),
/// and an optional caption.
class StepFrame extends StatelessWidget {
  const StepFrame({
    super.key,
    required this.child,
    this.badge,
    this.caption,
    this.footer,
    /// When false, vertical drag passes through to the lesson page swipe.
    this.scrollable = true,
  });

  final Widget child;
  final String? badge;
  final String? caption;
  final Widget? footer;
  final bool scrollable;

  /// Extra space so content clears the lesson "scroll up" affordance.
  static const scrollBottomClearance = 72.0;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        64,
        24,
        24 + scrollBottomClearance + bottomInset,
      ),
      child: Column(
        children: [
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                badge!.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: scrollable
                      ? const ClampingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Align(
                      alignment: Alignment.center,
                      child: child,
                    ),
                  ),
                );
              },
            ),
          ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                caption!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (footer != null) ...[
            const SizedBox(height: 12),
            footer!,
          ],
        ],
      ),
    );
  }
}
