import 'package:flutter/material.dart';

import '../../app/app_colors.dart';

/// Draws Candy Crush-style curved segments between alternating path nodes.
class LessonPathPainter extends CustomPainter {
  LessonPathPainter({
    required this.nodeCount,
    required this.leftX,
    required this.rightX,
    required this.topPadding,
    required this.rowHeight,
    required this.nodeRadius,
    required this.segmentActive,
  });

  final int nodeCount;
  final double leftX;
  final double rightX;
  final double topPadding;
  final double rowHeight;
  final double nodeRadius;

  /// segmentActive[i] = path from node i → i+1 is lit up.
  final List<bool> segmentActive;

  Offset _center(int index) {
    final x = index.isEven ? leftX : rightX;
    final y = topPadding + index * rowHeight + nodeRadius;
    return Offset(x, y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (nodeCount < 2) return;

    for (var i = 0; i < nodeCount - 1; i++) {
      final from = _center(i);
      final to = _center(i + 1);
      final start = Offset(from.dx, from.dy + nodeRadius);
      final end = Offset(to.dx, to.dy - nodeRadius);
      final active = i < segmentActive.length && segmentActive[i];

      _drawSegment(canvas, start, end, active);
    }
  }

  void _drawSegment(Canvas canvas, Offset start, Offset end, bool active) {
    final midY = (start.dy + end.dy) / 2;
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(start.dx, midY, end.dx, midY, end.dx, end.dy);

    if (active) {
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.buttonPurpleStart.withValues(alpha: 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: active
              ? [
                  AppColors.buttonPurpleStart,
                  AppColors.cardGoldStart.withValues(alpha: 0.85),
                ]
              : [
                  AppColors.starEmpty.withValues(alpha: 0.55),
                  AppColors.starEmpty.withValues(alpha: 0.35),
                ],
        ).createShader(Rect.fromPoints(start, end))
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 5.5 : 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant LessonPathPainter oldDelegate) {
    return oldDelegate.nodeCount != nodeCount ||
        oldDelegate.leftX != leftX ||
        oldDelegate.rightX != rightX ||
        oldDelegate.segmentActive != segmentActive;
  }
}

/// Single curved connector between two stacked nodes (list-item layout).
class CurvedPathConnector extends StatelessWidget {
  const CurvedPathConnector({
    super.key,
    required this.fromLeft,
    required this.active,
    this.height = 64,
  });

  final bool fromLeft;
  final bool active;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _CurvedConnectorPainter(fromLeft: fromLeft, active: active),
      ),
    );
  }
}

class _CurvedConnectorPainter extends CustomPainter {
  const _CurvedConnectorPainter({required this.fromLeft, required this.active});

  final bool fromLeft;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final pad = size.width * 0.18;
    final startX = fromLeft ? pad + 56 : size.width - pad - 56;
    final endX = fromLeft ? size.width - pad - 56 : pad + 56;
    const startY = 4.0;
    final endY = size.height - 4;

    final start = Offset(startX, startY);
    final end = Offset(endX, endY);
    final midY = (start.dy + end.dy) / 2;

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(start.dx, midY, end.dx, midY, end.dx, end.dy);

    if (active) {
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.buttonPurpleStart.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = active
            ? AppColors.buttonPurpleStart
            : AppColors.starEmpty.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 5 : 3.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CurvedConnectorPainter oldDelegate) {
    return oldDelegate.fromLeft != fromLeft || oldDelegate.active != active;
  }
}
