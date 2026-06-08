/// Converts JSON-friendly equation strings to valid LaTeX for [Math.tex].
String equationToLatex(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return r'{}';

  // Already looks like raw LaTeX (has backslash commands).
  if (RegExp(r'\\[a-zA-Z]').hasMatch(s)) return s;

  // Unicode subscripts → LaTeX subscripts.
  const subMap = {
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
  for (final e in subMap.entries) {
    s = s.replaceAll(e.key, '_{${e.value}}');
  }

  // Unicode superscripts.
  const supMap = {
    '²': '2',
    '³': '3',
    '⁴': '4',
    '⁵': '5',
  };
  for (final e in supMap.entries) {
    s = s.replaceAll(e.key, '^{${e.value}}');
  }

  // Named phrase replacements (longest first).
  const phrases = {
    'limit of Δy / Δx': r'\lim_{h \to 0} \frac{\Delta y}{\Delta x}',
    'speed = distance / time':
        r'\text{speed} = \frac{\text{distance}}{\text{time}}',
    'fraction = numerator / denominator':
        r'\text{fraction} = \frac{\text{numerator}}{\text{denominator}}',
  };
  for (final e in phrases.entries) {
    s = s.replaceAll(e.key, e.value);
  }

  // Symbols.
  s = s
      .replaceAll('Δ', r'\Delta ')
      .replaceAll('π', r'\pi ')
      .replaceAll('θ', r'\theta ')
      .replaceAll('Ω', r'\Omega ')
      .replaceAll('·', r' \cdot ')
      .replaceAll('×', r' \times ')
      .replaceAll('−', '-');

  // d/dx ( ... ) → \frac{d}{dx}\left( ... \right)
  s = s.replaceAllMapped(
    RegExp(r'd/dx\s*\(\s*([^)]+)\s*\)'),
    (m) => r'\frac{d}{dx}\left(' + m.group(1)! + r'\right)',
  );
  s = s.replaceAllMapped(
    RegExp(r"d/dx\s+f\(g\(x\)\)"),
    (_) => r"\frac{d}{dx} f(g(x))",
  );

  // R_series, R_eq, I₁ style identifiers.
  s = s.replaceAllMapped(
    RegExp(r'([A-Za-z])_(\{?\d+\}?|\w+)'),
    (m) => '${m.group(1)}_{${m.group(2)!.replaceAll(RegExp(r'[{}]'), '')}}',
  );
  s = s.replaceAll('R_series', r'R_{\text{series}}');
  s = s.replaceAll('R_eq', r'R_{\text{eq}}');
  s = s.replaceAll('I₁', r'I_1');
  s = s.replaceAll('I₂', r'I_2');
  s = s.replaceAll('I₃', r'I_3');
  s = s.replaceAll('R₁', r'R_1');
  s = s.replaceAll('R₂', r'R_2');

  // x^n and x^(n-1) style powers.
  s = s.replaceAllMapped(
    RegExp(r'(\w)\^(\([^)]+\)|[\w-]+)'),
    (m) {
      var exp = m.group(2)!;
      if (exp.startsWith('(') && exp.endsWith(')')) {
        exp = exp.substring(1, exp.length - 1);
      }
      return '${m.group(1)}^{$exp}';
    },
  );
  s = s.replaceAllMapped(
    RegExp(r'(\w)\^(\w)'),
    (m) => '${m.group(1)}^{${m.group(2)}}',
  );

  // ( 1 / 3 ) → \frac{1}{3}
  s = s.replaceAllMapped(
    RegExp(r'\(\s*(\d+)\s*/\s*(\d+)\s*\)'),
    (m) => r'\frac{${m.group(1)}}{${m.group(2)}}',
  );

  // a / b fractions (simple numeric or single-token).
  s = s.replaceAllMapped(
    RegExp(r'(\d+)\s*/\s*(\d+)'),
    (m) => r'\frac{${m.group(1)}}{${m.group(2)}}',
  );
  s = s.replaceAllMapped(
    RegExp(r'1\s*/\s*R'),
    (_) => r'\frac{1}{R}',
  );

  // sin( 2θ ) → \sin(2\theta)
  s = s.replaceAllMapped(
    RegExp(r'sin\s*\(\s*2\s*\\theta\s*\)', caseSensitive: false),
    (_) => r'\sin(2\theta)',
  );
  s = s.replaceAllMapped(
    RegExp(r'sin\s*\(\s*2θ\s*\)', caseSensitive: false),
    (_) => r'\sin(2\theta)',
  );

  // V = I R → V = IR (or with cdot)
  s = s.replaceAllMapped(
    RegExp(r'=\s*I\s+R\b'),
    (_) => r'= I R',
  );

  // Clean double spaces.
  s = s.replaceAll(RegExp(r'  +'), ' ').trim();

  return s;
}

/// Resolved LaTeX for an equation step: explicit [latex] wins, else convert.
String resolveEquationLatex({String? latex, required String equation}) {
  if (latex != null && latex.trim().isNotEmpty) return latex.trim();
  return equationToLatex(equation);
}
