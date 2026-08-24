import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';

import '../../core/models/lesson.dart';
import '../../core/models/lesson_progress.dart';
import '../../core/models/lesson_step.dart';
import '../../core/models/streak.dart';
import '../../core/services/audio_service.dart';
import '../../core/services/haptic_service.dart';
import '../../core/services/progress_service.dart';
import '../../core/services/remote_progress_sync.dart';

/// Drives a single lesson's vertical feed:
///  - tracks which steps have satisfied their unlock condition
///  - exposes the furthest index the student may scroll to (the "frontier")
///  - records progress, quiz results and mastery to [ProgressService]
///  - fires haptic + audio feedback for step events
///
/// Back-scroll is always allowed; only forward motion is gated.
class UnlockController extends ChangeNotifier {
  UnlockController({
    required this.lesson,
    required ProgressService progress,
    required AudioService audio,
    required HapticService haptic,
    RemoteProgressSync? remoteSync,
  }) : _progress = progress,
       _audio = audio,
       _haptic = haptic,
       _remoteSync = remoteSync {
    _state = _progress.getLessonProgress(lesson.id);
    for (final s in lesson.steps) {
      final idx = _indexOf(s.stepNumber);
      if (_state.completedSteps.contains(s.stepNumber)) _satisfied.add(idx);
      if (s is QuizStep) {
        final resolved = <int>{};
        for (var q = 0; q < s.questions.length; q++) {
          if (_state.correctQuestions.contains('${s.stepNumber}:$q')) {
            resolved.add(q);
          }
        }
        if (resolved.isNotEmpty) _quizResolved[idx] = resolved;
      }
    }
    // Snapshot which steps were already done *before* any interaction this
    // session — lets step views tell "just finished live" (show the
    // celebration) apart from "revisiting something already complete"
    // (show a plain recap instead).
    _satisfiedOnOpen.addAll(_satisfied);

    // Self-heal: if this lesson is already complete locally (from this or
    // an earlier session) but a step's original push silently failed
    // before the retry queue existed, the backend can be stuck showing
    // `completed: false` forever with no other trigger to fix it. Opening
    // an already-finished lesson is a free opportunity to catch that up —
    // only once per device though, not on every revisit.
    if (_state.completed && !_progress.hasResyncedLesson(lesson.id)) {
      unawaited(
        _resyncAllSteps().then((_) => _progress.markLessonResynced(lesson.id)),
      );
    }

    // Opening any lesson is also a free chance to drain steps queued from an
    // earlier transient failure (possibly in a *different* lesson) — not
    // gated on this lesson's own completion, and cheap when the queue is
    // already empty.
    unawaited(_remoteSync?.flushPendingSteps());
  }

  Lesson lesson;
  final ProgressService _progress;
  final AudioService _audio;
  final HapticService _haptic;
  final RemoteProgressSync? _remoteSync;

  final Set<int> _satisfied = {};
  final Set<int> _satisfiedOnOpen = {};
  late LessonProgress _state;
  final Map<int, DateTime> _stepEnteredAt = {};

  LessonProgress get progress => _state;

  List<LessonStep> get steps => lesson.steps;

  void updateLesson(Lesson updated) {
    lesson = updated;
    notifyListeners();
  }

  void markStepEntered(int index) {
    _stepEnteredAt[index] = DateTime.now();
  }

  int _indexOf(int stepNumber) =>
      lesson.steps.indexWhere((s) => s.stepNumber == stepNumber);

  bool isSatisfied(int index) => _satisfied.contains(index);

  /// True if [index] was already satisfied before this session started
  /// (i.e. the student is revisiting something they finished earlier),
  /// as opposed to just completing it live right now.
  bool wasSatisfiedOnOpen(int index) => _satisfiedOnOpen.contains(index);

  /// Whether the question at [questionIndex] within the quiz step at
  /// [index] was answered correctly (as opposed to resolved via hint).
  bool isQuestionCorrect(int index, int questionIndex) {
    final step = steps[index];
    if (step is! QuizStep) return false;
    return _state.correctQuestions.contains(
      '${step.stepNumber}:$questionIndex',
    );
  }

  int get frontier {
    var i = 0;
    while (i < steps.length && _satisfied.contains(i)) {
      i++;
    }
    return i.clamp(0, steps.length - 1);
  }

  bool isUnlocked(int index) => index <= frontier;

  bool get isFinished => _satisfied.length >= steps.length || _state.completed;

  Future<void> onStepRevealed(int index) async {
    if (index < 0 || index >= steps.length) return;
    final step = steps[index];
    markStepEntered(index);

    _haptic.fire(_revealHaptic(step));
    _audio.play(_revealSound(step));

    if (step.unlockCondition == UnlockCondition.scroll) {
      await _satisfy(index, step, completed: true);
    } else {
      _state = await _progress.markStepReached(lesson.id, step.stepNumber);
      await _syncStep(step, completed: false);
    }

    if (index >= steps.length - 1) {
      _state = await _progress.finalizeLesson(lesson);
    }
    notifyListeners();
  }

  /// Re-pushes this step's progress with the real time spent on it. Scroll-
  /// unlock steps (theory/video/equation/summary) are otherwise only synced
  /// from [onStepRevealed] — at the instant the student *enters* the step —
  /// so `time_spent_seconds` would always read ~0 without this. The backend
  /// treats `POST /api/progress/` as idempotent ("safe to retry"), so this
  /// re-send just updates the existing record rather than double-counting.
  Future<void> onStepLeft(int index) async {
    if (index < 0 || index >= steps.length) return;
    await _syncStep(steps[index], completed: _satisfied.contains(index));
  }

