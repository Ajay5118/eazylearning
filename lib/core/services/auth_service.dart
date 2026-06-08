import 'package:hive_flutter/hive_flutter.dart';

import '../constants/grade_bands.dart';
import '../models/user_profile.dart';
import 'progress_service.dart';

/// Phase 1 mock auth: phone + 3-digit OTP stored locally in Hive.
/// Replace with API calls in Phase 2 without changing the UI layer.
class AuthService {
  static const String mockPhone = '9999999999';
  static const String mockOtp = '999';

  static const String _boxName = 'auth';

  late final Box _box;
  final ProgressService _progress;

  AuthService(this._progress);

  Future<void> init() async {
    _box = await Hive.openBox(_boxName);
  }

  bool get isLoggedIn => _box.get('isLoggedIn', defaultValue: false) as bool;

  String? get phone => _box.get('phone') as String?;

  UserProfile? get profile {
    final p = phone;
    final name = _box.get('name') as String?;
    final email = _box.get('email') as String?;
    final school = _box.get('schoolName') as String?;
    final pin = _box.get('pinCode') as String?;
    final grade = _box.get('gradeBand') as String?;
    if (p == null ||
        name == null ||
        email == null ||
        school == null ||
        pin == null ||
        grade == null) {
      return null;
    }
    return UserProfile(
      phone: p,
      name: name,
      email: email,
      schoolName: school,
      pinCode: pin,
      gradeBand: grade,
    );
  }

  bool get hasProfile => profile?.isComplete ?? false;

  /// Phase 1: accepts any 10-digit phone for OTP send UI; only [mockPhone] verifies.
  Future<bool> sendOtp(String phone) async {
    return _normalizePhone(phone).length == 10;
  }

  /// Returns true when OTP matches the mock credentials.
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
    await _box.clear();
  }

  String _normalizePhone(String raw) => raw.replaceAll(RegExp(r'\D'), '');

  /// Ensures grade band exists for returning users (migration-safe).
  Future<void> syncGradeToProgress() async {
    final band = profile?.gradeBand ?? GradeBands.defaultBand;
    await _progress.setGradeBand(band);
  }
}
