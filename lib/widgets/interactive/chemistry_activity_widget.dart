import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../app/theme.dart';

/// NCERT Class 10 Chemistry — hands-on activity simulations driven by JSON
/// `mode`. Each mode mirrors a textbook Activity (1.1–1.11).
class ChemistryActivityWidget extends StatefulWidget {
  const ChemistryActivityWidget({
    super.key,
    required this.mode,
    this.variant,
    this.onInteracted,
    this.onUnitTick,
  });

  final String mode;
  final String? variant;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory ChemistryActivityWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    return ChemistryActivityWidget(
      mode: (params['mode'] as String?) ?? 'clues',
      variant: params['variant'] as String?,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<ChemistryActivityWidget> createState() =>
      _ChemistryActivityWidgetState();
}

class _ChemistryActivityWidgetState extends State<ChemistryActivityWidget>
    with SingleTickerProviderStateMixin {
  bool _done = false;
  late AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _complete() {
    if (_done) return;
    setState(() => _done = true);
    widget.onUnitTick?.call();
    widget.onInteracted?.call();
  }

  @override
  Widget build(BuildContext context) {
    return switch (widget.mode) {
      'precipitate' => _PrecipitateLab(
          variant: widget.variant ?? 'yellow',
          onComplete: _complete,
          done: _done,
        ),
      'gas_evolution' => _GasEvolutionLab(onComplete: _complete, done: _done),
      'thermic' => _ThermicLab(onComplete: _complete, done: _done),
      'displacement' => _DisplacementLab(onComplete: _complete, done: _done),
      'decomposition' => _DecompositionLab(onComplete: _complete, done: _done),
      'photolysis' => _PhotolysisLab(onComplete: _complete, done: _done),
      'electrolysis' => _ElectrolysisLab(onComplete: _complete, done: _done),
      'oxidation' => _OxidationLab(onComplete: _complete, done: _done),
      'daily_life' => _DailyLifeLab(onComplete: _complete, done: _done),
      'balance' => _BalanceLab(onComplete: _complete, done: _done),
      _ => _CluesLab(onComplete: _complete, done: _done),
    };
  }
}

// ─── Shared helpers ───────────────────────────────────────────────────────────

class _LabCard extends StatelessWidget {
  const _LabCard({required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (color ?? AppColors.darkSurface2).withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: child,
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? (color ?? AppTheme.accent).withValues(alpha: 0.35)
          : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: Colors.white.withValues(alpha: selected ? 1 : 0.85),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Activity 1.1 — reaction clues ────────────────────────────────────────────

class _CluesLab extends StatefulWidget {
  const _CluesLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_CluesLab> createState() => _CluesLabState();
}

class _CluesLabState extends State<_CluesLab> {
  int _scenario = 0;
  final Set<int> _picked = {};

  static const _scenarios = [
    (
      title: 'Burning magnesium ribbon (Activity 1.1)',
      correct: {0, 2, 3},
      options: [
        'Dazzling white flame',
        'Only shape changed',
        'White powder formed',
        'Heat released',
      ],
    ),
    (
      title: 'Zinc + dilute acid (Activity 1.3)',
      correct: {0, 3},
      options: [
        'Bubbles of gas',
        'No change at all',
        'Liquid turned black',
        'Flask feels warm',
      ],
    ),
  ];

  void _toggle(int i) {
    if (widget.done) return;
    setState(() {
      if (_picked.contains(i)) {
        _picked.remove(i);
      } else {
        _picked.add(i);
      }
    });
  }

  void _check() {
    final s = _scenarios[_scenario];
    if (_picked.length == s.correct.length &&
        _picked.containsAll(s.correct)) {
      if (_scenario < _scenarios.length - 1) {
        setState(() {
          _scenario++;
          _picked.clear();
        });
      } else {
        widget.onComplete();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _scenarios[_scenario];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s.title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          'Tap all signs of a chemical reaction you would observe.',
          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.65)),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < s.options.length; i++)
              _ChoiceChip(
                label: s.options[i],
                selected: _picked.contains(i),
                onTap: () => _toggle(i),
              ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: widget.done ? null : _check,
          child: Text(widget.done ? 'Done ✓' : 'Check observation'),
        ),
      ],
    );
  }
}

// ─── Activity 1.2 / 1.10 — precipitate ───────────────────────────────────────

class _PrecipitateLab extends StatefulWidget {
  const _PrecipitateLab({
    required this.variant,
    required this.onComplete,
    required this.done,
  });
  final String variant;
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_PrecipitateLab> createState() => _PrecipitateLabState();
}

class _PrecipitateLabState extends State<_PrecipitateLab> {
  bool _mixed = false;
  int? _answer;

