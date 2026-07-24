import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/models/lesson_step.dart';
import '../../core/models/reaction_step_content.dart';
import '../common/responsive_latex.dart';
import 'step_frame.dart';

/// A staged reaction explainer: facts, a multi-format equation, and a
/// particle animation that plays reactants → transition → products
/// (e.g. NCERT Activity 1.1 — magnesium burning in air).
class ReactionStepView extends StatefulWidget {
  const ReactionStepView({
    super.key,
    required this.step,
    required this.onInteracted,
    required this.satisfied,
  });

  final ReactionStep step;
  final VoidCallback onInteracted;
  final bool satisfied;

  @override
  State<ReactionStepView> createState() => _ReactionStepViewState();
}

class _ReactionStepViewState extends State<ReactionStepView> {
  void _markSeen() {
    if (!widget.satisfied) widget.onInteracted();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final equation = step.equation;
    final stages = step.animation?.stages ?? const [];

    return StepFrame(
      badge: 'Reaction',
      caption: step.subtitle,
      footer: widget.satisfied
          ? null
          : TextButton(
              onPressed: _markSeen,
              child: const Text('Got it — continue'),
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            step.title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          if (stages.isNotEmpty) ...[
            const SizedBox(height: 18),
            _ReactionStagePlayer(stages: stages, onFinished: _markSeen),
          ],
          if (step.animation?.bondLegend.isNotEmpty ?? false) ...[
            const SizedBox(height: 10),
            _BondLegend(legend: step.animation!.bondLegend),
          ],
          if (equation != null) ...[
            const SizedBox(height: 22),
            _ReactionEquationBlock(equation: equation),
          ],
          if (step.facts.isNotEmpty) ...[
            const SizedBox(height: 22),
            _FactsList(facts: step.facts),
          ],
          if (step.observableChanges.isNotEmpty ||
              step.colorBefore != null) ...[
            const SizedBox(height: 16),
            _ObservationChips(
              colorBefore: step.colorBefore,
              colorAfter: step.colorAfter,
              observableChanges: step.observableChanges,
            ),
          ],
        ],
      ),
    );
  }
}

/// Auto-advancing sequence of [ReactionStageSpec] frames, crossfading between
/// stages and overlaying a visual effect (flame, settling powder, ...) when
/// one is named. A dot per stage lets the student jump around after it plays.
class _ReactionStagePlayer extends StatefulWidget {
  const _ReactionStagePlayer({required this.stages, required this.onFinished});

  final List<ReactionStageSpec> stages;
  final VoidCallback onFinished;

  @override
  State<_ReactionStagePlayer> createState() => _ReactionStagePlayerState();
}

class _ReactionStagePlayerState extends State<_ReactionStagePlayer> {
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleNext();
  }

  void _scheduleNext() {
    _timer?.cancel();
    final stage = widget.stages[_index];
    _timer = Timer(Duration(milliseconds: stage.durationMs), () {
      if (!mounted) return;
      if (_index < widget.stages.length - 1) {
        setState(() => _index++);
        _scheduleNext();
      } else {
        widget.onFinished();
      }
    });
  }

  void _jumpTo(int i) {
    if (i == _index) return;
    setState(() => _index = i);
    _scheduleNext();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = widget.stages[_index];
    return Column(
      children: [
        Container(
          height: 200,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            child: _StageView(key: ValueKey(stage.id), stage: stage),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.stages.length; i++)
              GestureDetector(
                onTap: () => _jumpTo(i),
                child: Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _index
                        ? AppTheme.accent
                        : Colors.white.withValues(alpha: 0.25),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          stage.description,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: Colors.white.withValues(alpha: 0.75),
          ),
        ),
        if (stage.caution != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
            ),
            child: Text(
              stage.caution!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: Colors.amber),
            ),
          ),
        ],
      ],
    );
  }
}

class _StageView extends StatelessWidget {
  const _StageView({super.key, required this.stage});

