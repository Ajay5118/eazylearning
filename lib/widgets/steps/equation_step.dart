import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../../core/models/lesson_step.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/equation_latex.dart';
import 'step_frame.dart';

/// Renders an equation with LaTeX. Optional token-by-token reveal animates
/// opacity while haptic/sound fire on each tick.
class EquationStepView extends ConsumerStatefulWidget {
  const EquationStepView({super.key, required this.step});

  final EquationStep step;

  @override
  ConsumerState<EquationStepView> createState() => _EquationStepViewState();
}

class _EquationStepViewState extends ConsumerState<EquationStepView> {
  static const _revealSteps = 6;

  late final String _latex;
  int _revealStep = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _latex = resolveEquationLatex(
      latex: widget.step.latex,
      equation: widget.step.equation,
    );

    if (widget.step.animation == 'token_by_token') {
      _startReveal();
    } else {
      _revealStep = _revealSteps;
    }
  }

  void _startReveal() {
    _timer = Timer.periodic(const Duration(milliseconds: 320), (t) {
      if (_revealStep >= _revealSteps) {
        t.cancel();
        return;
      }
      setState(() => _revealStep++);
      ref.read(hapticServiceProvider).fire(widget.step.haptic ?? 'tick_per_token');
      ref.read(audioServiceProvider).play(widget.step.sound ?? 'key_click');
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opacity = _revealStep / _revealSteps;

    return StepFrame(
      badge: 'Key idea',
      caption: widget.step.caption,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 280),
        opacity: opacity.clamp(0.0, 1.0),
        child: AnimatedScale(
          duration: const Duration(milliseconds: 280),
          scale: 0.92 + 0.08 * opacity,
          child: Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: _LatexEquation(latex: _latex),
            ),
          ),
        ),
      ),
    );
  }
}

class _LatexEquation extends StatelessWidget {
  const _LatexEquation({required this.latex});

  final String latex;

  static const _style = TextStyle(
    fontSize: 36,
    color: Colors.white,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    try {
      return Math.tex(
        latex,
        mathStyle: MathStyle.display,
        textStyle: _style,
        onErrorFallback: (err) => _fallback(err.message),
      );
    } catch (e) {
      return _fallback(e.toString());
    }
  }

  Widget _fallback(String message) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          latex,
          textAlign: TextAlign.center,
          style: _style.copyWith(fontSize: 28),
        ),
        if (message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ),
      ],
    );
  }
}
