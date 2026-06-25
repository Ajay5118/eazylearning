import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_colors.dart';
import '../../app/theme.dart';
import '../../core/utils/formula.dart';
import '../../core/utils/json_coerce.dart';

/// Interactive coordinate plane for AP / Class 10 coordinate geometry.
///
/// Modes:
/// - `point` — plot a point from input (x, y) or drag on the plane
/// - `segment` — two points + animated line segment A → B
/// - `two_points` — drag A and B; optional segment + distance label
class CoordinateGeometryWidget extends StatefulWidget {
  const CoordinateGeometryWidget({
    super.key,
    required this.mode,
    required this.points,
    this.xRange = const [-10, 10],
    this.yRange = const [-10, 10],
    this.showGrid = true,
    this.showSegment = true,
    this.showDistance = false,
    this.allowInput = true,
    this.animateOnChange = true,
    this.onInteracted,
    this.onUnitTick,
  });

  final String mode;
  final List<CoordinatePoint> points;
  final List<double> xRange;
  final List<double> yRange;
  final bool showGrid;
  final bool showSegment;
  final bool showDistance;
  final bool allowInput;
  final bool animateOnChange;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory CoordinateGeometryWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    List<double> pair(dynamic raw, List<double> fb) {
      if (raw is List && raw.length >= 2) {
        final a = jsonDouble(raw[0]);
        final b = jsonDouble(raw[1]);
        if (a != null && b != null) return [a, b];
      }
      return fb;
    }

    final mode = jsonStringOr(params['mode'], 'point');
    final xRange = pair(params['xRange'], const [-10, 10]);
    final yRange = pair(params['yRange'], const [-10, 10]);

    final points = <CoordinatePoint>[];
    final rawPoints = (params['points'] as List?)?.whereType<Map>().toList();
    if (rawPoints != null && rawPoints.isNotEmpty) {
      for (var i = 0; i < rawPoints.length; i++) {
        final p = rawPoints[i].cast<String, dynamic>();
        points.add(CoordinatePoint.fromJson(p, i));
      }
    } else if (mode == 'segment' || mode == 'two_points') {
      points.addAll([
        CoordinatePoint(id: 'A', label: 'A', x: 1, y: 2, draggable: true),
        CoordinatePoint(
          id: 'B',
          label: 'B',
          x: 5,
          y: 6,
          draggable: true,
          color: AppColors.buttonPurpleStart,
        ),
      ]);
    } else {
      points.add(
        CoordinatePoint(id: 'P', label: 'P', x: 0, y: 0, draggable: true),
      );
    }

    if ((mode == 'segment' || mode == 'two_points') && points.length == 1) {
      points.add(CoordinatePoint(
        id: 'B',
        label: 'B',
        x: 5,
        y: 6,
        draggable: true,
        color: AppColors.buttonPurpleStart,
      ));
    }

    return CoordinateGeometryWidget(
      mode: mode,
      points: points,
      xRange: xRange,
      yRange: yRange,
      showGrid: params['showGrid'] as bool? ?? true,
      showSegment: params['showSegment'] as bool? ?? mode != 'point',
      showDistance: params['showDistance'] as bool? ?? mode == 'two_points',
      allowInput: params['allowInput'] as bool? ?? true,
      animateOnChange: params['animateOnChange'] as bool? ?? true,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<CoordinateGeometryWidget> createState() =>
      _CoordinateGeometryWidgetState();
}

class CoordinatePoint {
  CoordinatePoint({
    required this.id,
    required this.x,
    required this.y,
    this.label,
    this.draggable = true,
    this.color = AppTheme.accent,
  });

  final String id;
  final double x;
  final double y;
  final String? label;
  final bool draggable;
  final Color color;

