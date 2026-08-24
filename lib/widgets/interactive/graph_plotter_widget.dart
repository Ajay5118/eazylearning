import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../app/theme.dart';
import '../../core/utils/formula.dart';
import '../../core/utils/json_coerce.dart';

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

/// Phase-1 2D graph: cartesian y=f(x) or parametric x(t), y(t) with sliders.
class GraphPlotterWidget extends StatefulWidget {
  const GraphPlotterWidget({
    super.key,
    required this.curves,
    required this.variables,
    required this.ranges,
    this.mode = 'cartesian',
    this.xRange = const [-10, 10],
    this.yRange = const [-10, 10],
    this.parametricX,
    this.parametricY,
    this.parameter = 't',
    this.parameterRange = const [0, 4],
    this.markers = const [],
    this.variableLabels = const {},
    this.variableUnits = const {},
    this.defaults = const {},
    this.axisVariable = 'x',
    this.onInteracted,
    this.onUnitTick,
  });

  final List<GraphCurve> curves;
  final List<String> variables;
  final Map<String, List<double>> ranges;
  final String mode;
  final List<double> xRange;
  final List<double> yRange;
  final Formula? parametricX;
  final Formula? parametricY;
  final String parameter;
  final List<double> parameterRange;
  final List<GraphMarker> markers;
  final Map<String, String> variableLabels;
  final Map<String, String> variableUnits;
  final Map<String, double> defaults;

  /// Cartesian curves are evaluated as `f(axisVariable)` — usually `x`, but
  /// backend content sometimes names it after the physical quantity (e.g.
  /// `t` for time in `s = v * t`).
  final String axisVariable;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  bool get isParametric => mode == 'parametric';

  factory GraphPlotterWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final mode = jsonStringOr(params['mode'], 'cartesian');
    final vars = (params['variables'] as List?)
            ?.map((e) => e.toString())
            .where((v) => v.isNotEmpty)
            .toList() ??
        const <String>[];
    final rawRanges = (params['ranges'] as Map?) ?? const {};
    final ranges = <String, List<double>>{};
    for (final v in vars) {
      final r =
          (rawRanges[v] as List?)?.map((e) => (e as num).toDouble()).toList();
      ranges[v] = (r != null && r.length == 2) ? r : [-5, 5];
    }

    List<double> readPair(dynamic raw, List<double> fallback) {
      if (raw is List && raw.length >= 2) {
        return [raw[0].toDouble(), raw[1].toDouble()];
      }
      return fallback;
    }

    final xRange = readPair(params['xRange'], const [-10, 10]);
    final yRange = readPair(params['yRange'], xRange);
    final parameterRange = readPair(params['parameter_range'], const [0, 4]);

    final labels = <String, String>{};
    final units = <String, String>{};
    final rawLabels = params['variable_labels'];
    if (rawLabels is Map) {
      for (final e in rawLabels.entries) {
        labels[e.key.toString()] = e.value.toString();
      }
    }
    final rawUnits = params['variable_units'];
    if (rawUnits is Map) {
      for (final e in rawUnits.entries) {
        units[e.key.toString()] = e.value.toString();
      }
    }

    final defaults = <String, double>{};
    final rawDefaults = params['defaults'];
    if (rawDefaults is Map) {
      for (final e in rawDefaults.entries) {
        if (e.value is num) defaults[e.key.toString()] = (e.value as num).toDouble();
      }
    }

    final curves = <GraphCurve>[];
    if (mode != 'parametric') {
      final curvesRaw = (params['curves'] as List?)?.whereType<Map>().toList();
      if (curvesRaw != null && curvesRaw.isNotEmpty) {
        for (var i = 0; i < curvesRaw.length; i++) {
          final c = curvesRaw[i].cast<String, dynamic>();
          curves.add(GraphCurve(
            formula: Formula.parse(jsonFormulaString(c['function'], 'x')),
            color: _colorFromJson(jsonString(c['color']), i),
            label: jsonString(c['label']),
          ));
        }
      } else {
        curves.add(GraphCurve(
          formula: Formula.parse(jsonFormulaString(params['function'], 'x')),
          color: AppTheme.accent,
          label: jsonString(params['label']) ?? 'f(x)',
        ));
      }
    }

    final markersRaw = (params['markers'] as List?)?.whereType<Map>().toList();
    final markers = <GraphMarker>[];
    if (markersRaw != null) {
      for (var i = 0; i < markersRaw.length; i++) {
        final m = markersRaw[i].cast<String, dynamic>();
        markers.add(GraphMarker(
          type: jsonStringOr(m['type'], 'point'),
          x: m['x'] != null ? Formula.parse(jsonFormulaString(m['x'])) : null,
          y: m['y'] != null ? Formula.parse(jsonFormulaString(m['y'])) : null,
          color: _colorFromJson(jsonString(m['color']), i + 2),
        ));
      }
    }

    Formula? paramX;
    Formula? paramY;
    if (mode == 'parametric') {
      paramX = Formula.parse(jsonFormulaString(params['x_function'], '0'));
      paramY = Formula.parse(jsonFormulaString(params['y_function'], '0'));
    }

