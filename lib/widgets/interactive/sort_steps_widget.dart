import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// One step/card to be dragged into order.
class SortStepItem {
  const SortStepItem({required this.id, required this.text});

  final String id;
  final String text;

  factory SortStepItem.fromJson(Map<String, dynamic> json) {
    return SortStepItem(
      id: (json['id'] as String?) ?? '',
      text: (json['text'] as String?) ?? '',
    );
  }
}

/// "Put these steps in the correct order" — drag to reorder, then check
/// against `correct_order`. Works for any step list/order the backend
/// sends, not a fixed sequence.
class SortStepsWidget extends StatefulWidget {
  const SortStepsWidget({
    super.key,
    required this.steps,
    required this.correctOrder,
    this.hint,
    this.successMessage,
    this.onInteracted,
    this.onUnitTick,
  });

  final List<SortStepItem> steps;
  final List<String> correctOrder;
  final String? hint;
  final String? successMessage;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory SortStepsWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final rawSteps =
        (params['items'] as List?) ?? (params['steps'] as List?) ?? const [];
    return SortStepsWidget(
      steps: rawSteps
          .whereType<Map>()
          .map((e) => SortStepItem.fromJson(e.cast<String, dynamic>()))
          .toList(),
      correctOrder: (params['correct_order'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      hint: params['hint'] as String?,
      successMessage: params['success_message'] as String?,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<SortStepsWidget> createState() => _SortStepsWidgetState();
}

class _SortStepsWidgetState extends State<SortStepsWidget> {
  late List<SortStepItem> _order;
  bool _solved = false;
  bool _checkedOnce = false;
  bool _lastCheckCorrect = true;
  bool _showHint = false;

  @override
  void initState() {
    super.initState();
    _order = List.of(widget.steps);
    // Shuffle so it's not already in the correct order — but keep it
    // deterministic-ish per step-set so re-renders don't reshuffle mid-task.
    _order.shuffle(math.Random(widget.steps.length * 7 + 1));
    if (_order.length > 1 &&
        _order.map((s) => s.id).toList().join() ==
            widget.correctOrder.join()) {
      _order = _order.reversed.toList();
    }
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (_solved) return;
    widget.onUnitTick?.call();
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final item = _order.removeAt(oldIndex);
      _order.insert(newIndex, item);
      _checkedOnce = false;
    });
  }

  void _check() {
    final given = _order.map((s) => s.id).toList();
    final correct = given.length == widget.correctOrder.length &&
        List.generate(given.length, (i) => given[i] == widget.correctOrder[i])
            .every((ok) => ok);
    setState(() {
      _checkedOnce = true;
      _lastCheckCorrect = correct;
      if (correct) _solved = true;
    });
    if (correct) widget.onInteracted?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (_solved) {
      return _SuccessBanner(message: widget.successMessage ?? 'Correct order!');
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ReorderableListView(
          shrinkWrap: true,
          // Let the enclosing StepFrame scroll view own all scrolling —
          // nesting a second scrollable here fights it for the drag
          // gesture and clips the list. The drag handle still reorders
          // fine since it claims the pointer immediately, independent of
          // scroll physics.
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorder: _onReorder,
          children: [
            for (var i = 0; i < _order.length; i++)
              _StepTile(
                key: ValueKey(_order[i].id),
                index: i,
                text: _order[i].text,
              ),
          ],
        ),
        const SizedBox(height: 8),
        FilledButton(onPressed: _check, child: const Text('Check order')),
        if (_checkedOnce && !_lastCheckCorrect) ...[
          const SizedBox(height: 10),
          const Text('Not quite the right order — try again',
              style: TextStyle(color: AppTheme.warn)),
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
                style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
              ),
            ),
        ],
      ],
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({super.key, required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    // Long-press anywhere on the card to pick it up — a lot easier to hit
    // than a small handle icon, and the delay tells it apart from the
    // page's own scroll gesture.
    return ReorderableDelayedDragStartListener(
      index: index,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Material(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: AppTheme.accent.withValues(alpha: 0.25),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ),
                const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.drag_handle_rounded, color: Colors.white54),
                ),
              ],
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