  @override
  Widget build(BuildContext context) {
    final wantWhite = widget.variant == 'white';
    final correct = wantWhite ? 1 : 0;
    final doneLabel =
        wantWhite ? 'Barium sulphate (BaSO₄) ✓' : 'Lead iodide (PbI₂) ✓';
    final retryLabel =
        wantWhite ? 'Try again — Activity 1.10' : 'Try again — Activity 1.2';
    final precipColor =
        wantWhite ? const Color(0xFFE0E0E0) : const Color(0xFFFFF176);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _tube('Solution A', const Color(0xFF4FC3F7), !_mixed)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.add, color: Colors.white54),
            ),
            Expanded(child: _tube('Solution B', const Color(0xFFE1BEE7), !_mixed)),
          ],
        ),
        if (_mixed) ...[
          const SizedBox(height: 14),
          _LabCard(
            color: precipColor.withValues(alpha: 0.25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.grain, color: precipColor),
                const SizedBox(width: 8),
                const Text('Insoluble precipitate formed!',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text('What colour is the precipitate?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ChoiceChip(
                  label: 'Yellow',
                  selected: _answer == 0,
                  onTap: () => setState(() => _answer = 0),
                  color: const Color(0xFFFFF176),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ChoiceChip(
                  label: 'White',
                  selected: _answer == 1,
                  onTap: () => setState(() => _answer = 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: widget.done
                ? null
                : () {
                    if (_answer == correct) widget.onComplete();
                  },
            child: Text(
              widget.done
                  ? doneLabel
                  : (_answer != null && _answer != correct
                      ? retryLabel
                      : 'Confirm'),
            ),
          ),
        ] else
          FilledButton(
            onPressed: () => setState(() => _mixed = true),
            child: const Text('Mix the solutions'),
          ),
      ],
    );
  }

  Widget _tube(String label, Color liquid, bool clear) {
    return Column(
      children: [
        Container(
          height: 90,
          decoration: BoxDecoration(
            color: clear ? liquid.withValues(alpha: 0.35) : liquid.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white24, width: 2),
          ),
          child: Center(
            child: Text(label,
                style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.8))),
          ),
        ),
      ],
    );
  }
}

// ─── Activity 1.3 — gas evolution ───────────────────────────────────────────

class _GasEvolutionLab extends StatefulWidget {
  const _GasEvolutionLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_GasEvolutionLab> createState() => _GasEvolutionLabState();
}

class _GasEvolutionLabState extends State<_GasEvolutionLab> {
  bool _added = false;
  int? _gas;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _LabCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.science_outlined, color: AppTheme.accent),
                  const SizedBox(width: 8),
                  Text(_added ? 'Bubbles rising!' : 'Zn granules in test tube',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              if (_added)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('💨 💨 💨', style: TextStyle(fontSize: 22)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!_added)
          FilledButton(
            onPressed: () => setState(() => _added = true),
            child: const Text('Add dilute acid (Activity 1.3)'),
          )
        else ...[
          const Text('Which gas is evolved?',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _ChoiceChip(
                label: 'Hydrogen (H₂)',
                selected: _gas == 0,
                onTap: () => setState(() => _gas = 0),
              ),
              _ChoiceChip(
                label: 'Oxygen (O₂)',
                selected: _gas == 1,
                onTap: () => setState(() => _gas = 1),
              ),
              _ChoiceChip(
                label: 'CO₂',
                selected: _gas == 2,
                onTap: () => setState(() => _gas = 2),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: widget.done
                ? null
                : () {
                    if (_gas == 0) widget.onComplete();
                  },
            child: Text(widget.done ? 'H₂ — pop sound with flame ✓' : 'Confirm gas'),
          ),
        ],
      ],
    );
  }
}

