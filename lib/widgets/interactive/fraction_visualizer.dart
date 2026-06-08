import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Drag numerator/denominator sliders; an animated pie and the decimal value
/// update live.
class FractionVisualizer extends StatefulWidget {
  const FractionVisualizer({
    super.key,
    this.maxDenominator = 12,
    this.onInteracted,
    this.onUnitTick,
  });

  final int maxDenominator;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory FractionVisualizer.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    return FractionVisualizer(
      maxDenominator: (params['max_denominator'] as num?)?.toInt() ?? 12,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<FractionVisualizer> createState() => _FractionVisualizerState();
}

class _FractionVisualizerState extends State<FractionVisualizer> {
  int _num = 1;
  int _den = 2;
  bool _interacted = false;

  void _touch() {
    if (!_interacted) {
      _interacted = true;
      widget.onInteracted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = _num / _den;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: value, end: value),
          duration: const Duration(milliseconds: 300),
          builder: (context, t, _) => CustomPaint(
            size: const Size(180, 180),
            painter: _PiePainter(fraction: t.clamp(0, 1)),
          ),
        ),
        const SizedBox(height: 12),
        Text('$_num / $_den  =  ${value.toStringAsFixed(3)}',
            style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppTheme.accent)),
        const SizedBox(height: 12),
        _row('Numerator', _num, 0, _den, (v) {
          setState(() => _num = v);
          widget.onUnitTick?.call();
          _touch();
        }),
        _row('Denominator', _den, 1, widget.maxDenominator, (v) {
          setState(() {
            _den = v;
            if (_num > _den) _num = _den;
          });
          widget.onUnitTick?.call();
          _touch();
        }),
      ],
    );
  }

  Widget _row(String label, int value, int min, int max,
      ValueChanged<int> onChanged) {
    return Row(
      children: [
        SizedBox(
            width: 108,
            child: Text('$label: $value',
                style: const TextStyle(fontWeight: FontWeight.w700))),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: math.max(1, max - min),
            activeColor: AppTheme.accent,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  _PiePainter({required this.fraction});
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
        center: size.center(Offset.zero), radius: size.width / 2 - 4);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      true,
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * fraction,
      true,
      Paint()..color = AppTheme.accent,
    );
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(covariant _PiePainter old) => old.fraction != fraction;
}
