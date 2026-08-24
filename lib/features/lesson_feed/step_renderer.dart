import 'package:flutter/material.dart';

import '../../core/models/lesson_step.dart';
import '../../core/utils/browse_navigation.dart';
import '../../widgets/steps/video_step.dart';
import '../../widgets/steps/equation_step.dart';
import '../../widgets/steps/interaction_step.dart';
import '../../widgets/steps/quiz_step.dart';
import '../../widgets/steps/reaction_step.dart';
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
    this.isCurrent = false,
  });

  final LessonStep step;
  final int index;
  final UnlockController controller;
  final VoidCallback? onAdvance;
  final LessonBrowseContext browseContext;

  /// Whether this step is the page currently on screen (drives video autoplay).
  final bool isCurrent;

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
          active: isCurrent,
        );
      case StepType.equation:
        return EquationStepView(step: step as EquationStep, active: isCurrent);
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
          isReview: controller.wasSatisfiedOnOpen(index),
          isResolved: (q) => controller.isQuestionResolved(index, q),
          isCorrect: (q) => controller.isQuestionCorrect(index, q),
          onAnswered: (q, value) => controller.onQuizAnswered(index, q, value),
          onHint: (q) => controller.onQuizHint(index, q),
        );
      case StepType.summary:
        // The results overlay already shows trophy/stars/mastery + the exit
        // button the instant a lesson is freshly finished — rendering the
        // same thing here too made two near-identical "complete" screens
        // stack visually. Only show this step's own results when revisiting
        // an already-completed lesson, where the overlay won't appear again.
        final isReview = controller.wasSatisfiedOnOpen(index);
        return SummaryStepView(
          step: step as SummaryStep,
          browseContext: browseContext,
          onNext: onAdvance,
          stars: isReview && controller.progress.completed
              ? controller.progress.stars
              : null,
          score: isReview && controller.progress.completed
              ? controller.progress.score
              : null,
          showExitButton: isReview,
        );
      case StepType.reaction:
        return ReactionStepView(
          step: step as ReactionStep,
          onInteracted: () => controller.onInteracted(index),
          satisfied: controller.isSatisfied(index),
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