  final ReactionStageSpec stage;

  static const _knownPositions = {'left', 'right', 'center', 'top', 'bottom'};

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        if (stage.effect == 'white_flame') const _WhiteFlameEffect(),
        if (stage.effect == 'settle_powder') const _SettlePowderEffect(),
        if (stage.effect == 'bubbling') const _BubblingEffect(),
        if (stage.atoms.isNotEmpty) _BondDiagramView(stage: stage),
        if (stage.atoms.isEmpty && stage.molecules.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 28, 16, 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _MoleculeColumn(molecules: _forPosition('top')),
                Row(
                  children: [
                    Expanded(child: _MoleculeColumn(molecules: _forPosition('left'))),
                    Expanded(child: _MoleculeColumn(molecules: _forPosition('center'))),
                    Expanded(child: _MoleculeColumn(molecules: _forPosition('right'))),
                  ],
                ),
                _MoleculeColumn(molecules: _forPosition('bottom')),
              ],
            ),
          ),
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Text(
            stage.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ),
      ],
    );
  }

  /// Molecules at a named position; any position the backend sends that we
  /// don't explicitly lay out (not just left/right/center/top/bottom) falls
  /// back into the centre so content is never silently dropped.
  List<ReactionMoleculeSpec> _forPosition(String position) {
    if (position == 'center') {
      return stage.molecules
          .where((m) => m.position == 'center' || !_knownPositions.contains(m.position))
          .toList();
    }
    return stage.molecules.where((m) => m.position == position).toList();
  }
}

/// Parses a `#RRGGBB` hex string into a [Color], falling back gracefully if
/// it's missing or malformed.
Color _hexColor(String? hex, {Color fallback = Colors.white70}) {
  if (hex == null || hex.isEmpty) return fallback;
  try {
    return Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));
  } catch (_) {
    return fallback;
  }
}

/// Renders a `mode: "bond_structure"` stage: atoms placed at their
/// normalized (x, y) position, connected by bonds drawn per their type
/// (single/double solid lines, ionic dashed) — plus any bonds this stage
/// shows breaking, drawn faded and dashed regardless of their original type.
class _BondDiagramView extends StatelessWidget {
  const _BondDiagramView({required this.stage});

