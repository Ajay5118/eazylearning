/// Grades offered at sign-up (drives content filtering app-wide).
class GradeBands {
  GradeBands._();

  static const List<String> all = ['6', '7', '8', '9', '10'];

  static const String defaultBand = '8';

  static String label(String grade) => 'Grade $grade';
}
