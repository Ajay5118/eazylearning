import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../models/lesson.dart';
import '../models/streak.dart';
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

  /// Returns the streak update from this push, if the backend included one
  /// (only sent back when `completed: true`) — lets the caller celebrate a
  /// milestone without this method needing to know about UI.
  Future<StreakUpdate?> recordStep({
    required Lesson lesson,
    required int stepNumber,
    required bool completed,
    required int timeSpentSeconds,
  }) async {
    if (!enabled) return null;
    final stepId = lesson.apiStepIdFor(stepNumber);
    if (stepId == null) {
      // No backend id for this step number — nothing to push, and nothing
      // to queue either (the retry queue is keyed by stepId). This should
      // only happen if the lesson's step-list fetch never got an `id` for
      // this step; surfacing it is the only way to notice that case rather
      // than the step's completion silently never reaching the backend.
      debugPrint(
        '[progress] recordStep: no API step id for lesson ${lesson.id} step $stepNumber — not synced',
      );
      return null;
    }
    try {
      final response = await _api.recordStepProgress(
        stepId: stepId,
        completed: completed,
        timeSpentSeconds: timeSpentSeconds,
      );
      final update = await _mergeStreakFromResponse(response);
      // A successful push is proof connectivity is currently fine — use the
      // moment to drain anything still stuck from an earlier transient
      // failure, instead of only retrying at next login/app-start.
      if (_progress.pendingStepSyncs.isNotEmpty) {
        unawaited(flushPendingSteps());
      }
      return update;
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
      return null;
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
        final response = await _api.recordStepProgress(
          stepId: stepId,
          completed: pending['completed'] as bool,
          timeSpentSeconds: pending['timeSpentSeconds'] as int,
        );
        await _mergeStreakFromResponse(response);
        await _progress.clearPendingStepSync(stepId);
      } catch (_) {
        // Still unreachable — leave it queued, try again next time.
      }
    }
  }

  Future<StreakUpdate?> _mergeStreakFromResponse(
    Map<String, dynamic> response,
  ) async {
    final streakJson = response['streak'];
    if (streakJson is! Map) return null;
    final update = StreakUpdate.fromJson(streakJson.cast<String, dynamic>());
    await _progress.mergeStreakUpdate(update);
    return update;
  }

  /// Fetches the full streak snapshot (weekly calendar, milestone ladder)
  /// for the streak detail screen, caching it locally on success. Also
  /// returns the gain/loss diff against the previously stored streak count,
  /// so the screen can animate it.
  Future<(StreakSummary, StreakChange)?> fetchStreak() async {
    if (!enabled) return null;
    try {
      final summary = await _api.getMyStreak();
      final change = await _progress.mergeStreakSummary(summary);
      return (summary, change);
    } catch (_) {
      return null;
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
    if (stepId == null) {
      debugPrint(
        '[progress] submitQuizAnswer: no API step id for lesson ${lesson.id} step $stepNumber — not synced',
      );
      return null;
    }
    try {
      return await _api.submitQuizAnswer(
        stepId: stepId,
        questionIndex: questionIndex,
        selectedAnswer: selectedAnswer,
      );
    } catch (e) {
      debugPrint('[progress] submitQuizAnswer failed for step $stepId: $e');
      return null;
    }
  }
}