  final ReactionStageSpec stage;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _BondPainter(stage: stage, size: size)),
              ),
              for (final atom in stage.atoms)
                Positioned(
                  left: atom.x * size.width - atom.radius,
                  top: atom.y * size.height - atom.radius,
                  width: atom.radius * 2,
                  height: atom.radius * 2,
                  child: _AtomBubble(atom: atom),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BondPainter extends CustomPainter {
  _BondPainter({required this.stage, required this.size});

  final ReactionStageSpec stage;
  final Size size;

  Offset? _posOf(String id) {
    for (final a in stage.atoms) {
      if (a.id == id) return Offset(a.x * size.width, a.y * size.height);
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size _) {
    for (final b in stage.breakingBonds) {
      _drawBond(canvas, b, breaking: true);
    }
    for (final b in stage.bonds) {
      _drawBond(canvas, b, breaking: false);
    }
  }

  void _drawBond(Canvas canvas, ReactionBondEdge bond, {required bool breaking}) {
    final a = _posOf(bond.from);
    final b = _posOf(bond.to);
    if (a == null || b == null) return;

    final baseColor = _hexColor(bond.color, fallback: _colorForType(bond.type));
    final color = breaking ? baseColor.withValues(alpha: 0.4) : baseColor;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    // Ionic bonds represent electron transfer rather than a shared pair, so
    // they're always dashed; a breaking bond is dashed too regardless of type.
    final dashed = breaking || bond.type == 'ionic';

    if (bond.type == 'double') {
      final offset = _perpendicular(a, b) * 4;
      _drawLine(canvas, a + offset, b + offset, paint, dashed: dashed);
      _drawLine(canvas, a - offset, b - offset, paint, dashed: dashed);
    } else {
      _drawLine(canvas, a, b, paint, dashed: dashed);
    }
  }

  Offset _perpendicular(Offset a, Offset b) {
    final d = b - a;
    final len = d.distance;
    if (len == 0) return Offset.zero;
    return Offset(-d.dy / len, d.dx / len);
  }

  void _drawLine(Canvas canvas, Offset a, Offset b, Paint paint, {required bool dashed}) {
    if (!dashed) {
      canvas.drawLine(a, b, paint);
      return;
    }
    const dashLength = 6.0;
    const gapLength = 5.0;
    final total = (b - a).distance;
    if (total == 0) return;
    final direction = (b - a) / total;
    var travelled = 0.0;
    while (travelled < total) {
      final segStart = a + direction * travelled;
      final segEnd = a + direction * math.min(travelled + dashLength, total);
      canvas.drawLine(segStart, segEnd, paint);
      travelled += dashLength + gapLength;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'ionic':
        return const Color(0xFFAB47BC);
      case 'double':
        return const Color(0xFFEF5350);
      default:
        return Colors.white70;
    }
  }

  @override
  bool shouldRepaint(covariant _BondPainter oldDelegate) => oldDelegate.stage != stage;
}

class _AtomBubble extends StatelessWidget {
  const _AtomBubble({required this.atom});

  final ReactionAtomNode atom;

  @override
  Widget build(BuildContext context) {
    final base = _hexColor(atom.color);
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: [Color.lerp(base, Colors.white, 0.4)!, base],
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        atom.label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// Small always-visible key explaining what each bond type/style means
/// (e.g. "ionic — electron transfer, shown dashed").
class _BondLegend extends StatelessWidget {
  const _BondLegend({required this.legend});

  final Map<String, String> legend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in legend.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${entry.key}: ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: entry.value),
                  ],
                ),
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MoleculeColumn extends StatelessWidget {
  const _MoleculeColumn({required this.molecules});

  final List<ReactionMoleculeSpec> molecules;

  @override
  Widget build(BuildContext context) {
    if (molecules.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final m in molecules) _MoleculeGlyph(spec: m),
      ],
    );
  }
}

/// Renders one molecule spec as `count` shaded spheres (or a rounded ribbon
/// for `shape: "ribbon"`), labeled with its display formula.
class _MoleculeGlyph extends StatelessWidget {
  const _MoleculeGlyph({required this.spec});

  final ReactionMoleculeSpec spec;

  Color get _color {
    try {
      final hex = spec.color.replaceFirst('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return Colors.white70;
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = _color;
    final isRibbon = spec.shape == 'ribbon';
    final count = spec.count.clamp(1, 6);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: -spec.size * 0.25,
            children: [
              for (var i = 0; i < count; i++)
                isRibbon
                    ? Container(
                        width: spec.size * 0.5,
                        height: spec.size,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [base, base.withValues(alpha: 0.6)],
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      )
                    : Container(
                        width: spec.size,
                        height: spec.size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            center: const Alignment(-0.3, -0.4),
                            colors: [
                              Color.lerp(base, Colors.white, 0.5)!,
                              base,
                            ],
                          ),
                        ),
                      ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            spec.display,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pulsing radial glow standing in for a bright exothermic flame.
class _WhiteFlameEffect extends StatefulWidget {
  const _WhiteFlameEffect();

  @override
  State<_WhiteFlameEffect> createState() => _WhiteFlameEffectState();
}

class _WhiteFlameEffectState extends State<_WhiteFlameEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final glow = 0.55 + 0.35 * _controller.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: glow),
                    Colors.amberAccent.withValues(alpha: glow * 0.6),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            const Icon(Icons.local_fire_department, color: Colors.white, size: 40),
          ],
        );
      },
    );
  }
}

/// A few white particles drifting down and settling, standing in for the
/// powder product forming.
class _SettlePowderEffect extends StatefulWidget {
  const _SettlePowderEffect();

