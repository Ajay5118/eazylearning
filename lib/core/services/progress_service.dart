import 'package:hive_flutter/hive_flutter.dart';

import '../models/lesson.dart';
import '../models/lesson_progress.dart';
import '../models/streak.dart';
import '../utils/grade_band.dart';

/// Local-first persistence for lesson progress, mastery, streaks and settings.
///
/// Backed by Hive in Phase 1. The public API is storage-agnostic so a
/// cloud-sync implementation can be dropped in for Phase 2.
class ProgressService {
  static const String _progressBox = 'progress';
  static const String _settingsBox = 'settings';
  static const String _pendingSyncBox = 'pending_step_sync';

  late final Box _progress;
  late final Box _settings;
  late final Box _pendingSync;

  Future<void> init() async {
    await Hive.initFlutter();
    _progress = await Hive.openBox(_progressBox);
    _settings = await Hive.openBox(_settingsBox);
    _pendingSync = await Hive.openBox(_pendingSyncBox);
  }

  // ---- Pending remote step syncs (retry queue) ---------------------------
  //
  // `POST /api/progress/` can fail transiently (network hiccup, momentary
  // auth issue). Without a retry, a single failed push permanently leaves
  // the backend showing that step — and therefore the whole lesson — as
  // not completed, even though the student genuinely finished it locally.
  // Keyed by stepId, so a later push for the same step just overwrites the
  // queued one rather than sending stale/duplicate state.

  Future<void> enqueuePendingStepSync({
    required int stepId,
    required bool completed,
    required int timeSpentSeconds,
  }) {
    return _pendingSync.put('$stepId', {
      'stepId': stepId,
      'completed': completed,
      'timeSpentSeconds': timeSpentSeconds,
    });
  }

  Future<void> clearPendingStepSync(int stepId) =>
      _pendingSync.delete('$stepId');

  List<Map<String, dynamic>> get pendingStepSyncs => _pendingSync.values
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();

  // ---- One-time resync guard ---------------------------------------------

  /// Whether [lessonId] has already had a full step-completion resync
  /// pushed to the backend (see `UnlockController._resyncAllSteps`) — so
  /// reopening an already-finished lesson doesn't re-push every step on
  /// every visit, just the first time this device catches it up.
  bool hasResyncedLesson(String lessonId) {
    final ids = (_settings.get('resyncedLessonIds') as List?) ?? const [];
    return ids.contains(lessonId);
  }

