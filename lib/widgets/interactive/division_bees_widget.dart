import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../app/theme.dart';

/// AP Class 10 Real Numbers — assign bees equally onto flowers.
///
/// Two boxes: bees (left) and flowers (right). Tap **Assign** to move equal
/// groups onto each flower; any remainder stays in the bees box.
class DivisionBeesWidget extends StatefulWidget {
  const DivisionBeesWidget({
    super.key,
    required this.constraints,
    this.maxBees = 50,
    this.solution,
    this.initialBees = 20,
    this.initialFlowers = 5,
    this.onInteracted,
    this.onUnitTick,
  });

  final List<_DivConstraint> constraints;
  final int maxBees;
  final int? solution;
  final int initialBees;
  final int initialFlowers;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory DivisionBeesWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final raw = (params['constraints'] as List?)?.whereType<Map>().toList();
    final constraints = raw != null && raw.isNotEmpty
        ? raw
            .map((c) => _DivConstraint.fromJson(c.cast<String, dynamic>()))
            .toList()
        : const [
            _DivConstraint(divisor: 2, remainder: 1),
            _DivConstraint(divisor: 3, remainder: 2),
            _DivConstraint(divisor: 4, remainder: 3),
            _DivConstraint(divisor: 5, remainder: 0),
          ];

    return DivisionBeesWidget(
      constraints: constraints,
      maxBees: (params['maxBees'] as num?)?.toInt() ?? 50,
      solution: (params['solution'] as num?)?.toInt(),
      initialBees: (params['initialBees'] as num?)?.toInt() ?? 20,
      initialFlowers: (params['initialFlowers'] as num?)?.toInt() ?? 5,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<DivisionBeesWidget> createState() => _DivisionBeesWidgetState();
}

class _DivConstraint {
  const _DivConstraint({required this.divisor, required this.remainder});

  final int divisor;
  final int remainder;

  factory _DivConstraint.fromJson(Map<String, dynamic> json) {
    return _DivConstraint(
      divisor: (json['divisor'] as num?)?.toInt() ?? 2,
      remainder: (json['remainder'] as num?)?.toInt() ?? 0,
    );
  }

  bool matches(int bees) => bees % divisor == remainder;
}

class _DivisionBeesWidgetState extends State<DivisionBeesWidget>
    with SingleTickerProviderStateMixin {
  late int _bees;
  late int _flowers;
  bool _assigned = false;
  bool _interacted = false;
  late AnimationController _fly;

  @override
  void initState() {
    super.initState();
    _bees = widget.initialBees.clamp(1, widget.maxBees);
    _flowers = widget.initialFlowers.clamp(2, 12);
    _fly = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
  }

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  int get _quotient => _bees ~/ _flowers;
  int get _remainder => _bees % _flowers;
  int get _beesInBox => _assigned ? _remainder : _bees;
  int get _beesOnFlowers => _assigned ? _quotient * _flowers : 0;

  bool get _allMatch => widget.constraints.every((c) => c.matches(_bees));

  void _touch() {
    if (_interacted) return;
    _interacted = true;
    widget.onInteracted?.call();
  }

  void _resetAssign() {
    setState(() => _assigned = false);
  }

  void _assign() {
    setState(() => _assigned = true);
    _fly.forward(from: 0);
    _touch();
    widget.onUnitTick?.call();
  }

  void _setBees(int v) {
    setState(() {
      _bees = v.clamp(1, widget.maxBees);
      _assigned = false;
    });
    _touch();
    widget.onUnitTick?.call();
  }

  void _setFlowers(int v) {
    setState(() {
      _flowers = v.clamp(2, 12);
      _assigned = false;
    });
    _touch();
    widget.onUnitTick?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Set bees & flowers, then assign equally',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _CounterRow(
              label: 'Bees',
              emoji: '🐝',
              value: _bees,
              min: 1,
              max: widget.maxBees,
              onChanged: _setBees,
            )),
            const SizedBox(width: 12),
            Expanded(child: _CounterRow(
              label: 'Flowers',
              emoji: '🌸',
              value: _flowers,
              min: 2,
              max: 12,
              onChanged: _setFlowers,
            )),
          ],
        ),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: _fly,
          builder: (_, __) {
            final t = Curves.easeOutCubic.transform(_fly.value);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _CreatureBox(
                    title: 'Bees box',
                    subtitle: _assigned
                        ? '$_beesInBox left over'
                        : '$_bees bees ready',
                    emoji: '🐝',
                    count: _beesInBox,
                    accent: AppColors.cardGoldStart,
                    pop: _assigned ? 1.0 - t * 0.15 : 1.0,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CreatureBox(
                    title: 'Flowers box',
                    subtitle: _assigned
                        ? '$_flowers flowers × $_quotient bees'
                        : '$_flowers flowers',
                    emoji: '🌸',
                    count: _flowers,
                    accent: AppColors.buttonPurpleStart,
                    showFlowerGrid: true,
                    beesPerFlower: _assigned ? _quotient : 0,
                    flyProgress: t,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            if (_assigned)
              Expanded(
                child: OutlinedButton(
                  onPressed: _resetAssign,
                  child: const Text('Reset'),
                ),
              ),
            if (_assigned) const SizedBox(width: 10),
            Expanded(
              flex: _assigned ? 1 : 2,
              child: FilledButton.icon(
                onPressed: _assigned ? null : _assign,
                icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                label: Text(_assigned ? 'Assigned' : 'Assign to flowers'),
              ),
            ),
          ],
        ),
        if (_assigned) ...[
          const SizedBox(height: 14),
          _EquationCard(
            bees: _bees,
            divisor: _flowers,
            quotient: _quotient,
            remainder: _remainder,
          ),
          const SizedBox(height: 8),
          Text(
            _remainder == 0
                ? 'Perfect! No bee left in the bees box.'
                : '$_remainder bee${_remainder == 1 ? '' : 's'} could not be placed equally.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (widget.constraints.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final c in widget.constraints)
                ActionChip(
                  label: Text('÷${c.divisor}'),
                  avatar: Icon(
                    c.matches(_bees) ? Icons.check : Icons.local_florist_outlined,
                    size: 16,
                    color: c.matches(_bees) ? AppColors.success : null,
                  ),
                  onPressed: () => _setFlowers(c.divisor),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _ConstraintChecklist(bees: _bees, constraints: widget.constraints),
        ],
        if (_allMatch && _assigned) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.45)),
            ),
            child: Text(
              'Puzzle solved! The swarm has $_bees bees.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.success,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CounterRow extends StatelessWidget {
  const _CounterRow({
    required this.label,
    required this.emoji,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String emoji;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            '$emoji $label',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _RoundBtn(
                icon: Icons.remove,
                onTap: value > min ? () => onChanged(value - 1) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '$value',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.accent,
                  ),
                ),
              ),
              _RoundBtn(
                icon: Icons.add,
                onTap: value < max ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onTap != null
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.white.withValues(alpha: 0.04),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    );
  }
}