  Future<void> onInteracted(int index) async {
    final step = steps[index];
    if (step.unlockCondition != UnlockCondition.interact) return;
    if (_satisfied.contains(index)) return;
    await _satisfy(index, step, completed: true);
    notifyListeners();
  }

  final Map<int, Set<int>> _quizResolved = {};

  bool isQuestionResolved(int index, int questionIndex) =>
      _quizResolved[index]?.contains(questionIndex) ?? false;

  Future<bool> onQuizAnswered(
    int index,
    int questionIndex,
    double value,
  ) async {
    final step = steps[index];
    if (step is! QuizStep) return false;
    if (questionIndex < 0 || questionIndex >= step.questions.length) {
      return false;
    }

    var correct = step.questions[questionIndex].isCorrect(value);
    final remote = await _remoteSync?.submitQuizAnswer(
      lesson: lesson,
      stepNumber: step.stepNumber,
      questionIndex: questionIndex,
      selectedAnswer: value,
    );
    if (remote != null && remote['is_correct'] is bool) {
      correct = remote['is_correct'] as bool;
    }

    _state = await _progress.recordQuizAnswer(
      lesson: lesson,
      stepNumber: step.stepNumber,
      questionIndex: questionIndex,
      correct: correct,
    );

    if (correct) {
      _haptic.fire(step.hapticCorrect ?? 'double_burst');
      _audio.play(step.soundCorrect ?? 'correct_answer');
      await _resolveQuestion(index, questionIndex, step);
    } else {
      _haptic.fire(step.hapticWrong ?? 'single_hard');
      _audio.play(step.soundWrong ?? 'wrong_answer');
    }
    notifyListeners();
    return correct;
  }

  Future<void> onQuizHint(int index, int questionIndex) async {
    final step = steps[index];
    if (step is! QuizStep) return;
    await _resolveQuestion(index, questionIndex, step);
    notifyListeners();
  }

  Future<void> _resolveQuestion(
    int index,
    int questionIndex,
    QuizStep step,
  ) async {
    final set = _quizResolved.putIfAbsent(index, () => {});
    set.add(questionIndex);
    if (set.length >= step.questions.length && !_satisfied.contains(index)) {
      await _satisfy(index, step, completed: true);
    }
  }

  Future<void> _satisfy(
    int index,
    LessonStep step, {
    required bool completed,
  }) async {
    _satisfied.add(index);
    _state = await _progress.markStepComplete(lesson.id, step.stepNumber);
    await _syncStep(step, completed: completed);

    final wasCompleted = _state.completed;
    _state = await _progress.finalizeLesson(lesson);
    // The lesson just finished this session — re-push every completed step,
    // not just this one, so any earlier step whose push silently failed
    // (before this session's retry queue could catch it) still reaches the
    // backend once the lesson wraps up.
    if (!wasCompleted && _state.completed) {
      unawaited(
        _resyncAllSteps().then((_) => _progress.markLessonResynced(lesson.id)),
      );
    }

    if (index != steps.length - 1) {
      _haptic.fire('medium_pulse');
      _audio.play('unlock_chime');
    }
  }

  /// Re-pushes `completed: true` for every step already marked complete
  /// locally — a best-effort catch-up so the backend eventually agrees with
  /// local state even if an earlier individual push was lost.
  Future<void> _resyncAllSteps() async {
    if (_remoteSync == null) return;
    for (final step in lesson.steps) {
      if (_state.completedSteps.contains(step.stepNumber)) {
        await _remoteSync.recordStep(
          lesson: lesson,
          stepNumber: step.stepNumber,
          completed: true,
          timeSpentSeconds: 0,
        );
      }
    }
  }

  int _secondsOnStep(int index) {
    final entered = _stepEnteredAt[index];
    if (entered == null) return 0;
    return DateTime.now().difference(entered).inSeconds.clamp(0, 3600);
  }

  Future<void> _syncStep(LessonStep step, {required bool completed}) async {
    final update = await _remoteSync?.recordStep(
      lesson: lesson,
      stepNumber: step.stepNumber,
      completed: completed,
      timeSpentSeconds: _secondsOnStep(_indexOf(step.stepNumber)),
    );
    if (update != null) {
      _lastStreakUpdate = update;
      notifyListeners();
    }
  }

  StreakUpdate? _lastStreakUpdate;

  /// Reads and clears the most recent streak update pushed back from the
  /// backend — lets the feed screen show a one-off milestone celebration
  /// without re-showing it on every rebuild.
  StreakUpdate? consumeStreakUpdate() {
    final update = _lastStreakUpdate;
    _lastStreakUpdate = null;
    return update;
  }

  String? _revealHaptic(LessonStep step) {
    if (step is TheoryStep) return step.haptic ?? 'light_tap';
    if (step is VideoStep) return step.haptic ?? 'light_tap';
    if (step is EquationStep) return step.haptic ?? 'tick_per_token';
    if (step is InteractionStep) return step.haptic;
    if (step is SummaryStep) return step.haptic ?? 'long_rich';
    return 'light_tap';
  }

  String? _revealSound(LessonStep step) {
    if (step is TheoryStep) return step.sound ?? 'whoosh_soft';
    if (step is VideoStep) return step.sound ?? 'whoosh_soft';
    if (step is EquationStep) return step.sound;
    // Lesson-complete jingle plays from the results overlay instead.
    if (step is SummaryStep) return step.sound ?? 'whoosh_soft';
    return null;
  }
}
