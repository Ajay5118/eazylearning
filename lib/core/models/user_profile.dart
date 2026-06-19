import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

@immutable
class UserProfile {
  const UserProfile({
    required this.phone,
    required this.name,
    required this.email,
    required this.schoolName,
    required this.pinCode,
    required this.gradeBand,
    this.gradeId,
    this.schoolId,
  });

  final String phone;
  final String name;
  final String email;
  final String schoolName;
  final String pinCode;
  final String gradeBand;
  final int? gradeId;
  final int? schoolId;

  bool get isComplete {
    if (phone.isEmpty || name.isEmpty || gradeBand.isEmpty) return false;
    if (AppConfig.useRemoteApi) return gradeId != null;
    return schoolName.isNotEmpty && pinCode.isNotEmpty;
  }
}
