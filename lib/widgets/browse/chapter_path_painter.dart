import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_colors.dart';

/// Subtle mandala-style decoration for the chapter path background.
class ChapterMandalaPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.72);
    const petals = 12;
    const rings = 4;

    for (var ring = rings; ring >= 1; ring--) {
      final radius = 90.0 + ring * 38;
      final paint = Paint()
        ..color = AppColors.cardOrangeEnd.withValues(alpha: 0.06 + ring * 0.02)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(center, radius, paint);

      for (var i = 0; i < petals; i++) {
        final angle = (2 * math.pi / petals) * i;
        final path = Path();
        final tip = center +
            Offset(math.cos(angle) * radius, math.sin(angle) * radius);
        final left = center +
            Offset(
              math.cos(angle - 0.18) * radius * 0.55,
              math.sin(angle - 0.18) * radius * 0.55,
            );
        final right = center +
            Offset(
              math.cos(angle + 0.18) * radius * 0.55,
              math.sin(angle + 0.18) * radius * 0.55,
            );
        path.moveTo(left.dx, left.dy);
        path.quadraticBezierTo(center.dx, center.dy, tip.dx, tip.dy);
        path.quadraticBezierTo(center.dx, center.dy, right.dx, right.dy);
        path.close();
        canvas.drawPath(
          path,
          Paint()
            ..color = AppColors.cardOrangeEnd.withValues(alpha: 0.04)
            ..style = PaintingStyle.fill,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
