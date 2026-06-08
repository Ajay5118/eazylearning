import 'package:flutter/foundation.dart';

@immutable
class UserProfile {
  const UserProfile({
    required this.phone,
    required this.name,
    required this.email,
    required this.schoolName,
    required this.pinCode,
    required this.gradeBand,
  });

  final String phone;
  final String name;
  final String email;
  final String schoolName;
  final String pinCode;
  final String gradeBand;

  bool get isComplete =>
      phone.isNotEmpty &&
      name.isNotEmpty &&
      email.isNotEmpty &&
      schoolName.isNotEmpty &&
      pinCode.isNotEmpty &&
      gradeBand.isNotEmpty;
}
