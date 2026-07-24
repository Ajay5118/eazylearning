import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/chemical_formula.dart';

export '../../core/utils/chemical_formula.dart' show parseFormulaAtoms;

/// "Tap a number tile and drop it in front of the formula to balance the
/// equation" — fully data-driven from the backend's `template` (formula
/// slots + `+`/`→` symbols), `correct_coefficients`, and `available_coefficients`.
/// Works for any equation the backend describes, not just one hardcoded reaction.
class BalanceEquationWidget extends StatefulWidget {
  const BalanceEquationWidget({
    super.key,
    required this.template,
    required this.correctCoefficients,
    required this.availableCoefficients,
    this.counterElements = const [],
    this.hint,
    this.instruction,
    this.successMessage,
    this.onInteracted,
    this.onUnitTick,
  });

  final List<Map<String, dynamic>> template;
  final Map<String, int> correctCoefficients;
  final List<int> availableCoefficients;
  final List<String> counterElements;
  final String? hint;
  final String? instruction;
  final String? successMessage;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory BalanceEquationWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final rawTemplate = (params['template'] as List?) ?? const [];
    final rawCorrect = (params['correct_coefficients'] as Map?) ?? const {};
    final rawAvailable = (params['available_coefficients'] as List?) ?? const [1, 2, 3, 4];
    final rawCounter = (params['atom_counter'] as Map?)?['elements'] as List?;

    return BalanceEquationWidget(
      template: rawTemplate
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList(),
      correctCoefficients: {
        for (final e in rawCorrect.entries) e.key.toString(): (e.value as num).toInt(),
      },
      availableCoefficients: rawAvailable.map((e) => (e as num).toInt()).toList(),
      counterElements: rawCounter?.map((e) => e.toString()).toList() ?? const [],
      hint: params['hint'] as String?,
      instruction: params['instruction'] as String?,
      successMessage: params['success_message'] as String?,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<BalanceEquationWidget> createState() => _BalanceEquationWidgetState();
}

class _BalanceEquationWidgetState extends State<BalanceEquationWidget> {
  late final List<int?> _coefficients;
  late final int _arrowIndex;
  bool _solved = false;
  bool _showHint = false;

  @override
  void initState() {
    super.initState();
    _coefficients = List<int?>.filled(widget.template.length, null);
    _arrowIndex = widget.template.indexWhere(
      (t) => t['symbol'] == '→' || t['symbol'] == '->',
    );
  }

  bool _isFormulaSlot(int i) => widget.template[i]['formula'] != null;

  void _assign(int index, int value) {
    if (_solved) return;
    setState(() => _coefficients[index] = value);
    widget.onUnitTick?.call();
    _checkSolved();
  }

  void _checkSolved() {
    for (var i = 0; i < widget.template.length; i++) {
      if (!_isFormulaSlot(i)) continue;
      final formula = widget.template[i]['formula'] as String;
      final expected = widget.correctCoefficients[formula];
      if (expected == null || _coefficients[i] != expected) return;
    }
    setState(() => _solved = true);
    widget.onInteracted?.call();
  }

  Map<String, int> _sideTotals({required bool lhs}) {
    final totals = <String, int>{};
    for (var i = 0; i < widget.template.length; i++) {
      if (!_isFormulaSlot(i)) continue;
      final isLeftSide = _arrowIndex == -1 || i < _arrowIndex;
      if (isLeftSide != lhs) continue;
      final coeff = _coefficients[i];
      if (coeff == null) continue;
      final formula = widget.template[i]['formula'] as String;
      parseFormulaAtoms(formula).forEach((el, n) {
        totals[el] = (totals[el] ?? 0) + n * coeff;
      });
    }
    return totals;
  }

