import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/models/lesson_step.dart';
import 'step_frame.dart';

/// Stage 1 — "what is what". A focused concept explanation with optional
/// bullet points. Unlocks on scroll.
class TheoryStepView extends StatelessWidget {
  const TheoryStepView({super.key, required this.step});

  final TheoryStep step;

  @override
  Widget build(BuildContext context) {
    return StepFrame(
      badge: 'Concept',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF6C5CE7), AppTheme.accent]),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.lightbulb_rounded,
                color: Colors.white, size: 32),
          ),
          const SizedBox(height: 20),
          if (step.title.isNotEmpty)
            Text(
              step.title,
              style:
                  const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
          if (step.body.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              step.body,
              style: TextStyle(
                fontSize: 18,
                height: 1.5,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
          if (step.points.isNotEmpty) ...[
            const SizedBox(height: 18),
            for (final p in step.points)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 4, right: 10),
                      child: Icon(Icons.check_circle_rounded,
                          color: AppTheme.accent, size: 18),
                    ),
                    Expanded(
                      child: Text(p,
                          style: const TextStyle(fontSize: 16, height: 1.4)),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
