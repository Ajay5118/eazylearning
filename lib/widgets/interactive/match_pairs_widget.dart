import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// One "match the following" row — e.g. an equation on the [left] and its
/// reaction type on the [right]. Several pairs may share the same [right]
/// value (many-to-one, like two equations both being "Displacement").
class MatchPairSpec {
  const MatchPairSpec({required this.left, required this.right});

  final String left;
  final String right;

  factory MatchPairSpec.fromJson(Map<String, dynamic> json) {
    return MatchPairSpec(
      left: (json['left'] as String?) ?? '',
      right: (json['right'] as String?) ?? '',
    );
  }
}

/// "Match each equation to its reaction type" — tap a left item, then tap
/// the right-side category that matches it. Right-side options are the
/// *unique* set of [MatchPairSpec.right] values (shuffled), since several
/// left items can correctly point at the same category. Works for any set
/// of pairs the backend sends, not a fixed quiz.
class MatchPairsWidget extends StatefulWidget {
  const MatchPairsWidget({
    super.key,
    required this.pairs,
    this.hint,
    this.successMessage,
    this.onInteracted,
    this.onUnitTick,
  });

  final List<MatchPairSpec> pairs;
  final String? hint;
  final String? successMessage;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory MatchPairsWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final rawPairs = (params['pairs'] as List?) ?? const [];
    return MatchPairsWidget(
      pairs: rawPairs
          .whereType<Map>()
          .map((e) => MatchPairSpec.fromJson(e.cast<String, dynamic>()))
          .toList(),
      hint: params['hint'] as String?,
      successMessage: params['success_message'] as String?,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<MatchPairsWidget> createState() => _MatchPairsWidgetState();
}

class _MatchPairsWidgetState extends State<MatchPairsWidget> {
  late final List<bool> _matched;
  late final List<String> _rightOptions;
  int? _selectedLeft;
  String? _wrongFlash;
  bool _showHint = false;

  bool get _solved => _matched.isNotEmpty && _matched.every((m) => m);

  @override
  void initState() {
    super.initState();
    _matched = List<bool>.filled(widget.pairs.length, false);
    final unique = <String>{for (final p in widget.pairs) p.right};
    _rightOptions = unique.toList()..shuffle(math.Random());
  }

  void _selectLeft(int i) {
    if (_matched[i]) return;
    widget.onUnitTick?.call();
    setState(() => _selectedLeft = _selectedLeft == i ? null : i);
  }

  void _tapRight(String value) {
    final i = _selectedLeft;
    if (i == null) return;

    if (widget.pairs[i].right == value) {
      setState(() {
        _matched[i] = true;
        _selectedLeft = null;
      });
      if (_solved) widget.onInteracted?.call();
    } else {
      setState(() => _wrongFlash = value);
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) setState(() => _wrongFlash = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < widget.pairs.length; i++) ...[
          _LeftRow(
            text: widget.pairs[i].left,
            matchedLabel: _matched[i] ? widget.pairs[i].right : null,
            selected: _selectedLeft == i,
            onTap: () => _selectLeft(i),
          ),
          const SizedBox(height: 8),
        ],
        if (!_solved) ...[
          const SizedBox(height: 6),
          Text(
            _selectedLeft == null
                ? 'Tap an equation, then tap its reaction type below.'
                : 'Now tap the matching reaction type.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.55)),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in _rightOptions)
                _RightChip(
                  label: option,
                  wrong: _wrongFlash == option,
                  onTap: () => _tapRight(option),
                ),
            ],
          ),
        ],
        if (_solved) ...[
          const SizedBox(height: 16),
          _SuccessBanner(message: widget.successMessage ?? 'Well done!'),
        ] else if (widget.hint != null) ...[
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _showHint = !_showHint),
              icon: Icon(
                _showHint ? Icons.lightbulb : Icons.lightbulb_outline,
                size: 18,
                color: AppTheme.accent,
              ),
              label: Text(_showHint ? 'Hide hint' : 'Hint',
                  style: const TextStyle(color: AppTheme.accent)),
            ),
          ),
          if (_showHint)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                widget.hint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
              ),
            ),
        ],
      ],
    );
  }
}

class _LeftRow extends StatelessWidget {
  const _LeftRow({
    required this.text,
    required this.matchedLabel,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final String? matchedLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = matchedLabel != null;
    return Material(
      color: done
          ? AppTheme.accent.withValues(alpha: 0.12)
          : (selected ? AppTheme.accent.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.06)),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: done ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppTheme.accent : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (done) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle_rounded, color: AppTheme.accent, size: 18),
                const SizedBox(width: 4),
                Text(
                  matchedLabel!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.accent,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RightChip extends StatelessWidget {
  const _RightChip({required this.label, required this.wrong, required this.onTap});

  final String label;
  final bool wrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: wrong ? AppTheme.warn.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: wrong ? AppTheme.warn : Colors.white,
            ),
          ),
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
