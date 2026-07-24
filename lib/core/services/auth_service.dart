import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../api/eazy_concepts_api.dart';
import '../config/app_config.dart';
import '../constants/grade_bands.dart';
import '../models/user_profile.dart';
import '../network/api_client.dart';
import 'google_sign_in_service.dart';
import 'progress_service.dart';

/// Auth against EazyConcepts JWT API (phone + password), with local mock fallback.
class AuthService {
  static const String mockPhone = '9999999999';
  static const String mockOtp = '999';

  static const String _boxName = 'auth';

  late final Box _box;
  final ProgressService _progress;

  ApiClient? client;
  EazyConceptsApi? api;

  AuthService(this._progress);

  Future<void> init() async {
    _box = await Hive.openBox(_boxName);

    if (AppConfig.useRemoteApi) {
      client = ApiClient(
        readAccessToken: () => accessToken,
        writeTokens: _saveTokens,
        refreshAccessToken: _refreshAccess,
      );
      api = EazyConceptsApi(client!);
      client!.setRefreshToken(refreshToken);
    }
  }

  bool get isLoggedIn {
    if (AppConfig.useRemoteApi) {
      return accessToken != null && accessToken!.isNotEmpty;
    }
    return _box.get('isLoggedIn', defaultValue: false) as bool;
  }

  String? get phone => _box.get('phone') as String?;
  String? get accessToken => _box.get('access_token') as String?;
  String? get refreshToken => _box.get('refresh_token') as String?;

  UserProfile? get profile {
    final p = phone;
    final name = _box.get('name') as String?;
    final email = _box.get('email') as String?;
    final school = _box.get('schoolName') as String?;
    final pin = _box.get('pinCode') as String?;
    final grade = _box.get('gradeBand') as String?;
    final gradeId = (_box.get('gradeId') as num?)?.toInt();
    final schoolId = (_box.get('schoolId') as num?)?.toInt();
    if (p == null || name == null || grade == null) return null;
    return UserProfile(
      phone: p,
      name: name,
      email: email ?? '',
      schoolName: school ?? '',
      pinCode: pin ?? '',
      gradeBand: grade,
      gradeId: gradeId,
      schoolId: schoolId,
    );
  }

  bool get hasProfile => profile?.isComplete ?? false;

  Future<void> login(String phone, String password) async {
    if (!AppConfig.useRemoteApi || api == null) {
      throw UnsupportedError('Remote login requires USE_REMOTE_API=true');
    }
    final normalized = _normalizePhone(phone);
    final res = await api!.login(phone: normalized, password: password);
    await _saveTokens(
      res['access'] as String,
      res['refresh'] as String,
    );
    await _loadProfileFromApi();
  }

  /// Sign in with Google — requires backend `/api/auth/google/` and [AppConfig.isGoogleSignInConfigured].
  Future<void> loginWithGoogle() async {
    if (!AppConfig.useRemoteApi || api == null) {
      throw UnsupportedError('Google login requires USE_REMOTE_API=true');
    }
    if (!AppConfig.isGoogleSignInConfigured) {
      throw UnsupportedError(
        'Set ENABLE_GOOGLE_SIGN_IN=true and GOOGLE_SERVER_CLIENT_ID',
      );
    }

    final idToken = await GoogleSignInService.signInForIdToken();
    if (idToken == null) return;

    final res = await api!.loginWithGoogle(idToken: idToken);
    await _saveTokens(
      res['access'] as String,
      res['refresh'] as String,
    );
    await _loadProfileFromApi();
  }

  Future<void> registerStudent({
    required String phone,
    required String password,
    required String fullName,
    required int gradeId,
    int? schoolId,
    String? pincode,
    String? email,
  }) async {
    if (!AppConfig.useRemoteApi || api == null) {
      throw UnsupportedError('Remote register requires USE_REMOTE_API=true');
    }
    final normalized = _normalizePhone(phone);
    await api!.registerStudent(
      phone: normalized,
      fullName: fullName,
      password: password,
      gradeId: gradeId,
      schoolId: schoolId,
      pincode: pincode,
      email: email,
    );
    await login(normalized, password);
  }

