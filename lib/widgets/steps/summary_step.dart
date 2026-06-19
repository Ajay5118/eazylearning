import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/lesson_step.dart';
import 'step_frame.dart';

/// Renders the closing "summary" step: the key takeaway and a CTA to the next
/// lesson (or back home).
class SummaryStepView extends StatelessWidget {
  const SummaryStepView({
    super.key,
    required this.step,
    this.chapterId,
    this.onNext,
    this.stars,
    this.score,
  });

  final SummaryStep step;
  final String? chapterId;
  final VoidCallback? onNext;
  final int? stars;
  final double? score;

  @override
  Widget build(BuildContext context) {
    return StepFrame(
      badge: 'You got it',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.emoji_events_rounded,
              color: Color(0xFFFFD166), size: 72),
          if (stars != null) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(
                    i < stars! ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: i < stars!
                        ? const Color(0xFFFFD166)
                        : Colors.white24,
                    size: 32,
                  ),
              ],
            ),
            if (score != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${score!.round()}% mastery',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text('KEY TAKEAWAY',
                    style: TextStyle(
                        letterSpacing: 1.6,
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.6))),
                const SizedBox(height: 10),
                Text(step.keyTakeaway,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 22,
                        height: 1.35,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(height: 28),
          if (step.nextLessonId != null)
            SizedBox(
              width: 260,
              child: FilledButton(
                onPressed: () {
                  final chapterQuery = chapterId != null
                      ? '?chapterId=$chapterId'
                      : '';
                  context.pushReplacement(
                    '/lesson/${step.nextLessonId}$chapterQuery',
                  );
                },
                style: FilledButton.styleFrom(backgroundColor: AppTheme.accent),
                child: const Text('Next lesson  →'),
              ),
            ),
          const SizedBox(height: 10),
          SizedBox(
            width: 260,
            child: OutlinedButton(
              onPressed: () {
                if (chapterId != null) {
                  context.go('/chapter/$chapterId');
                } else {
                  context.go('/home');
                }
              },
              child: Text(chapterId != null ? 'Back to lessons' : 'Back to home'),
            ),
          ),
        ],
      ),
    );
  }
}
