import 'package:flutter_test/flutter_test.dart';

import 'package:eazylearning/core/utils/formula.dart';

void main() {
  group('Formula evaluator', () {
    test('evaluates cylinder volume PI * r * r * h', () {
      final f = Formula.parse('PI * r * r * h');
      final v = f.evaluate({'r': 3, 'h': 5});
      expect(v, closeTo(141.37, 0.01));
    });

    test('respects operator precedence and parentheses', () {
      expect(Formula.parse('2 + 3 * 4').evaluate({}), 14);
      expect(Formula.parse('(2 + 3) * 4').evaluate({}), 20);
      expect(Formula.parse('(1/3) * 9').evaluate({}), closeTo(3, 1e-9));
    });

    test('supports power (right associative) and unary minus', () {
      expect(Formula.parse('2 ^ 3 ^ 2').evaluate({}), 512);
      expect(Formula.parse('-(2 ^ 2)').evaluate({}), closeTo(-4, 1e-9));
    });

    test('linear function with variables', () {
      final f = Formula.parse('m * x + b');
      expect(f.evaluate({'m': 2, 'x': 3, 'b': 1}), 7);
    });

    test('returns NaN for malformed input instead of throwing', () {
      expect(Formula.parse('2 +').evaluate({}).isNaN, isTrue);
      expect(Formula.parse('unknownVar').evaluate({}).isNaN, isTrue);
    });
  });
}
