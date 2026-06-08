import 'package:flutter_test/flutter_test.dart';

import 'package:eazylearning/core/constants/grade_bands.dart';
import 'package:eazylearning/core/utils/grade_band.dart';

void main() {
  test('single grade parses correctly', () {
    final (lo, hi) = parseGradeRange('8');
    expect(lo, 8);
    expect(hi, 8);
  });

  test('grade 8 includes only grade 8 lessons', () {
    expect(gradeInBand(8, '8'), isTrue);
    expect(gradeInBand(7, '8'), isFalse);
    expect(gradeInBand(10, '8'), isFalse);
  });

  test('signup grades are 6 through 10', () {
    expect(GradeBands.all, ['6', '7', '8', '9', '10']);
    expect(GradeBands.defaultBand, '8');
  });

  test('handles legacy range bands', () {
    expect(gradeInBand(7, '6-8'), isTrue);
    expect(gradeInBand(11, '11-12'), isTrue);
  });
}