    return GraphPlotterWidget(
      curves: curves,
      variables: vars,
      ranges: ranges,
      mode: mode,
      xRange: xRange,
      yRange: yRange,
      parametricX: paramX,
      parametricY: paramY,
      parameter: jsonStringOr(params['parameter'], 't'),
      parameterRange: parameterRange,
      markers: markers,
      variableLabels: labels,
      variableUnits: units,
      defaults: defaults,
      axisVariable: jsonStringOr(params['axisVariable'], 'x'),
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
        if (_isSliderEnabled(v))
          v: widget.defaults[v] ?? _defaultFor(widget.ranges[v] ?? [-5, 5]),
    };
  }

  bool _isSliderEnabled(String variable) {
    final range = widget.ranges[variable];
    if (range == null || range.length < 2) return true;
    return (range[1] - range[0]).abs() > 0.001;
  }

  double _defaultFor(List<double> range) {
    if (range.length < 2) return 1;
    return ((range[0] + range[1]) / 2).clamp(range[0], range[1]);
  }

  String _sliderLabel(String variable) {
    final label = widget.variableLabels[variable] ?? variable;
    final unit = widget.variableUnits[variable];
    final value = _values[variable]!.toStringAsFixed(1);
    if (unit != null && unit.isNotEmpty) return '$label = $value$unit';
    return '$label = $value';
  }

  void _markInteracted() {
    if (_interacted) return;
    setState(() => _interacted = true);
    widget.onInteracted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final painter = _GraphPainter(
      mode: widget.mode,
      curves: widget.curves,
      markers: widget.markers,
      values: Map.of(_values),
      xMin: widget.xRange[0],
      xMax: widget.xRange[1],
      yMin: widget.yRange[0],
      yMax: widget.yRange[1],
      parametricX: widget.parametricX,
      parametricY: widget.parametricY,
      parameter: widget.parameter,
      tMin: widget.parameterRange[0],
      tMax: widget.parameterRange[1],
      axisVariable: widget.axisVariable,
    );
    final hasSliders = _values.isNotEmpty;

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
                if (c.label != null)
                  _LegendItem(color: c.color, label: c.label!),
            ],
          ),
        ],
        if (widget.isParametric) ...[
          const SizedBox(height: 8),
          Text(
            widget.mode == 'parametric' ? 'Trajectory / path graph' : '',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ],
        if (hasSliders) const SizedBox(height: 12),
        for (final v in widget.variables)
          if (_isSliderEnabled(v) && _values.containsKey(v))
            Row(
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    _sliderLabel(v),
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
        if (!hasSliders) ...[
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: _markInteracted,
            child: Text(
              _interacted
                  ? 'Explored — scroll up to continue'
                  : 'Tap graph or here to explore',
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
    required this.mode,
    required this.curves,
    required this.markers,
    required this.values,
    required this.xMin,
    required this.xMax,
    required this.yMin,
    required this.yMax,
    this.parametricX,
    this.parametricY,
    this.parameter = 't',
    this.tMin = 0,
    this.tMax = 4,
    this.axisVariable = 'x',
  });

  final String mode;
  final List<GraphCurve> curves;
  final List<GraphMarker> markers;
  final Map<String, double> values;
  final double xMin;
  final double xMax;
  final double yMin;
  final double yMax;
  final Formula? parametricX;
  final Formula? parametricY;
  final String parameter;
  final double tMin;
  final double tMax;
  final String axisVariable;

  @override
  void paint(Canvas canvas, Size size) {
    Offset toPixel(double x, double y) {
      final px = (x - xMin) / (xMax - xMin) * size.width;
      final py = size.height - (y - yMin) / (yMax - yMin) * size.height;
      return Offset(px, py);
    }

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    final xStep = ((xMax - xMin) / 6).clamp(1, 20);
    for (var x = xMin; x <= xMax; x += xStep) {
      canvas.drawLine(toPixel(x, yMin), toPixel(x, yMax), grid);
    }
    final yStep = ((yMax - yMin) / 6).clamp(1, 20);
    for (var y = yMin; y <= yMax; y += yStep) {
      canvas.drawLine(toPixel(xMin, y), toPixel(xMax, y), grid);
    }

    final axis = Paint()
      ..color = Colors.white.withValues(alpha: 0.4)
      ..strokeWidth = 1.5;
    if (yMin <= 0 && yMax >= 0) {
      canvas.drawLine(toPixel(xMin, 0), toPixel(xMax, 0), axis);
    }
    if (xMin <= 0 && xMax >= 0) {
      canvas.drawLine(toPixel(0, yMin), toPixel(0, yMax), axis);
    }

    if (mode == 'parametric' &&
        parametricX != null &&
        parametricY != null) {
      final paint = Paint()
        ..color = AppTheme.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round;
      final path = Path();
      var started = false;
      const steps = 240;
      for (var i = 0; i <= steps; i++) {
        final t = tMin + (tMax - tMin) * i / steps;
        final vars = {...values, parameter: t};
        final x = parametricX!.evaluate(vars);
        final y = parametricY!.evaluate(vars);
        if (x.isNaN ||
            y.isNaN ||
            x.isInfinite ||
            y.isInfinite ||
            y < yMin - 1 ||
            y > yMax + 1) {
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
    } else {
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
          final vars = {...values, axisVariable: x};
          final y = curve.formula.evaluate(vars);
          if (y.isNaN ||
              y.isInfinite ||
              y < yMin - 1 ||
              y > yMax + 1) {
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
          canvas.drawLine(toPixel(x, yMin), toPixel(x, yMax), line);
        case 'hline':
          final y = marker.y?.evaluate(values);
          if (y == null || y.isNaN || y.isInfinite) break;
          final line = Paint()
            ..color = color.withValues(alpha: 0.55)
            ..strokeWidth = 2;
          canvas.drawLine(toPixel(xMin, y), toPixel(xMax, y), line);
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