  @override
  Widget build(BuildContext context) {
    final lhsTotals = _sideTotals(lhs: true);
    final rhsTotals = _sideTotals(lhs: false);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.instruction != null) ...[
          Text(
            widget.instruction!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 18),
        ],
        _buildEquationRow(),
        const SizedBox(height: 20),
        if (_solved)
          _SuccessBanner(message: widget.successMessage ?? 'Balanced!')
        else ...[
          _buildTilesRow(),
          if (widget.counterElements.isNotEmpty) ...[
            const SizedBox(height: 18),
            _AtomCounter(
              elements: widget.counterElements,
              lhsTotals: lhsTotals,
              rhsTotals: rhsTotals,
            ),
          ],
          if (widget.hint != null) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => setState(() => _showHint = !_showHint),
              icon: Icon(
                _showHint ? Icons.lightbulb : Icons.lightbulb_outline,
                size: 18,
                color: AppTheme.accent,
              ),
              label: Text(_showHint ? 'Hide hint' : 'Hint',
                  style: const TextStyle(color: AppTheme.accent)),
            ),
            if (_showHint)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  widget.hint!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _buildEquationRow() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      runSpacing: 10,
      children: [
        for (var i = 0; i < widget.template.length; i++)
          if (!_isFormulaSlot(i))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                widget.template[i]['symbol'] as String? ?? '',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
            )
          else
            _FormulaSlot(
              coefficient: _coefficients[i],
              formula: widget.template[i]['formula'] as String,
              state: widget.template[i]['state'] as String?,
              onAccept: (v) => _assign(i, v),
            ),
      ],
    );
  }

  Widget _buildTilesRow() {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final n in widget.availableCoefficients)
          Draggable<int>(
            data: n,
            feedback: _CoefficientTile(value: n, dragging: true),
            childWhenDragging: _CoefficientTile(value: n, dimmed: true),
            child: _CoefficientTile(value: n),
          ),
      ],
    );
  }
}

class _FormulaSlot extends StatelessWidget {
  const _FormulaSlot({
    required this.coefficient,
    required this.formula,
    required this.state,
    required this.onAccept,
  });

  final int? coefficient;
  final String formula;
  final String? state;
  final ValueChanged<int> onAccept;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DragTarget<int>(
          onWillAcceptWithDetails: (_) => true,
          onAcceptWithDetails: (details) => onAccept(details.data),
          builder: (context, candidate, rejected) {
            final isHover = candidate.isNotEmpty;
            return Container(
              width: 30,
              height: 34,
              margin: const EdgeInsets.only(right: 3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isHover
                    ? AppTheme.accent.withValues(alpha: 0.3)
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: coefficient != null
                      ? AppTheme.accent.withValues(alpha: 0.6)
                      : Colors.white24,
                ),
              ),
              child: Text(
                coefficient?.toString() ?? '',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            );
          },
        ),
        RichText(
          text: TextSpan(
            style: DefaultTextStyle.of(context)
                .style
                .copyWith(fontSize: 20, fontWeight: FontWeight.w600),
            children: [
              TextSpan(text: formula),
              if (state != null)
                TextSpan(
                  text: state,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CoefficientTile extends StatelessWidget {
  const _CoefficientTile({
    required this.value,
    this.dragging = false,
    this.dimmed = false,
  });

  final int value;
  final bool dragging;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: dragging
          ? AppTheme.accent.withValues(alpha: 0.9)
          : Colors.white.withValues(alpha: dimmed ? 0.05 : 0.1),
      borderRadius: BorderRadius.circular(10),
      elevation: dragging ? 4 : 0,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        child: Text(
          '$value',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: dimmed ? Colors.white38 : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _AtomCounter extends StatelessWidget {
  const _AtomCounter({
    required this.elements,
    required this.lhsTotals,
    required this.rhsTotals,
  });

  final List<String> elements;
  final Map<String, int> lhsTotals;
  final Map<String, int> rhsTotals;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final el in elements)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: _row(el, lhsTotals[el] ?? 0, rhsTotals[el] ?? 0),
            ),
        ],
      ),
    );
  }

  Widget _row(String element, int lhs, int rhs) {
    final matched = lhs > 0 && lhs == rhs;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 32,
          child: Text(element,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ),
        _chip(lhs, matched),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('vs',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11)),
        ),
        _chip(rhs, matched),
      ],
    );
  }

  Widget _chip(int value, bool matched) {
    return Container(
      width: 28,
      padding: const EdgeInsets.symmetric(vertical: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: matched ? AppTheme.accent.withValues(alpha: 0.25) : Colors.white10,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$value',
        style: TextStyle(
          color: matched ? AppTheme.accent : Colors.white70,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _SuccessBanner extends StatelessWidget {
  const _SuccessBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle_rounded, color: AppTheme.accent, size: 48),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
