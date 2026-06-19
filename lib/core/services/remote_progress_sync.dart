import '../config/app_config.dart';
import '../models/lesson.dart';
import '../api/eazy_concepts_api.dart';
import 'auth_service.dart';

/// Best-effort sync of local progress to the EazyConcepts backend.
class RemoteProgressSync {
  RemoteProgressSync(this._api, this._auth);

  final EazyConceptsApi _api;
  final AuthService _auth;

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
    } catch (_) {
      // Local progress remains source of truth when offline.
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
