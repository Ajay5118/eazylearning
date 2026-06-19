/// Grades offered at sign-up (drives content filtering app-wide).
class GradeBands {
  GradeBands._();

  /// Phase 1 launch: Class 10 only.
  /// Re-enable more grades when content is ready:
  /// static const List<String> all = ['6', '7', '8', '9', '10'];
  static const List<String> all = ['10'];

  static const String defaultBand = '10';

  static String label(String grade) {
    if (grade == '10') return 'Class 10';
    return 'Grade $grade';
  }

  /// Production mapping from GET /api/grades/ (when offline or pre-login).
  static const List<Map<String, dynamic>> _apiGrades = [
    // {'id': 3, 'number': 6, 'display_name': 'Grade 6'},
    // {'id': 4, 'number': 7, 'display_name': 'Grade 7'},
    // {'id': 5, 'number': 8, 'display_name': 'Grade 8'},
    // {'id': 6, 'number': 9, 'display_name': 'Grade 9'},
    {'id': 1, 'number': 10, 'display_name': 'Class 10'},
  ];

  static List<Map<String, dynamic>> apiFallbackList() =>
      List<Map<String, dynamic>>.from(_apiGrades);

  /// Keep only grades enabled in [all] (from API or fallback list).
  static List<Map<String, dynamic>> filterEnabledGrades(
    List<Map<String, dynamic>> grades,
  ) {
    final enabled = all.map(int.parse).toSet();
    return grades
        .where((g) => enabled.contains((g['number'] as num).toInt()))
        .toList();
  }

  /// Backend `grade_id` for a grade number (e.g. 10 → 1).
  static int? apiIdForNumber(int gradeNumber) {
    for (final g in _apiGrades) {
      if (g['number'] == gradeNumber) return g['id'] as int;
    }
    return null;
  }

  /// Grade number for a backend `grade_id` (e.g. 1 → 10).
  static int? numberForApiId(int gradeId) {
    for (final g in _apiGrades) {
      if (g['id'] == gradeId) return g['number'] as int;
    }
    return null;
  }
}
