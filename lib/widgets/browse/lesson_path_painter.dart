import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app/app_colors.dart';

/// Candy Crush-style curved trail between zig-zag lesson nodes.
///
/// [nodeCenterY] must match the on-screen circle center (from the top of each
/// row), and [circleRadius] the visible node radius — otherwise lines miss the
/// nodes.
class LessonPathPainter extends CustomPainter {
  LessonPathPainter({
    required this.nodeCount,
    required this.leftX,
    required this.rightX,
    required this.topPadding,
    required this.rowHeight,
    required this.nodeCenterY,
    required this.circleRadius,
    required this.segmentActive,
  });

  final int nodeCount;
  final double leftX;
  final double rightX;
  final double topPadding;
  final double rowHeight;

  /// Distance from the top of each row to the circle center.
  final double nodeCenterY;

  /// Visible node circle radius (not the glow box).
  final double circleRadius;

  /// segmentActive[i] = path from node i → i+1 is lit up.
  final List<bool> segmentActive;

  Offset _center(int index) {
    final x = index.isEven ? leftX : rightX;
    final y = topPadding + index * rowHeight + nodeCenterY;
    return Offset(x, y);
  }

  Path _segmentPath(Offset start, Offset end) {
    final midY = (start.dy + end.dy) / 2;
    // Soft S-curve: stay vertical a bit longer so the line clears node labels.
    return Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        start.dx,
        start.dy + (midY - start.dy) * 0.72,
        end.dx,
        end.dy - (end.dy - midY) * 0.72,
        end.dx,
        end.dy,
      );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (nodeCount < 2) return;

    for (var i = 0; i < nodeCount - 1; i++) {
      final from = _center(i);
      final to = _center(i + 1);
      // Attach just inside the ring so the stroke meets the border cleanly.
      final start = Offset(from.dx, from.dy + circleRadius - 1);
      final end = Offset(to.dx, to.dy - circleRadius + 1);
      final active = i < segmentActive.length && segmentActive[i];
      final path = _segmentPath(start, end);

      if (active) {
        _drawActiveSegment(canvas, path, start, end);
      } else {
        _drawInactiveSegment(canvas, path);
      }
    }
  }

  void _drawInactiveSegment(Canvas canvas, Path path) {
    // Soft base track.
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );

    // Dashed muted line.
    final dashed = _dashPath(path, dash: 10, gap: 8);
    canvas.drawPath(
      dashed,
      Paint()
        ..color = AppColors.starEmpty.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawActiveSegment(
    Canvas canvas,
    Path path,
    Offset start,
    Offset end,
  ) {
    // Outer glow bloom.
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.buttonPurpleStart.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Soft wide track.
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.cardGoldStart.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round,
    );

    // Crisp gradient stroke along the path.
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          start,
          end,
          [
            AppColors.buttonPurpleStart,
            AppColors.cardGoldStart,
          ],
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );

    // Highlight edge for depth.
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // Endpoint dots so the line visually "plugs into" each node.
    _drawJoint(canvas, start, AppColors.buttonPurpleStart);
    _drawJoint(canvas, end, AppColors.cardGoldStart);
  }

  void _drawJoint(Canvas canvas, Offset center, Color color) {
    canvas.drawCircle(
      center,
      5.5,
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(
      center,
      3.2,
      Paint()..color = color,
    );
    canvas.drawCircle(
      center,
      3.2,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  Path _dashPath(Path source, {required double dash, required double gap}) {
    final metrics = source.computeMetrics();
    final out = Path();
    for (final metric in metrics) {
      var distance = 0.0;
      var draw = true;
      while (distance < metric.length) {
        final len = draw ? dash : gap;
        final next = (distance + len).clamp(0.0, metric.length);
        if (draw) {
          out.addPath(metric.extractPath(distance, next), Offset.zero);
        }
        distance = next;
        draw = !draw;
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(covariant LessonPathPainter oldDelegate) {
    return oldDelegate.nodeCount != nodeCount ||
        oldDelegate.leftX != leftX ||
        oldDelegate.rightX != rightX ||
        oldDelegate.topPadding != topPadding ||
        oldDelegate.rowHeight != rowHeight ||
        oldDelegate.nodeCenterY != nodeCenterY ||
        oldDelegate.circleRadius != circleRadius ||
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
      ..cubicTo(
        start.dx,
        start.dy + (midY - start.dy) * 0.72,
        end.dx,
        end.dy - (end.dy - midY) * 0.72,
        end.dx,
        end.dy,
      );

    if (active) {
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.buttonPurpleStart.withValues(alpha: 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(
            start,
            end,
            [AppColors.buttonPurpleStart, AppColors.cardGoldStart],
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.starEmpty.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CurvedConnectorPainter oldDelegate) {
    return oldDelegate.fromLeft != fromLeft || oldDelegate.active != active;
  }
}
