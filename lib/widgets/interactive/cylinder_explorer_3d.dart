import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A pseudo-3D, directly manipulable cylinder.
///
/// - Drag horizontally to spin, vertically to tilt; pinch to zoom; tap to spin.
/// - When [controllable], r/h sliders appear and the volume counter reacts live.
///
/// Rendered entirely with [CustomPainter] so it works offline on every
/// platform (no native GL dependency).
class CylinderExplorer3D extends StatefulWidget {
  const CylinderExplorer3D({
    super.key,
    this.radius = 3,
    this.height = 5,
    this.showMetrics = true,
    this.controllable = false,
    this.rRange = const [1, 10],
    this.hRange = const [1, 20],
    this.onInteracted,
    this.onUnitTick,
  });

  final double radius;
  final double height;
  final bool showMetrics;
  final bool controllable;
  final List<double> rRange;
  final List<double> hRange;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory CylinderExplorer3D.fromParams(
    Map<String, dynamic> params, {
    bool controllable = false,
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final ranges = (params['ranges'] as Map?) ?? const {};
    List<double> range(String k, List<double> fallback) {
      final r = (ranges[k] as List?)?.map((e) => (e as num).toDouble()).toList();
      return (r != null && r.length == 2) ? r : fallback;
    }

    return CylinderExplorer3D(
      radius: (params['r'] as num?)?.toDouble() ?? 3,
      height: (params['h'] as num?)?.toDouble() ?? 5,
      controllable: controllable,
      rRange: range('r', const [1, 10]),
      hRange: range('h', const [1, 20]),
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<CylinderExplorer3D> createState() => _CylinderExplorer3DState();
}

class _CylinderExplorer3DState extends State<CylinderExplorer3D>
    with SingleTickerProviderStateMixin {
  double _spin = 0.5;
  double _tilt = 0.42;
  double _zoom = 1.0;
  double _zoomStart = 1.0;
  late double _r;
  late double _h;
  bool _interacted = false;
  late final AnimationController _idle;

  @override
  void initState() {
    super.initState();
    _r = widget.radius;
    _h = widget.height;
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  void _touch() {
    if (!_interacted) {
      _interacted = true;
      widget.onInteracted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final volume = math.pi * _r * _r * _h;
    final surface = 2 * math.pi * _r * (_r + _h);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () {
            setState(() => _spin += math.pi / 4);
            _touch();
          },
          onScaleStart: (_) => _zoomStart = _zoom,
          onScaleUpdate: (d) {
            setState(() {
              _spin += d.focalPointDelta.dx * 0.01;
              _tilt = (_tilt - d.focalPointDelta.dy * 0.004).clamp(0.05, 0.95);
              _zoom = (_zoomStart * d.scale).clamp(0.6, 2.2);
            });
            _touch();
          },
          child: AnimatedBuilder(
            animation: _idle,
            builder: (context, _) {
              return CustomPaint(
                size: const Size(240, 240),
                painter: _CylinderPainter(
                  spin: _spin + _idle.value * 2 * math.pi,
                  tilt: _tilt,
                  zoom: _zoom,
                  radiusUnits: _r,
                  heightUnits: _h,
                ),
              );
            },
          ),
        ),
        if (widget.showMetrics) ...[
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              _Metric(label: 'Volume', value: volume.toStringAsFixed(1)),
              _Metric(label: 'Surface', value: surface.toStringAsFixed(1)),
            ],
          ),
        ],
        if (widget.controllable) ...[
          const SizedBox(height: 12),
          _slider('r', _r, widget.rRange[0], widget.rRange[1], (v) {
            final old = _r.round();
            setState(() => _r = v);
            if (v.round() != old) widget.onUnitTick?.call();
            _touch();
          }),
          _slider('h', _h, widget.hRange[0], widget.hRange[1], (v) {
            final old = _h.round();
            setState(() => _h = v);
            if (v.round() != old) widget.onUnitTick?.call();
            _touch();
          }),
        ],
      ],
    );
  }

  Widget _slider(String label, double value, double min, double max,
      ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text('$label = ${value.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: (max - min).round().clamp(1, 1000),
            activeColor: AppTheme.accent,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label  ',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
          Text(value,
              style: const TextStyle(
                  color: AppTheme.accent, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _CylinderPainter extends CustomPainter {
  _CylinderPainter({
    required this.spin,
    required this.tilt,
    required this.zoom,
    required this.radiusUnits,
    required this.heightUnits,
  });

  final double spin;
  final double tilt;
  final double zoom;
  final double radiusUnits;
  final double heightUnits;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final unit = (size.width / 26) * zoom;
    final rx = radiusUnits * unit;
    final ry = rx * (0.18 + 0.55 * tilt);
    final halfH = (heightUnits * unit) / 2;

    final topCenter = center.translate(0, -halfH);
    final bottomCenter = center.translate(0, halfH);

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF8E7CFF),
          AppTheme.accent.withValues(alpha: 0.9),
        ],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(Rect.fromCircle(center: center, radius: rx));

    final body = Path()
      ..moveTo(topCenter.dx - rx, topCenter.dy)
      ..lineTo(bottomCenter.dx - rx, bottomCenter.dy)
      ..arcTo(
        Rect.fromCenter(center: bottomCenter, width: rx * 2, height: ry * 2),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(topCenter.dx + rx, topCenter.dy)
      ..arcTo(
        Rect.fromCenter(center: topCenter, width: rx * 2, height: ry * 2),
        0,
        -math.pi,
        false,
      )
      ..close();
    canvas.drawPath(body, bodyPaint);

    canvas.drawOval(
      Rect.fromCenter(center: bottomCenter, width: rx * 2, height: ry * 2),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );

    final seamX = math.sin(spin) * rx;
    if (math.cos(spin) > 0) {
      canvas.drawLine(
        Offset(center.dx + seamX, topCenter.dy),
        Offset(center.dx + seamX, bottomCenter.dy),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 2,
      );
    }

    final lidPaint = Paint()
      ..shader = const RadialGradient(
        colors: [Colors.white, Color(0xFFB6A9FF)],
      ).createShader(
          Rect.fromCenter(center: topCenter, width: rx * 2, height: ry * 2));
    canvas.drawOval(
      Rect.fromCenter(center: topCenter, width: rx * 2, height: ry * 2),
      lidPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: topCenter, width: rx * 2, height: ry * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(covariant _CylinderPainter old) =>
      old.spin != spin ||
      old.tilt != tilt ||
      old.zoom != zoom ||
      old.radiusUnits != radiusUnits ||
      old.heightUnits != heightUnits;
}
