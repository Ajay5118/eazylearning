import 'package:flutter/material.dart';

/// Maps the string icon names used in content JSON to Material icons.
IconData iconForName(String name) {
  switch (name) {
    case 'cube':
    case 'geometry':
      return Icons.view_in_ar_rounded;
    case 'calculate':
    case 'algebra':
      return Icons.calculate_rounded;
    case 'arithmetic':
      return Icons.exposure_rounded;
    case 'fractions':
      return Icons.pie_chart_rounded;
    case 'trigonometry':
      return Icons.show_chart_rounded;
    case 'kinematics':
    case 'motion':
      return Icons.rocket_launch_rounded;
    case 'forces':
      return Icons.open_with_rounded;
    case 'optics':
      return Icons.lightbulb_rounded;
    case 'electricity':
      return Icons.bolt_rounded;
    case 'science':
    case 'chemistry':
      return Icons.science_rounded;
    case 'book':
    default:
      return Icons.menu_book_rounded;
  }
}
