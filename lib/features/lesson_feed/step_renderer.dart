import 'package:flutter/material.dart';

import '../../core/models/lesson_step.dart';
import '../../core/utils/browse_navigation.dart';
import '../../widgets/steps/video_step.dart';
import '../../widgets/steps/equation_step.dart';
import '../../widgets/steps/interaction_step.dart';
import '../../widgets/steps/quiz_step.dart';
import '../../widgets/steps/summary_step.dart';
import '../../widgets/steps/theory_step.dart';
import 'unlock_controller.dart';

/// Maps a [LessonStep] (union type) to its presentation widget.
///
/// Keeping this dispatch in one place means adding a new step type is a single
/// change, and the feed screen never needs to know step internals.
class StepRenderer extends StatelessWidget {
  const StepRenderer({
    super.key,
    required this.step,
    required this.index,
    required this.controller,
    this.onAdvance,
    this.browseContext = LessonBrowseContext.empty,
  });

  final LessonStep step;
  final int index;
  final UnlockController controller;
  final VoidCallback? onAdvance;
  final LessonBrowseContext browseContext;

  @override
  Widget build(BuildContext context) {
    switch (step.type) {
      case StepType.theory:
        return TheoryStepView(step: step as TheoryStep);
      case StepType.video:
        return VideoStepView(
          step: step as VideoStep,
          onInteracted: () => controller.onInteracted(index),
          satisfied: controller.isSatisfied(index),
        );
      case StepType.equation:
        return EquationStepView(step: step as EquationStep);
      case StepType.visual:
      case StepType.interaction:
        return InteractionStepView(
          step: step as InteractionStep,
          onInteracted: () => controller.onInteracted(index),
          satisfied: controller.isSatisfied(index),
        );
      case StepType.quiz:
        return QuizStepView(
          step: step as QuizStep,
          satisfied: controller.isSatisfied(index),
          isResolved: (q) => controller.isQuestionResolved(index, q),
          onAnswered: (q, value) => controller.onQuizAnswered(index, q, value),
          onHint: (q) => controller.onQuizHint(index, q),
        );
      case StepType.summary:
        return SummaryStepView(
          step: step as SummaryStep,
          browseContext: browseContext,
          onNext: onAdvance,
          stars: controller.progress.completed ? controller.progress.stars : null,
          score: controller.progress.completed ? controller.progress.score : null,
        );
      case StepType.unknown:
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Unsupported step type'),
          ),
        );
    }
  }
}
