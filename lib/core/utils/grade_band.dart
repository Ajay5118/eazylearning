/// Parse a grade selection (e.g. `"8"` or legacy `"6-8"`) into an inclusive range.
(int, int) parseGradeRange(String gradeBand) {
  final normalized = gradeBand.trim().replaceAll('–', '-').replaceAll('—', '-');
  final match = RegExp(r'^(\d+)\s*-\s*(\d+)$').firstMatch(normalized);
  if (match != null) {
    return (int.parse(match.group(1)!), int.parse(match.group(2)!));
  }
  final single = int.tryParse(normalized);
  if (single != null) return (single, single);
  return (8, 8);
}

bool gradeInBand(int grade, String band) {
  final (lo, hi) = parseGradeRange(band);
  return grade >= lo && grade <= hi;
}
