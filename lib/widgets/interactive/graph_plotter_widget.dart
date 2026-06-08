import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../app/theme.dart';
import '../../core/utils/formula.dart';

/// One curve on the plot — each can use a distinct color (JSON `color` hex).
class GraphCurve {
  const GraphCurve({
    required this.formula,
    required this.color,
    this.label,
  });

  final Formula formula;
  final Color color;
  final String? label;
}

/// Optional overlay — `point`, `vline`, or `hline` (formulas use slider vars).
class GraphMarker {
  const GraphMarker({
    required this.type,
    this.x,
    this.y,
    this.color,
  });

  final String type;
  final Formula? x;
  final Formula? y;
  final Color? color;
}

/// Plots one or more y = f(x) curves with optional sliders.
///
/// Single curve (legacy):
/// ```json
/// { "function": "m * x + b", "variables": ["m"], "ranges": {"m":[-5,5]} }
/// ```
///
/// Multiple curves (different colors):
/// ```json
/// {
///   "curves": [
///     { "function": "x * x", "color": "#FDC333", "label": "f(x)" },
///     { "function": "m * x + b", "color": "#8C48CD", "label": "Tangent" }
///   ],
///   "variables": ["m", "b"],
///   "ranges": { "m": [-4, 4], "b": [-4, 4] },
///   "xRange": [-5, 5]
/// }
/// ```
class GraphPlotterWidget extends StatefulWidget {
  const GraphPlotterWidget({
    super.key,
    required this.curves,
    required this.variables,
    required this.ranges,
    this.xRange = const [-10, 10],
    this.markers = const [],
    this.onInteracted,
    this.onUnitTick,
  });

  final List<GraphCurve> curves;
  final List<String> variables;
  final Map<String, List<double>> ranges;
  final List<double> xRange;
  final List<GraphMarker> markers;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory GraphPlotterWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final vars =
        (params['variables'] as List?)?.map((e) => e.toString()).toList() ??
            const <String>[];
    final rawRanges = (params['ranges'] as Map?) ?? const {};
    final ranges = <String, List<double>>{};
    for (final v in vars) {
      final r =
          (rawRanges[v] as List?)?.map((e) => (e as num).toDouble()).toList();
      ranges[v] = (r != null && r.length == 2) ? r : [-5, 5];
    }
    final xr =
        (params['xRange'] as List?)?.map((e) => (e as num).toDouble()).toList();

    final curvesRaw = (params['curves'] as List?)?.whereType<Map>().toList();
    final curves = <GraphCurve>[];
    if (curvesRaw != null && curvesRaw.isNotEmpty) {
      for (var i = 0; i < curvesRaw.length; i++) {
        final c = curvesRaw[i].cast<String, dynamic>();
        curves.add(GraphCurve(
          formula: Formula.parse((c['function'] as String?) ?? 'x'),
          color: _colorFromJson(c['color'] as String?, i),
          label: c['label'] as String?,
        ));
      }
    } else {
      curves.add(GraphCurve(
        formula: Formula.parse((params['function'] as String?) ?? 'x'),
        color: AppTheme.accent,
        label: params['label'] as String?,
      ));
    }

    final markersRaw = (params['markers'] as List?)?.whereType<Map>().toList();
    final markers = <GraphMarker>[];
    if (markersRaw != null) {
      for (var i = 0; i < markersRaw.length; i++) {
        final m = markersRaw[i].cast<String, dynamic>();
        markers.add(GraphMarker(
          type: (m['type'] as String?) ?? 'point',
          x: m['x'] != null ? Formula.parse(m['x'] as String) : null,
          y: m['y'] != null ? Formula.parse(m['y'] as String) : null,
          color: _colorFromJson(m['color'] as String?, i + 2),
        ));
      }
    }

    return GraphPlotterWidget(
      curves: curves,
      variables: vars,
      ranges: ranges,
      xRange: (xr != null && xr.length == 2) ? xr : const [-10, 10],
      markers: markers,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  static Color _colorFromJson(String? hex, int index) {
    const palette = [
      AppColors.cardGoldStart,
      AppColors.buttonPurpleStart,
      AppColors.cardOrangeEnd,
      AppColors.success,
      AppColors.info,
    ];
    if (hex == null || hex.isEmpty) return palette[index % palette.length];
    var h = hex.trim().replaceFirst('#', '');
    if (h.length == 6) {
      return Color(int.parse('FF$h', radix: 16));
    }
    return palette[index % palette.length];
  }

  @override
  State<GraphPlotterWidget> createState() => _GraphPlotterWidgetState();
}

class _GraphPlotterWidgetState extends State<GraphPlotterWidget> {
  late final Map<String, double> _values;
  bool _interacted = false;

  @override
  void initState() {
    super.initState();
    _values = {
      for (final v in widget.variables)
        v: _defaultFor(widget.ranges[v] ?? [-5, 5]),
    };
  }

  double _defaultFor(List<double> range) {
    if (range.length < 2) return 1;
    return ((range[0] + range[1]) / 2).clamp(range[0], range[1]);
  }

