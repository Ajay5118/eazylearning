import 'package:eazylearning/core/models/lesson.dart';
import 'package:eazylearning/core/models/lesson_progress.dart';
import 'package:eazylearning/core/models/lesson_step.dart';
import 'package:eazylearning/core/utils/lesson_navigation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lessonResumeIndex opens at last reached step', () {
    final lesson = Lesson(
      id: '1',
      title: 'Test',
      grade: 8,
      estimatedMinutes: 5,
      masteryThreshold: 80,
      steps: [
        for (var i = 1; i <= 5; i++)
          TheoryStep(
            stepNumber: i,
            unlockCondition: UnlockCondition.scroll,
            title: 'Step $i',
            body: 'Body',
          ),
      ],
    );
    final progress = const LessonProgress(lessonId: '1', lastStepIndex: 3);

    expect(
      lessonResumeIndex(lesson: lesson, progress: progress, frontier: 4),
      2,
    );
  });

  test('lessonResumeIndex opens at step 1 when lesson is completed', () {
    final lesson = Lesson(
      id: '1',
      title: 'Test',
      grade: 8,
      estimatedMinutes: 5,
      masteryThreshold: 80,
      steps: [
        for (var i = 1; i <= 5; i++)
          TheoryStep(
            stepNumber: i,
            unlockCondition: UnlockCondition.scroll,
            title: 'Step $i',
            body: 'Body',
          ),
      ],
    );
    const progress = LessonProgress(
      lessonId: '1',
      lastStepIndex: 5,
      completed: true,
    );

    expect(
      lessonResumeIndex(lesson: lesson, progress: progress, frontier: 4),
      0,
    );
  });

  test('nextLessonIdInChapter returns following lesson', () {
    final lessons = [
      Lesson(id: '10', title: 'A', grade: 8, estimatedMinutes: 5, masteryThreshold: 80, steps: const []),
      Lesson(id: '11', title: 'B', grade: 8, estimatedMinutes: 5, masteryThreshold: 80, steps: const []),
    ];

    expect(nextLessonIdInChapter(lessons, '10'), '11');
    expect(nextLessonIdInChapter(lessons, '11'), isNull);
  });
}