  Future<void> _saveTokens(String access, String refresh) async {
    await _box.put('access_token', access);
    await _box.put('refresh_token', refresh);
    await _box.put('isLoggedIn', true);
    client?.setRefreshToken(refresh);
    // TEMP debug — remove before committing.
    debugPrint('[auth] access_token: $access');
    debugPrint('[auth] refresh_token: $refresh');
  }

  Future<String?> _refreshAccess(String refresh) async {
    final res = await api!.refreshToken(refresh);
    final access = res['access'] as String?;
    if (access != null) {
      await _box.put('access_token', access);
    }
    return access;
  }

  Future<void> _loadProfileFromApi() async {
    final p = await api!.getProfile();
    await _box.put('phone', p['phone']?.toString() ?? '');
    await _box.put('name', p['full_name']?.toString() ?? '');
    await _box.put('email', p['email']?.toString() ?? '');
    await _box.put('pinCode', p['pincode']?.toString() ?? '');

    final school = p['school'];
    if (school is Map) {
      await _box.put('schoolName', school['name']?.toString() ?? '');
      await _box.put('schoolId', (school['id'] as num?)?.toInt());
    }

    final profile = p['profile'];
    if (profile is Map) {
      final grade = profile['grade'];
      if (grade is Map) {
        final number = (grade['number'] as num?)?.toInt();
        final id = (grade['id'] as num?)?.toInt();
        if (number != null) {
          await _box.put('gradeBand', number.toString());
          await _progress.setGradeBand(number.toString());
        }
        if (id != null) await _box.put('gradeId', id);
      }
    }
  }

  Future<bool> sendOtp(String phone) async {
    return _normalizePhone(phone).length == 10;
  }

  Future<bool> verifyOtp(String phone, String otp) async {
    final normalized = _normalizePhone(phone);
    if (normalized != mockPhone || otp.trim() != mockOtp) return false;
    await _box.put('phone', normalized);
    await _box.put('isLoggedIn', true);
    return true;
  }

  Future<void> completeSignup({
    required String name,
    required String email,
    required String schoolName,
    required String pinCode,
    required String gradeBand,
  }) async {
    if (phone == null) {
      throw StateError('Cannot sign up without a verified phone number');
    }
    await _box.put('name', name.trim());
    await _box.put('email', email.trim());
    await _box.put('schoolName', schoolName.trim());
    await _box.put('pinCode', pinCode.trim());
    await _box.put('gradeBand', gradeBand);
    await _progress.setGradeBand(gradeBand);
  }

  Future<void> logout() async {
    if (AppConfig.isGoogleSignInConfigured) {
      await GoogleSignInService.signOut();
    }
    if (AppConfig.useRemoteApi) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    await _box.clear();
    client?.setRefreshToken(null);
  }

  String _normalizePhone(String raw) => raw.replaceAll(RegExp(r'\D'), '');

  Future<void> syncGradeToProgress() async {
    final band = profile?.gradeBand ?? GradeBands.defaultBand;
    await _progress.setGradeBand(band);
  }

  /// Pulls the backend's aggregate `lessons_completed` total and merges it
  /// into local storage — so Home screen stats show real progress right
  /// after login on a fresh device/install, instead of 0 until every
  /// subject/chapter has been individually browsed into (which is what
  /// actually restores exact per-lesson resume state).
  Future<void> syncServerProgress() async {
    if (!AppConfig.useRemoteApi || api == null) return;
    try {
      final summary = await api!.myProgressSummary();
      final lessonsCompleted = (summary['lessons_completed'] as num?)?.toInt();
      if (lessonsCompleted != null) {
        await _progress.mergeServerLessonsCompleted(lessonsCompleted);
      }
    } catch (_) {
      // Local totals remain source of truth when this is unavailable.
    }
  }
}
