const subscriptDigits = {
  '₀': '0',
  '₁': '1',
  '₂': '2',
  '₃': '3',
  '₄': '4',
  '₅': '5',
  '₆': '6',
  '₇': '7',
  '₈': '8',
  '₉': '9',
};

/// Parses a chemical formula written with unicode subscripts (e.g. "Fe₃O₄")
/// into element → atom-count (e.g. {Fe: 3, O: 4}). Ignores charges and
/// parentheses groups — not needed for the plain molecular formulas these
/// exercises use.
Map<String, int> parseFormulaAtoms(String formula) {
  final counts = <String, int>{};
  final matches = RegExp(r'([A-Z][a-z]?)((?:[₀-₉])*)').allMatches(formula);
  for (final m in matches) {
    final element = m.group(1);
    if (element == null || element.isEmpty) continue;
    final subs = m.group(2) ?? '';
    final digits = subs.split('').map((c) => subscriptDigits[c] ?? '').join();
    final count = digits.isEmpty ? 1 : int.parse(digits);
    counts[element] = (counts[element] ?? 0) + count;
  }
  return counts;
}

/// The first element that appears in a formula (e.g. "H" for "H₂O", "Fe" for
/// "Fe₃O₄") — used to pick a representative colour/matching key for a whole
/// molecule term.
String? primaryElement(String formula) {
  final match = RegExp(r'[A-Z][a-z]?').firstMatch(formula);
  return match?.group(0);
}
