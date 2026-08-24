import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/lesson_step.dart';
import '../../core/providers/providers.dart';
import '../interactive/balance_equation_widget.dart';
import '../interactive/chemistry_activity_widget.dart';
import '../interactive/division_bees_widget.dart';
import '../interactive/coordinate_geometry_widget.dart';
import '../interactive/cylinder_explorer_3d.dart';
import '../interactive/draggable_blocks_widget.dart';
import '../interactive/dual_slider_widget.dart';
import '../interactive/fill_blank_widget.dart';
import '../interactive/fraction_visualizer.dart';
import '../interactive/match_pairs_widget.dart';
import '../interactive/graph_plotter_widget.dart';
import '../interactive/projectile_simulator.dart';
import '../interactive/sort_steps_widget.dart';
import '../interactive/tap_to_identify_widget.dart';
import 'step_frame.dart';

/// Renders an "interaction" step. The step is gated on `interact`, so the
/// chosen widget calls [onInteracted] once the student engages with it.
class InteractionStepView extends ConsumerWidget {
  const InteractionStepView({
    super.key,
    required this.step,
    required this.onInteracted,
    required this.satisfied,
  });

  final InteractionStep step;
  final VoidCallback onInteracted;
  final bool satisfied;

  /// Widgets whose backend `sound`/`haptic` mean "played once when solved"
  /// (they already carry their own `success_message`), as opposed to
  /// continuous-drag widgets (sliders, graphs) where the same fields mean
  /// "played on every tick while dragging". FillBlankWidget, MatchPairsWidget
  /// and SortStepsWidget are excluded — they already play their own
  /// correct/wrong sound per attempt via [onAnswerResult], so adding this
  /// too would double up the audio.
  static const _discreteSolveWidgets = {
    'BalanceEquationWidget',
    'TapToIdentifyWidget',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDiscrete = _discreteSolveWidgets.contains(step.widgetName);

    void tick() {
      ref.read(hapticServiceProvider).fire(
            isDiscrete ? 'buzz_on_drag' : (step.haptic ?? 'tick_per_unit'),
          );
      ref.read(audioServiceProvider).play(
            isDiscrete ? 'tick_per_unit' : (step.sound ?? 'tick_per_unit'),
          );
    }

    void onSolved() {
      if (isDiscrete) {
        ref.read(hapticServiceProvider).fire(step.haptic ?? 'success');
        ref.read(audioServiceProvider).play(step.sound ?? 'success_chime');
      }
      onInteracted();
    }

    void onAnswerResult(bool correct) {
      ref.read(hapticServiceProvider).fire(
            correct ? 'double_burst' : 'single_hard',
          );
      ref.read(audioServiceProvider).play(
            correct ? 'correct_answer' : 'wrong_answer',
          );
    }

    final hint = step.params['hint'] as String?;

    return Stack(
      children: [
        StepFrame(
          badge: 'Try it',
          caption: step.caption,
          footer: satisfied
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle, color: AppTheme.accent, size: 18),
                    const SizedBox(width: 6),
                    Text('Nice — keep scrolling',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
                  ],
                )
              : Text('Interact to continue',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
          child: _build(step.widgetName, step.params, onInteracted, onSolved, tick, onAnswerResult),
        ),
        if (hint != null && hint.isNotEmpty)
          Positioned(top: 8, right: 8, child: _HintFab(hint: hint)),
      ],
    );
  }

  Widget _build(
    String name,
    Map<String, dynamic> params,
    VoidCallback onInteracted,
    VoidCallback onSolved,
    VoidCallback onTick,
    ValueChanged<bool> onAnswerResult,
  ) {
    switch (name) {
      case 'CylinderExplorer3D':
        return CylinderExplorer3D.fromParams(params,
            controllable: true, onInteracted: onInteracted, onUnitTick: onTick);
      case 'DualSliderWidget':
        return DualSliderWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'GraphPlotterWidget':
        return GraphPlotterWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'CoordinateGeometryWidget':
        return CoordinateGeometryWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'DivisionBeesWidget':
        return DivisionBeesWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'ChemistryActivityWidget':
        return ChemistryActivityWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'BalanceEquationWidget':
        return BalanceEquationWidget.fromParams(params,
            onInteracted: onSolved, onUnitTick: onTick);
      case 'FillBlankWidget':
        return FillBlankWidget.fromParams(params,
            onInteracted: onInteracted,
            onUnitTick: onTick,
            onAnswerResult: onAnswerResult);
      case 'MatchPairsWidget':
        return MatchPairsWidget.fromParams(params,
            onInteracted: onInteracted,
            onUnitTick: onTick,
            onAnswerResult: onAnswerResult);
      case 'SortStepsWidget':
        return SortStepsWidget.fromParams(params,
            onInteracted: onInteracted,
            onUnitTick: onTick,
            onAnswerResult: onAnswerResult);
      case 'TapToIdentifyWidget':
        return TapToIdentifyWidget.fromParams(params,
            onInteracted: onSolved, onUnitTick: onTick);
      case 'ProjectileSimulator':
        return ProjectileSimulator.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'DraggableBlocksWidget':
        return DraggableBlocksWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'FractionVisualizer':
        return FractionVisualizer.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      default:
        return _PlaceholderInteraction(name: name, onInteracted: onInteracted);
    }
  }
}

/// A single hint affordance fixed to the top-right corner of every
/// interaction step — replaces each widget rendering its own inline hint
/// toggle at a different spot (and eating vertical space).
class _HintFab extends StatefulWidget {
  const _HintFab({required this.hint});

  final String hint;

  @override
  State<_HintFab> createState() => _HintFabState();
}

class _HintFabState extends State<_HintFab> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Material(
          color: Colors.black.withValues(alpha: 0.35),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                _open ? Icons.lightbulb : Icons.lightbulb_outline,
                color: AppTheme.accent,
                size: 20,
              ),
            ),
          ),
        ),
        if (_open)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            constraints: const BoxConstraints(maxWidth: 220),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              widget.hint,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
            ),
          ),
      ],
    );
  }
}

class _PlaceholderInteraction extends StatelessWidget {
  const _PlaceholderInteraction({required this.name, required this.onInteracted});
  final String name;
  final VoidCallback onInteracted;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Interactive widget "$name" coming soon',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: onInteracted,
          child: const Text('Mark as explored'),
        ),
      ],
    );
  }
}
