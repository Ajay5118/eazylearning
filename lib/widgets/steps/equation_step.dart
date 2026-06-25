import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/lesson_step.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/equation_latex.dart';
import '../../widgets/common/responsive_latex.dart';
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
          child: LayoutBuilder(
            builder: (context, constraints) {
              return ResponsiveLatex(
                latex: _latex,
                maxWidth: constraints.maxWidth,
                fontSize: 36,
              );
            },
          ),
        ),
      ),
    );
  }
}
