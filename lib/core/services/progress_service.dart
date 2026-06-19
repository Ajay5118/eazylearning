import 'package:hive_flutter/hive_flutter.dart';

import '../models/lesson.dart';
import '../models/lesson_progress.dart';
import '../utils/grade_band.dart';

/// Local-first persistence for lesson progress, mastery, streaks and settings.
///
/// Backed by Hive in Phase 1. The public API is storage-agnostic so a
/// cloud-sync implementation can be dropped in for Phase 2.
class ProgressService {
  static const String _progressBox = 'progress';
  static const String _settingsBox = 'settings';

  late final Box _progress;
  late final Box _settings;

  Future<void> init() async {
    await Hive.initFlutter();
    _progress = await Hive.openBox(_progressBox);
    _settings = await Hive.openBox(_settingsBox);
  }

  // ---- Settings ---------------------------------------------------------

  bool get soundEnabled => _settings.get('soundEnabled', defaultValue: true) as bool;
  bool get hapticEnabled =>
      _settings.get('hapticEnabled', defaultValue: true) as bool;

  Future<void> setSoundEnabled(bool value) => _settings.put('soundEnabled', value);
  Future<void> setHapticEnabled(bool value) =>
      _settings.put('hapticEnabled', value);

  /// Selected grade used to filter content. Default Class 10.
  String get gradeBand => _settings.get('gradeBand', defaultValue: '10') as String;
  Future<void> setGradeBand(String value) => _settings.put('gradeBand', value);

  /// Parse the band into an inclusive [min, max] grade range.
  (int, int) get gradeRange => parseGradeRange(gradeBand);

  bool isGradeInBand(int grade) => gradeInBand(grade, gradeBand);

  // ---- Streak & totals --------------------------------------------------

  int get streak => _settings.get('streak', defaultValue: 0) as int;
  int get bestStreak => _settings.get('bestStreak', defaultValue: 0) as int;

  String? get lastActiveLessonId => _settings.get('lastLessonId') as String?;

  List<String> get recentLessonIds =>
      ((_settings.get('recentLessons') as List?) ?? const [])
          .map((e) => e.toString())
          .toList();

  /// Records that the student was active today and updates the daily streak.
  Future<void> registerActivityToday() async {
    final today = _dayKey(DateTime.now());
    final last = _settings.get('lastActiveDay') as String?;
    if (last == today) return;

    final yesterday = _dayKey(DateTime.now().subtract(const Duration(days: 1)));
    final newStreak = (last == yesterday) ? streak + 1 : 1;
    await _settings.put('streak', newStreak);
    await _settings.put('lastActiveDay', today);
    if (newStreak > bestStreak) await _settings.put('bestStreak', newStreak);
  }

  String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _touchRecent(String lessonId) async {
    await _settings.put('lastLessonId', lessonId);
    final recent = recentLessonIds..remove(lessonId);
    recent.insert(0, lessonId);
    await _settings.put('recentLessons', recent.take(10).toList());
    await registerActivityToday();
  }

  /// Total stars earned across all lessons (each lesson 0–3).
  int get totalStars =>
      allProgress().values.fold(0, (sum, p) => sum + p.stars);

  int get lessonsCompleted =>
      allProgress().values.where((p) => p.completed).length;

  // ---- Lesson progress --------------------------------------------------

  LessonProgress getLessonProgress(String lessonId) {
    final raw = _progress.get(lessonId);
    if (raw is Map) return LessonProgress.fromMap(raw);
    return LessonProgress(lessonId: lessonId);
  }

  Future<void> _save(LessonProgress p) => _progress.put(p.lessonId, p.toMap());

  /// Record that a step was reached (resume + analytics) without satisfying it.
  Future<LessonProgress> markStepReached(String lessonId, int stepNumber) async {
    final current = getLessonProgress(lessonId);
    final updated = current.copyWith(
      lastStepIndex:
          stepNumber > current.lastStepIndex ? stepNumber : current.lastStepIndex,
    );
    await _save(updated);
    await _touchRecent(lessonId);
    return updated;
  }

  /// Mark a step's unlock condition as satisfied + stamp completion time.
  Future<LessonProgress> markStepComplete(String lessonId, int stepNumber) async {
    final current = getLessonProgress(lessonId);
    final updated = current.copyWith(
      completedSteps: {...current.completedSteps, stepNumber},
      stepTimestamps: {
        ...current.stepTimestamps,
        stepNumber: DateTime.now().toIso8601String(),
      },
      lastStepIndex:
          stepNumber > current.lastStepIndex ? stepNumber : current.lastStepIndex,
    );
    await _save(updated);
    await _touchRecent(lessonId);
    return updated;
  }

  /// Record a single quiz question's outcome. Idempotent per question.
  Future<LessonProgress> recordQuizAnswer({
    required Lesson lesson,
    required int stepNumber,
    required int questionIndex,
    required bool correct,
  }) async {
    final current = getLessonProgress(lesson.id);
    final key = '$stepNumber:$questionIndex';
    final correctSet = {...current.correctQuestions};
    if (correct) correctSet.add(key);

    final updated = current.copyWith(
      correctQuestions: correctSet,
      quizTotal: lesson.totalQuizQuestions,
    );
    await _save(updated);
    return updated;
  }

  /// Finalize the lesson: completion is decided by the mastery threshold.
  Future<LessonProgress> finalizeLesson(Lesson lesson) async {
    final current =
        getLessonProgress(lesson.id).copyWith(quizTotal: lesson.totalQuizQuestions);

    // A lesson is considered complete once every step's unlock condition has
    // been satisfied (the student reached the recap). Mastery is still derived
    // from the quiz score via [masteryThreshold].
    final allStepsSatisfied = lesson.steps
        .every((s) => current.completedSteps.contains(s.stepNumber));

    final passed = current.score >= lesson.masteryThreshold;
    final updated = current.copyWith(completed: allStepsSatisfied || passed);
    await _save(updated);
    return updated;
  }

  Map<String, LessonProgress> allProgress() {
    final out = <String, LessonProgress>{};
    for (final key in _progress.keys) {
      final raw = _progress.get(key);
      if (raw is Map) out[key.toString()] = LessonProgress.fromMap(raw);
    }
    return out;
  }

  /// Lessons started but not yet completed, most recent first.
  List<String> inProgressLessonIds() {
    final all = allProgress();
    final ordered = <String>[];
    for (final id in recentLessonIds) {
      final p = all[id];
      if (p != null && p.started && !p.completed) ordered.add(id);
    }
    // Include any other in-progress lessons not in the recent list.
    for (final entry in all.entries) {
      if (entry.value.started &&
          !entry.value.completed &&
          !ordered.contains(entry.key)) {
        ordered.add(entry.key);
      }
    }
    return ordered;
  }

  Future<void> resetLesson(String lessonId) => _progress.delete(lessonId);
  Future<void> resetAll() => _progress.clear();
}
