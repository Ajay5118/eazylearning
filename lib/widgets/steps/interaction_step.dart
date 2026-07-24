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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void tick() {
      ref.read(hapticServiceProvider).fire(step.haptic ?? 'tick_per_unit');
      ref.read(audioServiceProvider).play(step.sound ?? 'tick_per_unit');
    }

    return StepFrame(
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
      child: _build(step.widgetName, step.params, onInteracted, tick),
    );
  }

  Widget _build(
    String name,
    Map<String, dynamic> params,
    VoidCallback onInteracted,
    VoidCallback onTick,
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
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'FillBlankWidget':
        return FillBlankWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'MatchPairsWidget':
        return MatchPairsWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'SortStepsWidget':
        return SortStepsWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
      case 'TapToIdentifyWidget':
        return TapToIdentifyWidget.fromParams(params,
            onInteracted: onInteracted, onUnitTick: onTick);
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
