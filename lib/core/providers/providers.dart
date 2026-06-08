import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/grade_bands.dart';
import '../models/chapter.dart';
import '../models/lesson.dart';
import '../models/module.dart';
import '../models/subject.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../services/content_service.dart';
import '../services/haptic_service.dart';
import '../services/progress_service.dart';

/// The content source. Swap [JsonContentService] for an API-backed
/// implementation in Phase 2 — this is the ONLY line that changes.
final contentServiceProvider = Provider<ContentService>((ref) {
  return JsonContentService();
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

final moduleProvider = FutureProvider.family<Module?, String>((ref, moduleId) {
  return ref.watch(contentServiceProvider).findModule(moduleId);
});

final chapterProvider = FutureProvider.family<Chapter?, String>((ref, chapterId) {
  return ref.watch(contentServiceProvider).findChapter(chapterId);
});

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
// Auth (phone + OTP, local session until API in Phase 2).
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
