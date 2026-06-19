import 'package:flutter/foundation.dart';

import 'lesson_step.dart';

@immutable
class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.grade,
    required this.estimatedMinutes,
    required this.masteryThreshold,
    required this.steps,
    this.stepApiIds = const {},
  });

  final String id;
  final String title;
  final int grade;
  final int estimatedMinutes;

  /// Percentage (0-100) required to mark this lesson complete.
  final int masteryThreshold;
  final List<LessonStep> steps;

  /// Backend step ids keyed by step_number (from API stubs).
  final Map<int, int> stepApiIds;

  int? apiStepIdFor(int stepNumber) => stepApiIds[stepNumber];

  Lesson copyWith({List<LessonStep>? steps, Map<int, int>? stepApiIds}) {
    return Lesson(
      id: id,
      title: title,
      grade: grade,
      estimatedMinutes: estimatedMinutes,
      masteryThreshold: masteryThreshold,
      steps: steps ?? this.steps,
      stepApiIds: stepApiIds ?? this.stepApiIds,
    );
  }

  /// Total number of graded quiz questions across all quiz steps.
  int get totalQuizQuestions =>
      steps.fold(0, (sum, s) => sum + s.quizQuestionCount);

  factory Lesson.fromJson(Map<String, dynamic> json) {
    final rawSteps = (json['steps'] as List?) ?? const [];
    final steps = rawSteps
        .whereType<Map>()
        .map((e) => LessonStep.fromJson(e.cast<String, dynamic>()))
        .toList()
      ..sort((a, b) => a.stepNumber.compareTo(b.stepNumber));

    return Lesson(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled lesson',
      grade: (json['grade'] as num?)?.toInt() ?? 0,
      estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt() ?? 5,
      masteryThreshold: (json['mastery_threshold'] as num?)?.toInt() ?? 80,
      steps: steps,
    );
  }
}
