import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../constants/grade_bands.dart';
import '../models/chapter.dart';
import '../models/content_source.dart';
import '../models/lesson.dart';
import '../models/lesson_step.dart';
import '../models/module.dart';
import '../models/subject.dart';
import '../api/eazy_concepts_api.dart';
import '../services/api_content_service.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../services/content_service.dart';
import '../services/haptic_service.dart';
import '../services/progress_service.dart';
import '../services/remote_progress_sync.dart';

final eazyConceptsApiProvider = Provider<EazyConceptsApi>((ref) {
  final api = ref.watch(authServiceProvider).api;
  if (api == null) {
    throw UnsupportedError('EazyConcepts API is only available when USE_REMOTE_API=true');
  }
  return api;
});

final _jsonContentServiceProvider = Provider<JsonContentService>((ref) {
  return JsonContentService();
});

/// Active catalog source when [AppConfig.useRemoteApi] is true (Learn vs Testing tab).
final contentSourceProvider = StateProvider<ContentSource>(
  (ref) => AppConfig.useRemoteApi ? ContentSource.api : ContentSource.local,
);

/// True when screens should read bundled JSON instead of the API.
final isLocalContentProvider = Provider<bool>((ref) {
  if (!AppConfig.useRemoteApi) return true;
  return ref.watch(contentSourceProvider) == ContentSource.local;
});

final contentServiceProvider = Provider<ContentService>((ref) {
  if (ref.watch(isLocalContentProvider)) {
    return ref.watch(_jsonContentServiceProvider);
  }
  return ApiContentService(
    ref.watch(eazyConceptsApiProvider),
    ref.watch(authServiceProvider),
    ref.watch(progressServiceProvider),
  );
});

final remoteProgressSyncProvider = Provider<RemoteProgressSync>((ref) {
  return RemoteProgressSync(
    ref.watch(eazyConceptsApiProvider),
    ref.watch(authServiceProvider),
    ref.watch(progressServiceProvider),
  );
});

/// These three depend on async initialization, so they are overridden with
/// ready instances in `main()`.
final progressServiceProvider = Provider<ProgressService>((ref) {
  throw UnimplementedError('progressServiceProvider must be overridden');
});

final audioServiceProvider = Provider<AudioService>((ref) {
  throw UnimplementedError('audioServiceProvider must be overridden');
});

final hapticServiceProvider = Provider<HapticService>((ref) {
  throw UnimplementedError('hapticServiceProvider must be overridden');
});

final authServiceProvider = Provider<AuthService>((ref) {
  throw UnimplementedError('authServiceProvider must be overridden');
});

/// Bump this to force progress-dependent screens (kept alive in tabs) to
/// rebuild after a lesson changes local progress.
final progressRefreshProvider = StateProvider<int>((ref) => 0);

/// Whole catalog (all subjects), cached by the content service.
final catalogProvider = FutureProvider<List<Subject>>((ref) {
  return ref.watch(contentServiceProvider).loadCatalog();
});

final lessonProvider = FutureProvider.family<Lesson?, String>((ref, lessonId) {
  return ref.watch(contentServiceProvider).loadLesson(lessonId);
});

final subjectProvider = FutureProvider.family<Subject, String>((ref, subjectId) {
  return ref.watch(contentServiceProvider).loadSubject(subjectId);
});

final chaptersForSubjectProvider =
    FutureProvider.family<List<Chapter>, String>((ref, subjectId) {
  return ref.watch(contentServiceProvider).loadChaptersForSubject(subjectId);
});

final moduleProvider = FutureProvider.family<Module?, String>((ref, moduleId) {
  return ref.watch(contentServiceProvider).findModule(moduleId);
});

final chapterProvider = FutureProvider.family<Chapter?, String>((ref, chapterId) {
  return ref.watch(contentServiceProvider).findChapter(chapterId);
});

final schoolsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  if (!AppConfig.useRemoteApi) return const [];
  try {
    return await ref.watch(eazyConceptsApiProvider).listSchools();
  } catch (_) {
    return const [];
  }
});

final gradesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  if (!AppConfig.useRemoteApi) {
    return GradeBands.apiFallbackList();
  }
  try {
    final rows = await ref.watch(eazyConceptsApiProvider).listGrades();
    final filtered = GradeBands.filterEnabledGrades(rows);
    return filtered.isNotEmpty ? filtered : GradeBands.apiFallbackList();
  } catch (_) {
    return GradeBands.apiFallbackList();
  }
});

Future<LessonStep> loadStepContent(WidgetRef ref, Lesson lesson, int stepNumber) {
  final service = ref.read(contentServiceProvider);
  if (service is ApiContentService) {
    return service.loadStepContent(lesson, stepNumber);
  }
  return Future.value(lesson.steps.firstWhere((s) => s.stepNumber == stepNumber));
}

// ---------------------------------------------------------------------------
// Settings (sound / haptic toggles + selected grade band).
// ---------------------------------------------------------------------------

class SettingsState {
  const SettingsState({
    required this.soundEnabled,
    required this.hapticEnabled,
    required this.gradeBand,
  });

  final bool soundEnabled;
  final bool hapticEnabled;
  final String gradeBand;

  SettingsState copyWith({
    bool? soundEnabled,
    bool? hapticEnabled,
    String? gradeBand,
  }) =>
      SettingsState(
        soundEnabled: soundEnabled ?? this.soundEnabled,
        hapticEnabled: hapticEnabled ?? this.hapticEnabled,
        gradeBand: gradeBand ?? this.gradeBand,
      );
}

class SettingsController extends StateNotifier<SettingsState> {
  SettingsController(this._progress, this._audio, this._haptic)
      : super(SettingsState(
          soundEnabled: _progress.soundEnabled,
          hapticEnabled: _progress.hapticEnabled,
          gradeBand: _progress.gradeBand,
        )) {
    _audio.setEnabled(state.soundEnabled);
    _haptic.setEnabled(state.hapticEnabled);
  }

  final ProgressService _progress;
  final AudioService _audio;
  final HapticService _haptic;

  /// Available grade bands (selected at sign-up).
  static List<String> get bands => GradeBands.all;

  Future<void> toggleSound(bool value) async {
    await _progress.setSoundEnabled(value);
    _audio.setEnabled(value);
    state = state.copyWith(soundEnabled: value);
  }

  Future<void> toggleHaptic(bool value) async {
    await _progress.setHapticEnabled(value);
    _haptic.setEnabled(value);
    state = state.copyWith(hapticEnabled: value);
  }

  Future<void> setGradeBand(String value) async {
    await _progress.setGradeBand(value);
    state = state.copyWith(gradeBand: value);
  }

  void refreshFromStorage() {
    state = SettingsState(
      soundEnabled: _progress.soundEnabled,
      hapticEnabled: _progress.hapticEnabled,
      gradeBand: _progress.gradeBand,
    );
    _audio.setEnabled(state.soundEnabled);
    _haptic.setEnabled(state.hapticEnabled);
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsController, SettingsState>((ref) {
  return SettingsController(
    ref.watch(progressServiceProvider),
    ref.watch(audioServiceProvider),
    ref.watch(hapticServiceProvider),
  );
});

// ---------------------------------------------------------------------------
// Auth session.
// ---------------------------------------------------------------------------

class AuthControllerState {
  const AuthControllerState({
    required this.isLoggedIn,
    required this.hasProfile,
  });

  final bool isLoggedIn;
  final bool hasProfile;
}

class AuthController extends StateNotifier<AuthControllerState> {
  AuthController(this._auth)
      : super(AuthControllerState(
          isLoggedIn: _auth.isLoggedIn,
          hasProfile: _auth.hasProfile,
        ));

  final AuthService _auth;

  void refresh() {
    state = AuthControllerState(
      isLoggedIn: _auth.isLoggedIn,
      hasProfile: _auth.hasProfile,
    );
  }

  Future<void> logout() async {
    await _auth.logout();
    refresh();
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthControllerState>((ref) {
  return AuthController(ref.watch(authServiceProvider));
});
