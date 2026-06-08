import 'package:flutter_test/flutter_test.dart';

import 'package:eazylearning/core/models/lesson.dart';
import 'package:eazylearning/core/models/lesson_progress.dart';
import 'package:eazylearning/core/utils/lesson_path_logic.dart';

Lesson _lesson(String id) => Lesson(
      id: id,
      title: id,
      grade: 8,
      estimatedMinutes: 5,
      masteryThreshold: 80,
      steps: const [],
    );

LessonProgress _read(Map<String, LessonProgress> data, String id) =>
    data[id] ?? LessonProgress(lessonId: id);

void main() {
  test('first lesson is always unlocked', () {
    final lessons = [_lesson('a'), _lesson('b')];
    final data = <String, LessonProgress>{};
    final lookup = (String id) => _read(data, id);
    expect(isLessonUnlocked(0, lessons, lookup), isTrue);
    expect(isLessonUnlocked(1, lessons, lookup), isFalse);
  });

  test('active lesson is first unlocked incomplete', () {
    final lessons = [_lesson('a'), _lesson('b'), _lesson('c')];
    final data = {
      'a': const LessonProgress(lessonId: 'a', completed: true),
    };
    final lookup = (String id) => _read(data, id);
    expect(activeLessonIndex(lessons, lookup), 1);
  });
}
