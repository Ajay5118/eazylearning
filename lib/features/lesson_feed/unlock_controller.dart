import 'package:flutter/foundation.dart';

import '../../core/models/lesson.dart';
import '../../core/models/lesson_progress.dart';
import '../../core/models/lesson_step.dart';
import '../../core/services/audio_service.dart';
import '../../core/services/haptic_service.dart';
import '../../core/services/progress_service.dart';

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
  })  : _progress = progress,
        _audio = audio,
        _haptic = haptic {
    _state = _progress.getLessonProgress(lesson.id);
    // Re-satisfy steps the student previously cleared so resume works.
    // `completedSteps` (positive entries) holds only *satisfied* step numbers.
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
  }

  final Lesson lesson;
  final ProgressService _progress;
  final AudioService _audio;
  final HapticService _haptic;

  final Set<int> _satisfied = {};
  late LessonProgress _state;

  LessonProgress get progress => _state;

  List<LessonStep> get steps => lesson.steps;

  int _indexOf(int stepNumber) =>
      lesson.steps.indexWhere((s) => s.stepNumber == stepNumber);

  bool isSatisfied(int index) => _satisfied.contains(index);

  /// The furthest index reachable: the length of the satisfied prefix.
  /// Steps `0..frontier` (inclusive) are accessible; the rest are locked.
  int get frontier {
    var i = 0;
    while (i < steps.length && _satisfied.contains(i)) {
      i++;
    }
    return i.clamp(0, steps.length - 1);
  }

  bool isUnlocked(int index) => index <= frontier;

  bool get isFinished =>
      _satisfied.length >= steps.length || _state.completed;

  /// Called when a step scrolls fully into view. Auto-satisfies scroll-gated
  /// steps and plays their reveal feedback.
  Future<void> onStepRevealed(int index) async {
    if (index < 0 || index >= steps.length) return;
    final step = steps[index];

    _haptic.fire(_revealHaptic(step));
    _audio.play(_revealSound(step));

    if (step.unlockCondition == UnlockCondition.scroll) {
      await _satisfy(index, step);
    } else {
      // Record that the student reached this step (not yet satisfied).
      _state = await _progress.markStepReached(lesson.id, step.stepNumber);
    }

    if (index >= steps.length - 1) {
      _state = await _progress.finalizeLesson(lesson);
    }
    notifyListeners();
  }

  /// Called by interaction widgets once the student has meaningfully engaged.
  Future<void> onInteracted(int index) async {
    final step = steps[index];
    if (step.unlockCondition != UnlockCondition.interact) return;
    if (_satisfied.contains(index)) return;
    await _satisfy(index, step);
    notifyListeners();
  }

  /// Tracks which question indices have been resolved (correct or hinted)
  /// per quiz step index, so a quiz set unlocks only when all are resolved.
  final Map<int, Set<int>> _quizResolved = {};

  bool isQuestionResolved(int index, int questionIndex) =>
      _quizResolved[index]?.contains(questionIndex) ?? false;

  /// Answer one question of a quiz step. Returns whether it was correct.
  Future<bool> onQuizAnswered(int index, int questionIndex, double value) async {
    final step = steps[index];
    if (step is! QuizStep) return false;
    if (questionIndex < 0 || questionIndex >= step.questions.length) return false;
    final correct = step.questions[questionIndex].isCorrect(value);

    _state = await _progress.recordQuizAnswer(
      lesson: lesson,
      stepNumber: step.stepNumber,
      questionIndex: questionIndex,
      correct: correct,
    );

    if (correct) {
      _haptic.fire(step.hapticCorrect ?? 'double_burst');
      _audio.play(step.soundCorrect ?? 'chime');
      await _resolveQuestion(index, questionIndex, step);
    } else {
      _haptic.fire(step.hapticWrong ?? 'single_hard');
      _audio.play(step.soundWrong ?? 'thud');
    }
    notifyListeners();
    return correct;
  }

  /// Skip a question via its hint (counts against the score but lets the
  /// student progress through the set).
  Future<void> onQuizHint(int index, int questionIndex) async {
    final step = steps[index];
    if (step is! QuizStep) return;
    await _resolveQuestion(index, questionIndex, step);
    notifyListeners();
  }

  Future<void> _resolveQuestion(int index, int questionIndex, QuizStep step) async {
    final set = _quizResolved.putIfAbsent(index, () => {});
    set.add(questionIndex);
    if (set.length >= step.questions.length && !_satisfied.contains(index)) {
      await _satisfy(index, step);
    }
  }

  Future<void> _satisfy(int index, LessonStep step) async {
    _satisfied.add(index);
    _state = await _progress.markStepComplete(lesson.id, step.stepNumber);

    // Re-evaluate mastery whenever any step is satisfied so completion (and
    // therefore stars) is awarded as soon as the quiz threshold is met —
    // not only when the final summary step is reached.
    _state = await _progress.finalizeLesson(lesson);

    if (index != steps.length - 1) {
      // Unlocking the next step earns a subtle reward.
      _haptic.fire('medium_pulse');
      _audio.play('unlock_chime');
    }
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
    if (step is SummaryStep) return step.sound ?? 'reward_jingle';
    return null;
  }
}
