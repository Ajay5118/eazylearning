import '../models/lesson.dart';
import '../models/lesson_progress.dart';
import '../services/progress_service.dart';

typedef LessonProgressLookup = LessonProgress Function(String lessonId);

/// Which lesson on a chapter path is unlocked, active, or done.
class LessonPathState {
  const LessonPathState({
    required this.unlocked,
    required this.completed,
    required this.active,
    required this.stars,
  });

  final bool unlocked;
  final bool completed;
  final bool active;
  final int stars;
}

// Lesson locking removed — every lesson on the path is reachable regardless
// of whether earlier ones are complete.
bool isLessonUnlocked(
  int index,
  List<Lesson> lessons,
  LessonProgressLookup lookup,
) =>
    true;

int activeLessonIndex(List<Lesson> lessons, LessonProgressLookup lookup) {
  for (var i = 0; i < lessons.length; i++) {
    if (isLessonUnlocked(i, lessons, lookup) &&
        !lookup(lessons[i].id).completed) {
      return i;
    }
  }
  return lessons.isEmpty ? 0 : lessons.length - 1;
}

LessonPathState lessonPathStateFor(
  int index,
  List<Lesson> lessons,
  LessonProgressLookup lookup,
  int activeIndex,
) {
  final lp = lookup(lessons[index].id);
  return LessonPathState(
    unlocked: isLessonUnlocked(index, lessons, lookup),
    completed: lp.completed,
    active: index == activeIndex,
    stars: lp.stars,
  );
}

bool isPathSegmentActive(
  int fromIndex,
  List<Lesson> lessons,
  LessonProgressLookup lookup,
  int activeIndex,
) {
  final from = lessonPathStateFor(fromIndex, lessons, lookup, activeIndex);
  final to = lessonPathStateFor(fromIndex + 1, lessons, lookup, activeIndex);
  return from.completed || from.active || to.active;
}

/// Convenience wrappers that read from [ProgressService].
LessonPathState lessonPathState(
  int index,
  List<Lesson> lessons,
  ProgressService progress,
) {
  final active = activeLessonIndex(
    lessons,
    progress.getLessonProgress,
  );
  return lessonPathStateFor(
    index,
    lessons,
    progress.getLessonProgress,
    active,
  );
}

bool isPathSegmentActiveWithProgress(
  int fromIndex,
  List<Lesson> lessons,
  ProgressService progress,
) {
  final active = activeLessonIndex(
    lessons,
    progress.getLessonProgress,
  );
  return isPathSegmentActive(
    fromIndex,
    lessons,
    progress.getLessonProgress,
    active,
  );
}
