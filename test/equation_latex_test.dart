import 'package:flutter_test/flutter_test.dart';

import 'package:eazylearning/core/utils/equation_latex.dart';

void main() {
  group('equationToLatex', () {
    test('converts power rule style', () {
      final out = equationToLatex('d/dx ( x^n ) = n x^(n-1)');
      expect(out, contains(r'\frac{d}{dx}'));
      expect(out, contains('x^{n'));
      expect(out, contains('n-1'));
    });

    test('converts pi and superscripts', () {
      final out = equationToLatex('V = π r² h');
      expect(out, contains(r'\pi'));
      expect(out, contains('r^{2}'));
    });
  });

  group('resolveEquationLatex', () {
    test('prefers explicit latex field', () {
      expect(
        resolveEquationLatex(
          latex: r'\frac{d}{dx} x^2 = 2x',
          equation: 'plain text',
        ),
        r'\frac{d}{dx} x^2 = 2x',
      );
    });
  });
}