// ─── Activity 1.4 — exothermic ──────────────────────────────────────────────

class _ThermicLab extends StatefulWidget {
  const _ThermicLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_ThermicLab> createState() => _ThermicLabState();
}

class _ThermicLabState extends State<_ThermicLab> {
  bool _poured = false;
  bool? _hot;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _LabCard(
          child: Column(
            children: [
              Icon(
                _poured ? Icons.local_fire_department : Icons.water_drop,
                size: 40,
                color: _poured ? Colors.orangeAccent : AppTheme.accent,
              ),
              const SizedBox(height: 8),
              Text(
                _poured
                    ? 'Quick lime + water reacting…'
                    : 'Beaker with CaO (quick lime)',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!_poured)
          FilledButton(
            onPressed: () => setState(() => _poured = true),
            child: const Text('Slowly add water (Activity 1.4)'),
          )
        else ...[
          const Text('Touch the beaker. Does it feel hot or cold?',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ChoiceChip(
                  label: 'Hot (warm)',
                  selected: _hot == true,
                  onTap: () => setState(() => _hot = true),
                  color: Colors.orangeAccent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ChoiceChip(
                  label: 'Cold',
                  selected: _hot == false,
                  onTap: () => setState(() => _hot = false),
                  color: Colors.lightBlueAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: widget.done
                ? null
                : () {
                    if (_hot == true) widget.onComplete();
                  },
            child: Text(
              widget.done
                  ? 'Exothermic — heat released ✓'
                  : (_hot == false ? 'Feel again — slaked lime forms' : 'Confirm'),
            ),
          ),
        ],
      ],
    );
  }
}

// ─── Activity 1.9 — displacement ─────────────────────────────────────────────

class _DisplacementLab extends StatefulWidget {
  const _DisplacementLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_DisplacementLab> createState() => _DisplacementLabState();
}

class _DisplacementLabState extends State<_DisplacementLab> {
  bool _immersed = false;

  @override
  Widget build(BuildContext context) {
    final blueA = const Color(0xFF1565C0);
    final blueB = _immersed ? const Color(0xFF90CAF9) : blueA;

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _dispTube('A (control)', blueA, false)),
            const SizedBox(width: 10),
            Expanded(child: _dispTube('B (with nails)', blueB, _immersed)),
          ],
        ),
        const SizedBox(height: 14),
        if (!_immersed)
          FilledButton(
            onPressed: () => setState(() => _immersed = true),
            child: const Text('Immerse iron nails in tube B (20 min → instant)'),
          )
        else
          FilledButton(
            onPressed: widget.done ? null : widget.onComplete,
            child: Text(
              widget.done
                  ? 'Blue faded; nail brown — Cu deposited ✓'
                  : 'Compare: colour faded? Nail brownish?',
            ),
          ),
      ],
    );
  }

  Widget _dispTube(String label, Color liquid, bool brownNail) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Container(
          height: 110,
          decoration: BoxDecoration(
            color: liquid.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white24, width: 2),
          ),
          child: brownNail
              ? const Align(
                  alignment: Alignment(0, 0.6),
                  child: Icon(Icons.hardware, color: Color(0xFFBF360C), size: 36),
                )
              : null,
        ),
      ],
    );
  }
}

// ─── Activity 1.5 / 1.6 — thermal decomposition ─────────────────────────────

class _DecompositionLab extends StatefulWidget {
  const _DecompositionLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_DecompositionLab> createState() => _DecompositionLabState();
}

