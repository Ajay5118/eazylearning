import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Physics: set launch angle and velocity; the trajectory arc draws live and
/// range / max-height update instantly.
class ProjectileSimulator extends StatefulWidget {
  const ProjectileSimulator({
    super.key,
    this.gravity = 9.8,
    this.onInteracted,
    this.onUnitTick,
  });

  final double gravity;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory ProjectileSimulator.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    return ProjectileSimulator(
      gravity: (params['gravity'] as num?)?.toDouble() ?? 9.8,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<ProjectileSimulator> createState() => _ProjectileSimulatorState();
}

class _ProjectileSimulatorState extends State<ProjectileSimulator> {
  double _angle = 45;
  double _velocity = 20;
  bool _interacted = false;

  void _touched() {
    if (!_interacted) {
      _interacted = true;
      widget.onInteracted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rad = _angle * math.pi / 180;
    final range = (_velocity * _velocity * math.sin(2 * rad)) / widget.gravity;
    final maxH = math.pow(_velocity * math.sin(rad), 2) / (2 * widget.gravity);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.all(8),
          child: CustomPaint(
            size: const Size(300, 200),
            painter: _TrajectoryPainter(
              angleRad: rad,
              velocity: _velocity,
              gravity: widget.gravity,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          children: [
            _chip('Range', '${range.toStringAsFixed(1)} m'),
            _chip('Max height', '${maxH.toStringAsFixed(1)} m'),
          ],
        ),
        const SizedBox(height: 8),
        _slider('Angle', _angle, 5, 85, '°', (v) {
          final old = _angle.round();
          setState(() => _angle = v);
          if (v.round() != old) widget.onUnitTick?.call();
          _touched();
        }),
        _slider('Velocity', _velocity, 5, 40, 'm/s', (v) {
          final old = _velocity.round();
          setState(() => _velocity = v);
          if (v.round() != old) widget.onUnitTick?.call();
          _touched();
        }),
      ],
    );
  }

  Widget _chip(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text('$label: $value',
            style: const TextStyle(
                color: AppTheme.accent, fontWeight: FontWeight.w700)),
      );

  Widget _slider(String label, double value, double min, double max,
      String unit, ValueChanged<double> onChanged) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) {},
      onHorizontalDragUpdate: (_) {},
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text('$label ${value.toStringAsFixed(0)}$unit',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: Slider(
              value: value,
              min: min,
              max: max,
              activeColor: AppTheme.accent,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrajectoryPainter extends CustomPainter {
  _TrajectoryPainter({
    required this.angleRad,
    required this.velocity,
    required this.gravity,
  });

  final double angleRad;
  final double velocity;
  final double gravity;

  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.height - 12;
    final start = Offset(16, ground);

    // Ground line.
    canvas.drawLine(
      Offset(0, ground),
      Offset(size.width, ground),
      Paint()..color = Colors.white.withValues(alpha: 0.3)..strokeWidth = 2,
    );

    final vx = velocity * math.cos(angleRad);
    final vy = velocity * math.sin(angleRad);
    final flightTime = (2 * vy) / gravity;
    final range = vx * flightTime;
    final maxH = (vy * vy) / (2 * gravity);

    // Scale so the arc fits the canvas.
    final scaleX = range > 0 ? (size.width - 40) / range : 1.0;
    final scaleY = maxH > 0 ? (ground - 16) / maxH : 1.0;
    final scale = math.min(scaleX, scaleY);

    final path = Path()..moveTo(start.dx, start.dy);
    const steps = 120;
    for (var i = 0; i <= steps; i++) {
      final t = flightTime * i / steps;
      final x = vx * t;
      final y = vy * t - 0.5 * gravity * t * t;
      path.lineTo(start.dx + x * scale, ground - y * scale);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = AppTheme.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Launch vector.
    canvas.drawLine(
      start,
      Offset(start.dx + math.cos(angleRad) * 40,
          start.dy - math.sin(angleRad) * 40),
      Paint()
        ..color = const Color(0xFFFFD166)
        ..strokeWidth = 3,
    );

    // Projectile at apex marker.
    canvas.drawCircle(start, 5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _TrajectoryPainter old) =>
      old.angleRad != angleRad ||
      old.velocity != velocity ||
      old.gravity != gravity;
}
