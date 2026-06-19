import 'package:flutter/foundation.dart';

/// Per-lesson progress, persisted locally (Hive) in Phase 1.
///
/// Stored as a plain JSON-able map so it can be synced to a backend in Phase 2
/// without changing the storage schema.
@immutable
class LessonProgress {
  const LessonProgress({
    required this.lessonId,
    this.completedSteps = const {},
    this.correctQuestions = const {},
    this.quizTotal = 0,
    this.completed = false,
    this.lastStepIndex = 0,
    this.stepTimestamps = const {},
  });

  final String lessonId;

  /// Step numbers whose unlock condition has been satisfied.
  final Set<int> completedSteps;

  /// Keys of quiz questions answered correctly, formatted "stepNumber:qIndex".
  final Set<String> correctQuestions;

  /// Total quiz questions in the lesson (denominator for the score).
  final int quizTotal;

  final bool completed;

  /// Furthest step index reached (for resume).
  final int lastStepIndex;

  /// step_number -> ISO-8601 completion timestamp (analytics-ready).
  final Map<int, String> stepTimestamps;

  bool get started =>
      lastStepIndex > 0 ||
      correctQuestions.isNotEmpty ||
      completedSteps.isNotEmpty;

  /// Lesson score: (correct quiz answers / total quiz questions) * 100.
  /// Lessons with no quizzes score 100 once finished.
  double get score {
    if (quizTotal == 0) return completed ? 100.0 : 0.0;
    return (correctQuestions.length / quizTotal) * 100.0;
  }

  /// 0–3 stars derived from the score (only awarded once the lesson is done).
  int get stars {
    if (!completed) return 0;
    if (score >= 100) return 3;
    if (score >= 80) return 2;
    return 1;
  }

  LessonProgress copyWith({
    Set<int>? completedSteps,
    Set<String>? correctQuestions,
    int? quizTotal,
    bool? completed,
    int? lastStepIndex,
    Map<int, String>? stepTimestamps,
  }) {
    return LessonProgress(
      lessonId: lessonId,
      completedSteps: completedSteps ?? this.completedSteps,
      correctQuestions: correctQuestions ?? this.correctQuestions,
      quizTotal: quizTotal ?? this.quizTotal,
      completed: completed ?? this.completed,
      lastStepIndex: lastStepIndex ?? this.lastStepIndex,
      stepTimestamps: stepTimestamps ?? this.stepTimestamps,
    );
  }

  Map<String, dynamic> toMap() => {
        'lessonId': lessonId,
        'completedSteps': completedSteps.toList(),
        'correctQuestions': correctQuestions.toList(),
        'quizTotal': quizTotal,
        'completed': completed,
        'lastStepIndex': lastStepIndex,
        'stepTimestamps':
            stepTimestamps.map((k, v) => MapEntry(k.toString(), v)),
      };

  factory LessonProgress.fromMap(Map<dynamic, dynamic> map) {
    return LessonProgress(
      lessonId: map['lessonId'] as String? ?? '',
      completedSteps: ((map['completedSteps'] as List?) ?? const [])
          .map((e) => (e as num).toInt())
          .toSet(),
      correctQuestions: ((map['correctQuestions'] as List?) ?? const [])
          .map((e) => e.toString())
          .toSet(),
      quizTotal: (map['quizTotal'] as num?)?.toInt() ?? 0,
      completed: map['completed'] as bool? ?? false,
      lastStepIndex: (map['lastStepIndex'] as num?)?.toInt() ?? 0,
      stepTimestamps: ((map['stepTimestamps'] as Map?) ?? const {}).map(
        (k, v) => MapEntry(int.tryParse(k.toString()) ?? 0, v.toString()),
      ),
    );
  }
}