class _DecompositionLabState extends State<_DecompositionLab> {
  bool _heated = false;
  int? _obs;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _LabCard(
          child: Column(
            children: [
              Icon(
                _heated ? Icons.cloud : Icons.science,
                size: 36,
                color: _heated ? Colors.brown : const Color(0xFF66BB6A),
              ),
              Text(
                _heated
                    ? 'Brown fumes + colour change'
                    : 'Green ferrous sulphate crystals',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!_heated)
          FilledButton(
            onPressed: () => setState(() => _heated = true),
            child: const Text('Heat over flame (Activity 1.5)'),
          )
        else ...[
          const Text('What do you observe?', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _ChoiceChip(
                label: 'Gas / fumes evolved',
                selected: _obs == 0,
                onTap: () => setState(() => _obs = 0),
              ),
              _ChoiceChip(
                label: 'Colour changed',
                selected: _obs == 1,
                onTap: () => setState(() => _obs = 1),
              ),
              _ChoiceChip(
                label: 'Nothing happened',
                selected: _obs == 2,
                onTap: () => setState(() => _obs = 2),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: widget.done
                ? null
                : () {
                    if (_obs == 0 || _obs == 1) widget.onComplete();
                  },
            child: Text(widget.done ? 'Thermal decomposition ✓' : 'Confirm'),
          ),
        ],
      ],
    );
  }
}

// ─── Activity 1.8 — photolysis (AgCl) ───────────────────────────────────────

class _PhotolysisLab extends StatefulWidget {
  const _PhotolysisLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_PhotolysisLab> createState() => _PhotolysisLabState();
}

class _PhotolysisLabState extends State<_PhotolysisLab> {
  bool _sun = false;

  @override
  Widget build(BuildContext context) {
    final color = _sun ? const Color(0xFF9E9E9E) : Colors.white;
    return Column(
      children: [
        _LabCard(
          color: color.withValues(alpha: 0.3),
          child: Column(
            children: [
              Icon(_sun ? Icons.wb_sunny : Icons.brightness_5,
                  color: _sun ? Colors.amber : Colors.white54, size: 36),
              const SizedBox(height: 8),
              Text(
                _sun ? 'Silver chloride turned grey' : 'White AgCl in dish',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: widget.done
              ? null
              : () {
                  setState(() => _sun = true);
                  Future.delayed(const Duration(milliseconds: 600), () {
                    if (mounted) widget.onComplete();
                  });
                },
          child: Text(
            widget.done
                ? '2AgCl → 2Ag + Cl₂ (light energy) ✓'
                : (_sun ? 'Observing…' : 'Place in sunlight (Activity 1.8)'),
          ),
        ),
      ],
    );
  }
}

// ─── Activity 1.7 — electrolysis ─────────────────────────────────────────────

class _ElectrolysisLab extends StatefulWidget {
  const _ElectrolysisLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_ElectrolysisLab> createState() => _ElectrolysisLabState();
}

class _ElectrolysisLabState extends State<_ElectrolysisLab> {
  bool _on = false;
  int? _ratio;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _gasTube('Tube 1', _on ? 0.35 : 0),
            _gasTube('Tube 2', _on ? 0.7 : 0),
          ],
        ),
        const SizedBox(height: 12),
        if (!_on)
          FilledButton(
            onPressed: () => setState(() => _on = true),
            child: const Text('Switch on current (Activity 1.7)'),
          )
        else ...[
          const Text('Tube 2 has about twice the gas. Which gas is in Tube 2?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ChoiceChip(
                  label: 'Hydrogen (H₂)',
                  selected: _ratio == 0,
                  onTap: () => setState(() => _ratio = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ChoiceChip(
                  label: 'Oxygen (O₂)',
                  selected: _ratio == 1,
                  onTap: () => setState(() => _ratio = 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: widget.done
                ? null
                : () {
                    if (_ratio == 0) widget.onComplete();
                  },
            child: Text(widget.done ? 'H₂ : O₂ = 2 : 1 ✓' : 'Confirm'),
          ),
        ],
      ],
    );
  }

  Widget _gasTube(String label, double fill) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Container(
          width: 56,
          height: 100,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white30, width: 2),
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            heightFactor: fill.clamp(0.0, 1.0),
            widthFactor: 1,
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: 0.5),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Activity 1.11 — oxidation of copper ─────────────────────────────────────

class _OxidationLab extends StatefulWidget {
  const _OxidationLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_OxidationLab> createState() => _OxidationLabState();
}

class _OxidationLabState extends State<_OxidationLab> {
  bool _heated = false;
  int? _coat;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _LabCard(
          child: Icon(
            Icons.circle,
            size: 56,
            color: _heated ? Colors.black87 : const Color(0xFFBF360C),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _heated ? 'Black coating formed' : 'Shiny brown copper powder',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        if (!_heated)
          FilledButton(
            onPressed: () => setState(() => _heated = true),
            child: const Text('Heat in air (Activity 1.11)'),
          )
        else ...[
          const Text('The black substance is:', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _ChoiceChip(
                label: 'Copper(II) oxide (CuO)',
                selected: _coat == 0,
                onTap: () => setState(() => _coat = 0),
              ),
              _ChoiceChip(
                label: 'Copper metal',
                selected: _coat == 1,
                onTap: () => setState(() => _coat = 1),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: widget.done
                ? null
                : () {
                    if (_coat == 0) widget.onComplete();
                  },
            child: Text(widget.done ? 'Cu oxidised → CuO ✓' : 'Confirm'),
          ),
        ],
      ],
    );
  }
}

// ─── §1.3 Corrosion & Rancidity ─────────────────────────────────────────────

class _DailyLifeLab extends StatefulWidget {
  const _DailyLifeLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_DailyLifeLab> createState() => _DailyLifeLabState();
}

class _DailyLifeLabState extends State<_DailyLifeLab> {
  int _q = 0;
  int? _pick;