  @override
  State<_SettlePowderEffect> createState() => _SettlePowderEffectState();
}

class _SettlePowderEffectState extends State<_SettlePowderEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final _rand = math.Random(7);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dxs = List.generate(10, (_) => _rand.nextDouble() * 160 - 80);
    final delays = List.generate(10, (i) => i / 10);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Stack(
          alignment: Alignment.topCenter,
          children: [
            for (var i = 0; i < dxs.length; i++)
              Builder(builder: (context) {
                final t = ((_controller.value - delays[i]) / (1 - delays[i]))
                    .clamp(0.0, 1.0);
                return Positioned(
                  top: 10 + 70 * t,
                  left: 90 + dxs[i],
                  child: Opacity(
                    opacity: (1 - t * 0.4).clamp(0.0, 1.0),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

/// Small bubbles rising and fading out, standing in for gas evolving out of
/// solution (e.g. hydrogen from a metal + acid displacement reaction).
class _BubblingEffect extends StatefulWidget {
  const _BubblingEffect();

  @override
  State<_BubblingEffect> createState() => _BubblingEffectState();
}

class _BubblingEffectState extends State<_BubblingEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final _rand = math.Random(3);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dxs = List.generate(8, (_) => _rand.nextDouble() * 140 - 70);
    final phases = List.generate(8, (i) => i / 8);
    final sizes = List.generate(8, (_) => 5 + _rand.nextDouble() * 5);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Stack(
          alignment: Alignment.bottomCenter,
          children: [
            for (var i = 0; i < dxs.length; i++)
              Builder(builder: (context) {
                final t = (_controller.value + phases[i]) % 1.0;
                return Positioned(
                  bottom: 10 + 130 * t,
                  left: 90 + dxs[i] + 6 * math.sin(t * math.pi * 3),
                  child: Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    child: Container(
                      width: sizes[i],
                      height: sizes[i],
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.lightBlueAccent.withValues(alpha: 0.6),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class _ReactionEquationBlock extends StatelessWidget {
  const _ReactionEquationBlock({required this.equation});

  final ReactionEquationSpec equation;

  @override
  Widget build(BuildContext context) {
    final latex = equation.latex;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (latex != null && latex.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) => ResponsiveLatex(
              latex: latex,
              maxWidth: constraints.maxWidth,
              fontSize: 26,
            ),
          )
        else
          Text(
            equation.balanced ?? equation.word ?? equation.skeletal ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        if (equation.word != null) ...[
          const SizedBox(height: 8),
          Text(
            equation.word!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
        ],
        if (equation.conditions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final c in equation.conditions)
                Chip(
                  label: Text(c),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  labelStyle: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _FactsList extends StatelessWidget {
  const _FactsList({required this.facts});

  final List<String> facts;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Did you know?',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
          for (final fact in facts)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
                  Expanded(
                    child: Text(
                      fact,
                      style: const TextStyle(fontSize: 14, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ObservationChips extends StatelessWidget {
  const _ObservationChips({
    required this.colorBefore,
    required this.colorAfter,
    required this.observableChanges,
  });

  final String? colorBefore;
  final String? colorAfter;
  final List<String> observableChanges;

  static const _labels = {
    'colour_change': 'Colour change',
    'color_change': 'Colour change',
    'light_emission': 'Light emitted',
    'heat_release': 'Heat released',
    'heat_absorption': 'Heat absorbed',
    'state_change': 'State change',
    'gas_evolution': 'Gas evolved',
    'precipitate_formation': 'Precipitate formed',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (colorBefore != null && colorAfter != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$colorBefore  →  $colorAfter',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final change in observableChanges)
              Chip(
                label: Text(_labels[change] ?? change),
                visualDensity: VisualDensity.compact,
                backgroundColor: AppTheme.accent.withValues(alpha: 0.15),
                labelStyle: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ],
    );
  }
}