  Future<void> markLessonResynced(String lessonId) async {
    final ids = ((_settings.get('resyncedLessonIds') as List?) ?? const [])
        .map((e) => e.toString())
        .toSet()
      ..add(lessonId);
    await _settings.put('resyncedLessonIds', ids.toList());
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

  /// True if the student already opened / progressed a lesson today.
  bool get wasActiveToday {
    final today = _dayKey(DateTime.now());
    return (_settings.get('lastActiveDay') as String?) == today;
  }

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

  /// Total streak bonus points earned (milestones + daily points), as
  /// tracked by the backend.
  int get streakBonusPoints =>
      _settings.get('streakBonusPoints', defaultValue: 0) as int;

  /// Cached `GET /api/streak/me/` snapshot, so the streak detail screen has
  /// something to show instantly (and offline) before/without a fresh fetch.
  Map<String, dynamic>? get cachedStreakSummary =>
      (_settings.get('streakSummary') as Map?)?.cast<String, dynamic>();

  /// Applied after `POST /api/progress/` returns a `streak` update — reflects
  /// exactly what changed by finishing that one step. Unlike lesson-
  /// completion progress, the backend owns calendar-day streak/reset logic,
  /// so [current] genuinely can drop (a missed day resets it) — this
  /// replaces local state outright rather than only ratcheting upward.
  Future<void> mergeStreakUpdate(StreakUpdate update) async {
    await _settings.put('streak', update.currentStreak);
    if (update.longestStreak > bestStreak) {
      await _settings.put('bestStreak', update.longestStreak);
    }
    if (update.bonusPointsAwarded > 0) {
      await _settings.put(
        'streakBonusPoints',
        streakBonusPoints + update.bonusPointsAwarded,
      );
    }
  }

  /// Applied after `GET /api/streak/me/` — the authoritative full snapshot,
  /// so values are overwritten outright rather than accumulated. Returns the
  /// gain/loss diff against whatever streak count was stored before this
  /// fetch, so the caller can animate it.
  Future<StreakChange> mergeStreakSummary(StreakSummary summary) async {
    final previous = streak;
    await _settings.put('streak', summary.currentStreak);
    if (summary.longestStreak > bestStreak) {
      await _settings.put('bestStreak', summary.longestStreak);
    }
    await _settings.put('streakBonusPoints', summary.streakBonusPoints);
    await _settings.put('streakSummary', summary.toJson());
    return StreakChange(previous: previous, current: summary.currentStreak);
  }

  Future<void> _touchRecent(String lessonId) async {
    await _settings.put('lastLessonId', lessonId);
    final recent = recentLessonIds..remove(lessonId);
    recent.insert(0, lessonId);
    await _settings.put('recentLessons', recent.take(10).toList());
    await registerActivityToday();
  }

  /// Total stars earned across all lessons (each lesson 0–3). Only reflects
  /// lessons whose progress has been merged locally (i.e. subjects/chapters
  /// the student has browsed into this session/device) — the backend's
  /// aggregate summary has no per-lesson star breakdown to backstop this
  /// with, unlike [lessonsCompleted] below.
  int get totalStars =>
      allProgress().values.fold(0, (sum, p) => sum + p.stars);

  /// Backend's exact `lessons_completed` total (from `/api/progress/me/`),
  /// merged in via [mergeServerLessonsCompleted] right after login/app
  /// start. Never regresses: always the higher of what's locally known vs
  /// what the server last reported.
  int get _serverLessonsCompleted =>
      _settings.get('serverLessonsCompleted', defaultValue: 0) as int;

  Future<void> mergeServerLessonsCompleted(int count) async {
    if (count > _serverLessonsCompleted) {
      await _settings.put('serverLessonsCompleted', count);
    }
  }

  /// The higher of what's stored locally (from lessons actually browsed
  /// into on this device) and the backend's aggregate total — so a fresh
  /// install/new device shows real progress immediately at login instead
  /// of 0 until every chapter has been revisited.
  int get lessonsCompleted {
    final local = allProgress().values.where((p) => p.completed).length;
    return local > _serverLessonsCompleted ? local : _serverLessonsCompleted;
  }

  // ---- Lesson progress --------------------------------------------------

  LessonProgress getLessonProgress(String lessonId) {
    final raw = _progress.get(lessonId);
    if (raw is Map) return LessonProgress.fromMap(raw);
    return LessonProgress(lessonId: lessonId);
  }

  Future<void> _save(LessonProgress p) => _progress.put(p.lessonId, p.toMap());

  /// Merges progress pulled from the backend (`listLessons`' per-lesson
  /// `user_progress`) into local storage — restores resume position on a
  /// fresh device/login, where local Hive storage otherwise has no history
  /// at all. Only ever moves state forward: unions completed step numbers,
  /// takes the higher `lastStepIndex`/`quizTotal`, and OR's the `completed`
  /// flag, so it can never overwrite further-along local progress (e.g. from
  /// play that hasn't synced up yet) with older server data.
  Future<LessonProgress> mergeRemoteLessonProgress(LessonProgress remote) async {
    final current = getLessonProgress(remote.lessonId);
    final updated = current.copyWith(
      completedSteps: {...current.completedSteps, ...remote.completedSteps},
      correctQuestions: {...current.correctQuestions, ...remote.correctQuestions},
      quizTotal: remote.quizTotal > current.quizTotal ? remote.quizTotal : current.quizTotal,
      lastStepIndex: remote.lastStepIndex > current.lastStepIndex
          ? remote.lastStepIndex
          : current.lastStepIndex,
      completed: current.completed || remote.completed,
    );
    await _save(updated);
    if (updated.started) await _touchRecent(remote.lessonId);
    return updated;
  }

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
  ///
  /// This runs after *every* step (not just the last), so `completed` is a
  /// one-way ratchet: once true, it stays true. Without that, a lesson that
  /// legitimately finished could flip back to "in progress" (and reappear
  /// under Continue Learning) if this recomputes with a momentarily lower
  /// score — e.g. `quizTotal` shifting as more quiz content lazy-loads.
  Future<LessonProgress> finalizeLesson(Lesson lesson) async {
    final current =
        getLessonProgress(lesson.id).copyWith(quizTotal: lesson.totalQuizQuestions);

    // A lesson is considered complete once every step's unlock condition has
    // been satisfied (the student reached the recap). Mastery is still derived
    // from the quiz score via [masteryThreshold].
    final allStepsSatisfied = lesson.steps
        .every((s) => current.completedSteps.contains(s.stepNumber));

    final passed = current.score >= lesson.masteryThreshold;
    final updated = current.copyWith(
      completed: current.completed || allStepsSatisfied || passed,
    );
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
