import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../models/lesson.dart';
import '../api/eazy_concepts_api.dart';
import 'auth_service.dart';
import 'progress_service.dart';

/// Best-effort sync of local progress to the EazyConcepts backend.
class RemoteProgressSync {
  RemoteProgressSync(this._api, this._auth, this._progress);

  final EazyConceptsApi _api;
  final AuthService _auth;
  final ProgressService _progress;

  bool get enabled => AppConfig.useRemoteApi && _auth.isLoggedIn;

  Future<void> recordStep({
    required Lesson lesson,
    required int stepNumber,
    required bool completed,
    required int timeSpentSeconds,
  }) async {
    if (!enabled) return;
    final stepId = lesson.apiStepIdFor(stepNumber);
    if (stepId == null) return;
    try {
      await _api.recordStepProgress(
        stepId: stepId,
        completed: completed,
        timeSpentSeconds: timeSpentSeconds,
      );
    } catch (e) {
      // Don't just drop it — queue it so a transient failure doesn't
      // permanently leave the backend thinking this step (and therefore
      // the lesson) was never completed.
      debugPrint('[progress] recordStep failed for step $stepId, queued for retry: $e');
      await _progress.enqueuePendingStepSync(
        stepId: stepId,
        completed: completed,
        timeSpentSeconds: timeSpentSeconds,
      );
    }
  }

  /// Retries any step-progress pushes that failed earlier. Call
  /// opportunistically (login, app start) so a lesson finished while
  /// offline/flaky eventually reaches the backend instead of staying
  /// "not completed" forever.
  Future<void> flushPendingSteps() async {
    if (!enabled) return;
    for (final pending in _progress.pendingStepSyncs) {
      final stepId = pending['stepId'] as int;
      try {
        await _api.recordStepProgress(
          stepId: stepId,
          completed: pending['completed'] as bool,
          timeSpentSeconds: pending['timeSpentSeconds'] as int,
        );
        await _progress.clearPendingStepSync(stepId);
      } catch (_) {
        // Still unreachable — leave it queued, try again next time.
      }
    }
  }

  Future<Map<String, dynamic>?> submitQuizAnswer({
    required Lesson lesson,
    required int stepNumber,
    required int questionIndex,
    required num selectedAnswer,
  }) async {
    if (!enabled) return null;
    final stepId = lesson.apiStepIdFor(stepNumber);
    if (stepId == null) return null;
    try {
      return await _api.submitQuizAnswer(
        stepId: stepId,
        questionIndex: questionIndex,
        selectedAnswer: selectedAnswer,
      );
    } catch (_) {
      return null;
    }
  }
}
