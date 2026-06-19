import 'package:eazylearning/core/api/interaction_params_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InteractionParamsBuilder', () {
    test('builds cartesian params from equation', () {
      final params = InteractionParamsBuilder.build({
        'equation': 'A * sin(B * x)',
        'variables': ['A', 'B'],
        'ranges': {'A': [0.5, 2], 'B': [1, 4]},
      });

      expect(params['mode'], 'cartesian');
      expect(params['function'], 'A * sin(B * x)');
      expect(params['variables'], ['A', 'B']);
      expect(params['xRange'], isNotNull);
      expect(params['yRange'], isNotNull);
    });

    test('builds parametric projectile params', () {
      final params = InteractionParamsBuilder.build({
        'interaction_kind': 'physics_projectile',
        'variables': ['theta', 'v'],
        'ranges': {'theta': [15, 75], 'v': [10, 30]},
      });

      expect(params['mode'], 'parametric');
      expect(params['x_function'], contains('cos'));
      expect(params['y_function'], contains('sin'));
      expect(params['variables'], contains('g'));
      expect(params['variable_labels'], isNotNull);
    });

    test('passes through existing params', () {
      final params = InteractionParamsBuilder.build({
        'params': {
          'mode': 'cartesian',
          'function': 'x * x',
          'variables': [],
          'xRange': [-5, 5],
        },
      });

      expect(params['function'], 'x * x');
    });
  });
}