  void _markInteracted() {
    if (_interacted) return;
    setState(() => _interacted = true);
    widget.onInteracted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final painter = _GraphPainter(
      curves: widget.curves,
      markers: widget.markers,
      values: Map.of(_values),
      xMin: widget.xRange[0],
      xMax: widget.xRange[1],
    );
    final hasSliders = widget.variables.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: hasSliders ? null : _markInteracted,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(16),
              border: !hasSliders && !_interacted
                  ? Border.all(
                      color: AppTheme.accent.withValues(alpha: 0.35),
                      width: 1.5,
                    )
                  : null,
            ),
            padding: const EdgeInsets.all(8),
            child: CustomPaint(
              size: const Size(280, 220),
              painter: painter,
            ),
          ),
        ),
        if (widget.curves.any((c) => c.label != null)) ...[
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final c in widget.curves)
                if (c.label != null) _LegendItem(color: c.color, label: c.label!),
            ],
          ),
        ],
        if (widget.variables.isNotEmpty) const SizedBox(height: 12),
        for (final v in widget.variables)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) {},
            onHorizontalDragUpdate: (_) {},
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    '$v = ${_values[v]!.toStringAsFixed(1)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _values[v]!.clamp(
                      widget.ranges[v]![0],
                      widget.ranges[v]![1],
                    ),
                    min: widget.ranges[v]![0],
                    max: widget.ranges[v]![1],
                    activeColor: AppTheme.accent,
                    onChanged: (val) {
                      final old = _values[v]!.round();
                      setState(() => _values[v] = val);
                      if (val.round() != old) widget.onUnitTick?.call();
                      _markInteracted();
                    },
                  ),
                ),
              ],
            ),
          ),
        if (!hasSliders) ...[
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: _markInteracted,
            child: Text(
              _interacted ? 'Explored — scroll up to continue' : 'Tap graph or here to explore',
            ),
          ),
        ],
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.curves,
    required this.markers,
    required this.values,
    required this.xMin,
    required this.xMax,
  });

  final List<GraphCurve> curves;
  final List<GraphMarker> markers;
  final Map<String, double> values;
  final double xMin;
  final double xMax;

  @override
  void paint(Canvas canvas, Size size) {
    final yMin = xMin, yMax = xMax;
    Offset toPixel(double x, double y) {
      final px = (x - xMin) / (xMax - xMin) * size.width;
      final py = size.height - (y - yMin) / (yMax - yMin) * size.height;
      return Offset(px, py);
    }

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = xMin.toInt(); i <= xMax.toInt(); i += 2) {
      canvas.drawLine(
          toPixel(i.toDouble(), yMin), toPixel(i.toDouble(), yMax), grid);
      canvas.drawLine(
          toPixel(xMin, i.toDouble()), toPixel(xMax, i.toDouble()), grid);
    }

    final axis = Paint()
      ..color = Colors.white.withValues(alpha: 0.4)
      ..strokeWidth = 1.5;
    canvas.drawLine(toPixel(xMin, 0), toPixel(xMax, 0), axis);
    canvas.drawLine(toPixel(0, yMin), toPixel(0, yMax), axis);

    for (final curve in curves) {
      final paint = Paint()
        ..color = curve.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round;
      final path = Path();
      var started = false;
      const steps = 240;
      for (var i = 0; i <= steps; i++) {
        final x = xMin + (xMax - xMin) * i / steps;
        final vars = {...values, 'x': x};
        final y = curve.formula.evaluate(vars);
        if (y.isNaN || y.isInfinite || y < yMin * 1.5 || y > yMax * 1.5) {
          started = false;
          continue;
        }
        final p = toPixel(x, y);
        if (!started) {
          path.moveTo(p.dx, p.dy);
          started = true;
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(path, paint);
    }

    for (final marker in markers) {
      final color = marker.color ?? Colors.white;
      switch (marker.type) {
        case 'vline':
          final x = marker.x?.evaluate(values);
          if (x == null || x.isNaN || x.isInfinite) break;
          final line = Paint()
            ..color = color.withValues(alpha: 0.55)
            ..strokeWidth = 2;
          canvas.drawLine(
            toPixel(x, yMin),
            toPixel(x, yMax),
            line,
          );
        case 'hline':
          final y = marker.y?.evaluate(values);
          if (y == null || y.isNaN || y.isInfinite) break;
          final line = Paint()
            ..color = color.withValues(alpha: 0.55)
            ..strokeWidth = 2;
          canvas.drawLine(
            toPixel(xMin, y),
            toPixel(xMax, y),
            line,
          );
        default:
          final x = marker.x?.evaluate(values);
          final y = marker.y?.evaluate(values);
          if (x == null ||
              y == null ||
              x.isNaN ||
              y.isNaN ||
              x.isInfinite ||
              y.isInfinite) {
            break;
          }
          final center = toPixel(x, y);
          canvas.drawCircle(
            center,
            7,
            Paint()
              ..color = color.withValues(alpha: 0.25)
              ..style = PaintingStyle.fill,
          );
          canvas.drawCircle(
            center,
            7,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5,
          );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) => true;
}