  factory CoordinatePoint.fromJson(Map<String, dynamic> json, int index) {
    const palette = [
      AppColors.cardGoldStart,
      AppColors.buttonPurpleStart,
      AppColors.success,
      AppColors.info,
    ];
    final hex = jsonString(json['color']);
    Color color = palette[index % palette.length];
    if (hex != null && hex.isNotEmpty) {
      var h = hex.replaceFirst('#', '');
      if (h.length == 6) color = Color(int.parse('FF$h', radix: 16));
    }
    return CoordinatePoint(
      id: jsonStringOr(json['id'], 'P$index'),
      label: jsonString(json['label']) ?? jsonStringOr(json['id'], 'P$index'),
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
      draggable: json['draggable'] as bool? ?? true,
      color: color,
    );
  }

  CoordinatePoint copyWith({
    String? id,
    String? label,
    double? x,
    double? y,
    bool? draggable,
    Color? color,
  }) {
    return CoordinatePoint(
      id: id ?? this.id,
      label: label ?? this.label,
      x: x ?? this.x,
      y: y ?? this.y,
      draggable: draggable ?? this.draggable,
      color: color ?? this.color,
    );
  }
}

class _CoordinateGeometryWidgetState extends State<CoordinateGeometryWidget>
    with SingleTickerProviderStateMixin {
  late List<CoordinatePoint> _points;
  late AnimationController _anim;
  late Animation<double> _drawProgress;

  final _xCtrl = TextEditingController();
  final _yCtrl = TextEditingController();
  final _x2Ctrl = TextEditingController(text: '5');
  final _y2Ctrl = TextEditingController(text: '6');
  String? _dragId;
  bool _interacted = false;

  @override
  void initState() {
    super.initState();
    _points = List.of(widget.points);
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _drawProgress = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
    if (widget.animateOnChange) {
      _anim.forward();
    } else {
      _anim.value = 1;
    }
    if (_points.isNotEmpty) {
      _xCtrl.text = _formatNum(_points.first.x);
      _yCtrl.text = _formatNum(_points.first.y);
    }
    if (_points.length >= 2) {
      _x2Ctrl.text = _formatNum(_points[1].x);
      _y2Ctrl.text = _formatNum(_points[1].y);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    _xCtrl.dispose();
    _yCtrl.dispose();
    _x2Ctrl.dispose();
    _y2Ctrl.dispose();
    super.dispose();
  }

  String _formatNum(double v) {
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(1);
  }

  void _markInteracted() {
    if (_interacted) return;
    _interacted = true;
    widget.onInteracted?.call();
  }

  void _replayAnimation() {
    if (!widget.animateOnChange) return;
    _anim.forward(from: 0);
  }

  void _plotFromInput() {
    final x = double.tryParse(_xCtrl.text.trim());
    final y = double.tryParse(_yCtrl.text.trim());
    if (x == null || y == null) return;

    setState(() {
      if (widget.mode == 'segment' && _points.length >= 2) {
        _points[1] = _points[1].copyWith(x: x, y: y);
      } else {
        _points[0] = _points[0].copyWith(x: x, y: y);
      }
    });
    _replayAnimation();
    _markInteracted();
    widget.onUnitTick?.call();
  }

  void _plotSegmentEndpoints() {
    final x1 = double.tryParse(_xCtrl.text.trim());
    final y1 = double.tryParse(_yCtrl.text.trim());
    final x2 = double.tryParse(_x2Ctrl.text.trim());
    final y2 = double.tryParse(_y2Ctrl.text.trim());
    if (x1 == null || y1 == null || x2 == null || y2 == null) return;
    if (_points.length < 2) return;

    setState(() {
      _points[0] = _points[0].copyWith(x: x1, y: y1);
      _points[1] = _points[1].copyWith(x: x2, y: y2);
    });
    _replayAnimation();
    _markInteracted();
    widget.onUnitTick?.call();
  }

  @override
  Widget build(BuildContext context) {
    final distance =
        _points.length >= 2 ? _distance(_points[0], _points[1]) : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onPanStart: (d) => _startDrag(d.localPosition, const Size(280, 240)),
          onPanUpdate: (d) => _updateDrag(d.localPosition, const Size(280, 240)),
          onPanEnd: (_) => _dragId = null,
          child: SizedBox(
            width: 280,
            height: 240,
            child: AnimatedBuilder(
              animation: _drawProgress,
              builder: (_, __) => CustomPaint(
                painter: _PlanePainter(
                  points: _points,
                  xRange: widget.xRange,
                  yRange: widget.yRange,
                  showGrid: widget.showGrid,
                  showSegment: widget.showSegment && _points.length >= 2,
                  drawProgress: _drawProgress.value,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final p in _points)
              Text(
                '${p.label ?? p.id} (${_formatNum(p.x)}, ${_formatNum(p.y)})',
                style: TextStyle(
                  color: p.color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
          ],
        ),
        if (widget.showDistance && distance != null) ...[
          const SizedBox(height: 6),
          Text(
            'Distance = ${distance.toStringAsFixed(2)} units',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (widget.allowInput) ...[
          const SizedBox(height: 14),
          if ((widget.mode == 'segment' || widget.mode == 'two_points') &&
              _points.length >= 2) ...[
            Row(
              children: [
                Expanded(child: _coordField(_xCtrl, 'x₁')),
                const SizedBox(width: 8),
                Expanded(child: _coordField(_yCtrl, 'y₁')),
                const SizedBox(width: 8),
                Expanded(child: _coordField(_x2Ctrl, 'x₂')),
                const SizedBox(width: 8),
                Expanded(child: _coordField(_y2Ctrl, 'y₂')),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.tonal(
              onPressed: _plotSegmentEndpoints,
              child: const Text('Draw segment'),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(child: _coordField(_xCtrl, 'x')),
                const SizedBox(width: 10),
                Expanded(child: _coordField(_yCtrl, 'y')),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.tonal(
              onPressed: _plotFromInput,
              child: const Text('Plot point'),
            ),
          ],
        ],
        if (!_interacted && !widget.allowInput) ...[
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: _markInteracted,
            child: const Text('Tap or drag the plane to explore'),
          ),
        ],
      ],
    );
  }

  Widget _coordField(TextEditingController ctrl, String label) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(
        signed: true,
        decimal: true,
      ),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d*')),
      ],
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      onSubmitted: (_) => (widget.mode == 'segment' || widget.mode == 'two_points')
          ? _plotSegmentEndpoints()
          : _plotFromInput(),
    );
  }

  Offset _toData(Offset local, Size size) {
    final xMin = widget.xRange[0];
    final xMax = widget.xRange[1];
    final yMin = widget.yRange[0];
    final yMax = widget.yRange[1];
    final x = xMin + (local.dx / size.width) * (xMax - xMin);
    final y = yMax - (local.dy / size.height) * (yMax - yMin);
    return Offset(x.clamp(xMin, xMax), y.clamp(yMin, yMax));
  }

  void _startDrag(Offset local, Size size) {
    final hit = _hitTest(local, size);
    if (hit == null) return;
    _dragId = hit.id;
    _markInteracted();
  }

  void _updateDrag(Offset local, Size size) {
    if (_dragId == null) return;
    final data = _toData(local, size);
    final idx = _points.indexWhere((p) => p.id == _dragId);
    if (idx < 0 || !_points[idx].draggable) return;

    final oldX = _points[idx].x.round();
    final oldY = _points[idx].y.round();

    setState(() {
      _points[idx] = _points[idx].copyWith(x: data.dx, y: data.dy);
      if (idx == 0) {
        _xCtrl.text = _formatNum(data.dx);
        _yCtrl.text = _formatNum(data.dy);
      } else if (idx == 1) {
        _x2Ctrl.text = _formatNum(data.dx);
        _y2Ctrl.text = _formatNum(data.dy);
      }
    });

    if (data.dx.round() != oldX || data.dy.round() != oldY) {
      widget.onUnitTick?.call();
    }
    _replayAnimation();
  }

  CoordinatePoint? _hitTest(Offset local, Size size) {
    const hitRadius = 18.0;
    for (final p in _points.reversed) {
      if (!p.draggable) continue;
      final px = _PlanePainter.toPixel(
        p.x,
        p.y,
        size,
        widget.xRange,
        widget.yRange,
      );
      if ((local - px).distance <= hitRadius) return p;
    }
    return null;
  }

  double _distance(CoordinatePoint a, CoordinatePoint b) {
    return Formula.parse('sqrt((x2 - x1)^2 + (y2 - y1)^2)').evaluate({
      'x1': a.x,
      'y1': a.y,
      'x2': b.x,
      'y2': b.y,
    });
  }
}

class _PlanePainter extends CustomPainter {
  _PlanePainter({
    required this.points,
    required this.xRange,
    required this.yRange,
    required this.showGrid,
    required this.showSegment,
    required this.drawProgress,
  });

  final List<CoordinatePoint> points;
  final List<double> xRange;
  final List<double> yRange;
  final bool showGrid;
  final bool showSegment;
  final double drawProgress;

  static Offset toPixel(
    double x,
    double y,
    Size size,
    List<double> xRange,
    List<double> yRange,
  ) {
    final xMin = xRange[0];
    final xMax = xRange[1];
    final yMin = yRange[0];
    final yMax = yRange[1];
    final px = (x - xMin) / (xMax - xMin) * size.width;
    final py = size.height - (y - yMin) / (yMax - yMin) * size.height;
    return Offset(px, py);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final xMin = xRange[0];
    final xMax = xRange[1];
    final yMin = yRange[0];
    final yMax = yRange[1];

    if (showGrid) {
      final grid = Paint()
        ..color = Colors.white.withValues(alpha: 0.07)
        ..strokeWidth = 1;
      for (var x = xMin.ceilToDouble(); x <= xMax; x += 1) {
        final p1 = toPixel(x, yMin, size, xRange, yRange);
        final p2 = toPixel(x, yMax, size, xRange, yRange);
        canvas.drawLine(p1, p2, grid);
      }
      for (var y = yMin.ceilToDouble(); y <= yMax; y += 1) {
        final p1 = toPixel(xMin, y, size, xRange, yRange);
        final p2 = toPixel(xMax, y, size, xRange, yRange);
        canvas.drawLine(p1, p2, grid);
      }
    }

    final axis = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.5;
    if (yMin <= 0 && yMax >= 0) {
      canvas.drawLine(
        toPixel(xMin, 0, size, xRange, yRange),
        toPixel(xMax, 0, size, xRange, yRange),
        axis,
      );
    }
    if (xMin <= 0 && xMax >= 0) {
      canvas.drawLine(
        toPixel(0, yMin, size, xRange, yRange),
        toPixel(0, yMax, size, xRange, yRange),
        axis,
      );
    }

    if (showSegment && points.length >= 2) {
      final a = points[0];
      final b = points[1];
      final start = toPixel(a.x, a.y, size, xRange, yRange);
      final end = toPixel(b.x, b.y, size, xRange, yRange);
      final t = drawProgress.clamp(0.0, 1.0);
      final partial = Offset(
        start.dx + (end.dx - start.dx) * t,
        start.dy + (end.dy - start.dy) * t,
      );
      final segPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(start, partial, segPaint);
    }

    for (final p in points) {
      final center = toPixel(p.x, p.y, size, xRange, yRange);
      final pop = showSegment && points.length >= 2
          ? (p.id == points[1].id ? drawProgress : 1.0)
          : drawProgress;
      final r = 8.0 * pop.clamp(0.2, 1.0);
      canvas.drawCircle(
        center,
        r + 4,
        Paint()
          ..color = p.color.withValues(alpha: 0.25)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = p.color
          ..style = PaintingStyle.fill,
      );
      final label = p.label ?? p.id;
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center + const Offset(10, -16));
    }
  }

  @override
  bool shouldRepaint(covariant _PlanePainter old) {
    if (old.drawProgress != drawProgress) return true;
    if (old.showGrid != showGrid || old.showSegment != showSegment) return true;
    if (old.points.length != points.length) return true;
    for (var i = 0; i < points.length; i++) {
      if (old.points[i].x != points[i].x || old.points[i].y != points[i].y) {
        return true;
      }
    }
    return false;
  }
}
