import '../models/lesson.dart';
import '../models/lesson_progress.dart';
import '../models/lesson_step.dart';

/// Index to open when resuming a lesson (clamped to the unlocked frontier).
///
/// Completed lessons always reopen at step 1 so students can review from the start.
int lessonResumeIndex({
  required Lesson lesson,
  required LessonProgress progress,
  required int frontier,
}) {
  if (progress.completed) return 0;

  if (progress.lastStepIndex <= 0) return 0;
  final idx = lesson.steps.indexWhere((s) => s.stepNumber == progress.lastStepIndex);
  if (idx < 0) return 0;
  return idx.clamp(0, frontier);
}

/// Next lesson in a chapter list, or null if this is the last lesson.
String? nextLessonIdInChapter(List<Lesson> lessons, String currentLessonId) {
  final index = lessons.indexWhere((l) => l.id == currentLessonId);
  if (index < 0 || index >= lessons.length - 1) return null;
  return lessons[index + 1].id;
}

/// Prefer explicit summary link, then the next lesson in the chapter.
String? resolveNextLessonId({
  required Lesson lesson,
  required List<Lesson> chapterLessons,
}) {
  for (final step in lesson.steps) {
    if (step is SummaryStep && step.nextLessonId != null) {
      return step.nextLessonId;
    }
  }
  return nextLessonIdInChapter(chapterLessons, lesson.id);
}
