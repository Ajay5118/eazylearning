/// Safe reads from Django/DRF JSON where types may not match the app schema.
String? jsonString(dynamic value) {
  if (value == null) return null;
  if (value is String) return value;
  if (value is bool) return null;
  if (value is num) return value.toString();
  return value.toString();
}

String jsonStringOr(dynamic value, [String fallback = '']) {
  final s = jsonString(value);
  if (s == null || s.isEmpty) return fallback;
  return s;
}

int? jsonInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? jsonDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  if (value is bool) return null;
  return null;
}

/// For formula / marker expressions — accept num or string.
String jsonFormulaString(dynamic value, [String fallback = '0']) {
  if (value == null) return fallback;
  if (value is String) return value.isEmpty ? fallback : value;
  if (value is num) return value.toString();
  if (value is bool) return fallback;
  return value.toString();
}
