import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/lesson_step.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/equation_latex.dart';
import '../../widgets/common/responsive_latex.dart';
import '../../widgets/common/theory_blocks_view.dart';
import '../../widgets/interactive/reaction_diagram_widget.dart';
import 'step_frame.dart';

/// Renders an equation with LaTeX. Optional token-by-token reveal animates
/// opacity while haptic/sound fire on each tick.
class EquationStepView extends ConsumerStatefulWidget {
  const EquationStepView({
    super.key,
    required this.step,
    this.active = true,
  });

  final EquationStep step;

  /// True when this step is on screen — drives diagram replay on scroll-back.
  final bool active;

  @override
  ConsumerState<EquationStepView> createState() => _EquationStepViewState();
}

class _EquationStepViewState extends ConsumerState<EquationStepView> {
  static const _revealSteps = 6;

  late String _latex;
  int _revealStep = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _resolveFromStep(widget.step);
  }

  /// Placeholder steps (from the API, before their real content has loaded)
  /// carry an empty equation/latex. Once `loadStepContent` swaps in the real
  /// content, the list keeps this same State alive and calls
  /// [didUpdateWidget] instead of re-running [initState] — so the resolved
  /// LaTeX and reveal animation must be recomputed here too, or the step
  /// stays stuck showing the placeholder's (empty) equation forever.
  @override
  void didUpdateWidget(covariant EquationStepView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step.equation != widget.step.equation ||
        oldWidget.step.latex != widget.step.latex ||
        oldWidget.step.animation != widget.step.animation) {
      setState(() => _resolveFromStep(widget.step));
    }
  }

  void _resolveFromStep(EquationStep step) {
    _timer?.cancel();
    _latex = resolveEquationLatex(latex: step.latex, equation: step.equation);

    if (step.animation == 'token_by_token') {
      _revealStep = 0;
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
    final diagramReady = _revealStep >= _revealSteps;
    final diagram = widget.step.reactionDiagram;

    return StepFrame(
      badge: 'Key idea',
      caption: widget.step.caption,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.step.title != null && widget.step.title!.isNotEmpty) ...[
            Text(
              widget.step.title!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
          ],
          AnimatedOpacity(
            duration: const Duration(milliseconds: 280),
            opacity: opacity.clamp(0.0, 1.0),
            child: AnimatedScale(
              duration: const Duration(milliseconds: 280),
              scale: 0.92 + 0.08 * opacity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return ResponsiveLatex(
                        latex: _latex,
                        maxWidth: constraints.maxWidth,
                        fontSize: 36,
                      );
                    },
                  ),
                  if (widget.step.wordEquation != null) ...[
                    const SizedBox(height: 20),
                    _WordEquation(
                      wordEquation: widget.step.wordEquation!,
                      reactantsLabel: widget.step.reactantsLabel ?? 'Reactants',
                      productsLabel: widget.step.productsLabel ?? 'Product',
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (diagram != null && diagramReady) ...[
            const SizedBox(height: 24),
            ReactionDiagramView(
              spec: diagram,
              active: widget.active,
            ),
          ],
          if (widget.step.captionBlocks.isNotEmpty) ...[
            const SizedBox(height: 24),
            TheoryBlocksView(blocks: widget.step.captionBlocks),
          ],
        ],
      ),
    );
  }
}

/// Word-equation shown below the symbolic equation, with "(Reactants)" /
/// "(Product)" labels under each side — matching the textbook layout.
class _WordEquation extends StatelessWidget {
  const _WordEquation({
    required this.wordEquation,
    required this.reactantsLabel,
    required this.productsLabel,
  });

  final String wordEquation;
  final String reactantsLabel;
  final String productsLabel;

  static const _arrowGap = 28.0;

  @override
  Widget build(BuildContext context) {
    final arrowMatch = RegExp(r'(→|->)').firstMatch(wordEquation);
    final textStyle = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.85),
    );
    final labelStyle = TextStyle(
      fontSize: 13,
      fontStyle: FontStyle.italic,
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
    );

    if (arrowMatch == null) {
      return Text(wordEquation, textAlign: TextAlign.center, style: textStyle);
    }

    final left = wordEquation.substring(0, arrowMatch.start).trim();
    final right = wordEquation.substring(arrowMatch.end).trim();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(left, textAlign: TextAlign.end, style: textStyle),
            ),
            SizedBox(
              width: _arrowGap,
              child: Text('→', textAlign: TextAlign.center, style: textStyle),
            ),
            Flexible(
              child: Text(right, textAlign: TextAlign.start, style: textStyle),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '($reactantsLabel)',
                textAlign: TextAlign.end,
                style: labelStyle,
              ),
            ),
            SizedBox(width: _arrowGap),
            Flexible(
              child: Text(
                '($productsLabel)',
                textAlign: TextAlign.start,
                style: labelStyle,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
