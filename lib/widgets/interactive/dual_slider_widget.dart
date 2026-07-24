import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/formula.dart';
import '../../core/utils/json_coerce.dart';

/// Sliders (one per variable) that drive a live formula output.
///
/// JSON params:
/// ```json
/// { "variables": ["r","h"], "ranges": {"r":[1,10],"h":[1,20]},
///   "output": "Volume", "formula": "PI * r * r * h" }
/// ```
class DualSliderWidget extends StatefulWidget {
  const DualSliderWidget({
    super.key,
    required this.variables,
    required this.ranges,
    required this.formula,
    this.outputLabel = 'Result',
    this.outputUnit = '',
    this.defaults = const {},
    this.onInteracted,
    this.onUnitTick,
  });

  final List<String> variables;
  final Map<String, List<double>> ranges;
  final String formula;
  final String outputLabel;
  final String outputUnit;
  final Map<String, double> defaults;

  /// Fired once the student has dragged meaningfully (unlocks the step).
  final VoidCallback? onInteracted;

  /// Fired each time a slider crosses an integer unit (for tick haptic/sound).
  final VoidCallback? onUnitTick;

  factory DualSliderWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final vars =
        (params['variables'] as List?)?.map((e) => e.toString()).toList() ??
            const ['x'];
    final rawRanges = (params['ranges'] as Map?) ?? const {};
    final ranges = <String, List<double>>{};
    for (final v in vars) {
      final r = (rawRanges[v] as List?)?.map((e) => (e as num).toDouble()).toList();
      ranges[v] = (r != null && r.length == 2) ? r : [0, 10];
    }
    final defaults = <String, double>{};
    final rawDefaults = params['defaults'];
    if (rawDefaults is Map) {
      for (final e in rawDefaults.entries) {
        if (e.value is num) defaults[e.key.toString()] = (e.value as num).toDouble();
      }
    }
    return DualSliderWidget(
      variables: vars,
      ranges: ranges,
      formula: jsonStringOr(params['formula'], '0'),
      outputLabel: jsonStringOr(params['output'], 'Result'),
      outputUnit: jsonStringOr(params['unit']),
      defaults: defaults,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<DualSliderWidget> createState() => _DualSliderWidgetState();
}

class _DualSliderWidgetState extends State<DualSliderWidget> {
  late final Map<String, double> _values;
  late final Formula _formula;
  bool _interacted = false;

  @override
  void initState() {
    super.initState();
    _formula = Formula.parse(widget.formula);
    _values = {
      for (final v in widget.variables)
        v: widget.defaults[v] ??
            ((widget.ranges[v]![0] + widget.ranges[v]![1]) / 2).roundToDouble(),
    };
  }

  void _onChanged(String v, double value) {
    final old = _values[v]!.round();
    setState(() => _values[v] = value);
    if (value.round() != old) widget.onUnitTick?.call();
    if (!_interacted) {
      _interacted = true;
      widget.onInteracted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final output = _formula.evaluate(_values);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Live output counter.
        TweenAnimationBuilder<double>(
          tween: Tween(begin: output, end: output),
          duration: const Duration(milliseconds: 200),
          builder: (context, value, _) {
            return Column(
              children: [
                Text(widget.outputLabel.toUpperCase(),
                    style: TextStyle(
                        letterSpacing: 1.5,
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 12)),
                const SizedBox(height: 4),
                Text(
                  value.isNaN
                      ? '—'
                      : '${value.toStringAsFixed(2)} ${widget.outputUnit}',
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.accent,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        for (final v in widget.variables)
          _LabeledSlider(
            label: v,
            value: _values[v]!,
            min: widget.ranges[v]![0],
            max: widget.ranges[v]![1],
            onChanged: (val) => _onChanged(v, val),
          ),
      ],
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final divisions = (max - min).round().clamp(1, 1000);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {},
        onHorizontalDragUpdate: (_) {},
        child: Row(
          children: [
            SizedBox(
              width: 56,
              child: Text(
                '$label = ${value.toStringAsFixed(0)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: Slider(
                value: value,
                min: min,
                max: max,
                divisions: divisions,
                activeColor: AppTheme.accent,
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