  static const _qs = [
    (
      'Why is nitrogen flushed into chip bags?',
      ['To add flavour', 'To slow oxidation (rancidity)', 'To add colour', 'To dissolve fat'],
      1,
    ),
    (
      'Rusting of iron is an example of:',
      ['Corrosion', 'Rancidity', 'Precipitation', 'Electrolysis'],
      0,
    ),
  ];

  void _submit() {
    if (_pick != _qs[_q].$3) return;
    if (_q < _qs.length - 1) {
      setState(() {
        _q++;
        _pick = null;
      });
    } else {
      widget.onComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _qs[_q];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(q.$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        for (var i = 0; i < q.$2.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ChoiceChip(
              label: q.$2[i],
              selected: _pick == i,
              onTap: () => setState(() => _pick = i),
            ),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: widget.done ? null : (_pick == null ? null : _submit),
          child: Text(widget.done ? 'NCERT §1.3 complete ✓' : 'Check answer'),
        ),
      ],
    );
  }
}

// ─── Balancing (hit-and-trial) ───────────────────────────────────────────────

class _BalanceLab extends StatefulWidget {
  const _BalanceLab({required this.onComplete, required this.done});
  final VoidCallback onComplete;
  final bool done;

  @override
  State<_BalanceLab> createState() => _BalanceLabState();
}

class _BalanceLabState extends State<_BalanceLab> {
  int _mg = 1;

  @override
  Widget build(BuildContext context) {
    final balanced = _mg == 2;
    return Column(
      children: [
        Text(
          '$_mg Mg + O₂ → ${_mg}MgO',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Mg: $_mg on each side  •  O: ${_mg == 2 ? 2 : 1} left, $_mg right',
          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.65)),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: _mg > 1 ? () => setState(() => _mg--) : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text('Mg coefficient: $_mg',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            IconButton(
              onPressed: _mg < 4 ? () => setState(() => _mg++) : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: widget.done
              ? null
              : () {
                  if (balanced) widget.onComplete();
                },
          child: Text(
            widget.done
                ? 'Balanced: 2Mg + O₂ → 2MgO ✓'
                : (balanced ? 'Lock in balance' : 'Keep adjusting coefficients'),
          ),
        ),
      ],
    );
  }
}