class _CreatureBox extends StatelessWidget {
  const _CreatureBox({
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.count,
    required this.accent,
    this.pop = 1,
    this.showFlowerGrid = false,
    this.beesPerFlower = 0,
    this.flyProgress = 1,
  });

  final String title;
  final String subtitle;
  final String emoji;
  final int count;
  final Color accent;
  final double pop;
  final bool showFlowerGrid;
  final int beesPerFlower;
  final double flyProgress;

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: pop,
      child: Container(
        constraints: const BoxConstraints(minHeight: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.55), width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: accent,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 110,
              child: showFlowerGrid && beesPerFlower > 0
                  ? _FlowerGrid(
                      flowers: count,
                      beesPerFlower: beesPerFlower,
                      flyProgress: flyProgress,
                    )
                  : showFlowerGrid
                      ? _EmojiWrap(emoji: emoji, count: count, maxIcons: 12)
                      : _EmojiWrap(emoji: emoji, count: count, maxIcons: 20),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmojiWrap extends StatelessWidget {
  const _EmojiWrap({
    required this.emoji,
    required this.count,
    required this.maxIcons,
  });

  final String emoji;
  final int count;
  final int maxIcons;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) {
      return Center(
        child: Text(
          'Empty',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.35)),
        ),
      );
    }
    final show = count > maxIcons ? maxIcons : count;
    return SingleChildScrollView(
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < show; i++)
            Text(emoji, style: const TextStyle(fontSize: 18)),
          if (count > maxIcons)
            Text(
              '+${count - maxIcons}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.65),
              ),
            ),
        ],
      ),
    );
  }
}

class _FlowerGrid extends StatelessWidget {
  const _FlowerGrid({
    required this.flowers,
    required this.beesPerFlower,
    required this.flyProgress,
  });

  final int flowers;
  final int beesPerFlower;
  final double flyProgress;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < flowers; i++)
            Opacity(
              opacity: flyProgress.clamp(0.3, 1.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🌸', style: TextStyle(fontSize: 22)),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 1,
                    children: [
                      for (var b = 0; b < beesPerFlower.clamp(0, 8); b++)
                        const Text('🐝', style: TextStyle(fontSize: 12)),
                      if (beesPerFlower > 8)
                        Text(
                          '×$beesPerFlower',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _EquationCard extends StatelessWidget {
  const _EquationCard({
    required this.bees,
    required this.divisor,
    required this.quotient,
    required this.remainder,
  });

  final int bees;
  final int divisor;
  final int quotient;
  final int remainder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$bees = $divisor × $quotient + $remainder',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _ConstraintChecklist extends StatelessWidget {
  const _ConstraintChecklist({
    required this.bees,
    required this.constraints,
  });

  final int bees;
  final List<_DivConstraint> constraints;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final c in constraints)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Icon(
                  c.matches(bees)
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 16,
                  color: c.matches(bees)
                      ? AppColors.success
                      : Colors.white.withValues(alpha: 0.35),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Remainder ${c.remainder} when ÷ ${c.divisor}',
                    style: TextStyle(
                      fontSize: 12,
                      color: c.matches(bees)
                          ? Colors.white.withValues(alpha: 0.9)
                          : Colors.white.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
