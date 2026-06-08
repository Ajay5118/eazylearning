import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/models/lesson_step.dart';
import 'step_frame.dart';

/// Stage 4 — a quiz set of 3–5 questions answered in sequence. The step is
/// gated on `answer_correct`: it unlocks only when every question is resolved
/// (answered correctly, or skipped via its hint).
class QuizStepView extends StatefulWidget {
  const QuizStepView({
    super.key,
    required this.step,
    required this.satisfied,
    required this.isResolved,
    required this.onAnswered,
    required this.onHint,
  });

  final QuizStep step;
  final bool satisfied;
  final bool Function(int questionIndex) isResolved;
  final Future<bool> Function(int questionIndex, double value) onAnswered;
  final void Function(int questionIndex) onHint;

  @override
  State<QuizStepView> createState() => _QuizStepViewState();
}

class _QuizStepViewState extends State<QuizStepView> {
  int _current = 0;
  String _input = '';
  bool _showHint = false;
  bool? _lastCorrect;
  int _attempts = 0;

  @override
  void initState() {
    super.initState();
    _current = _firstUnresolved();
  }

  int _firstUnresolved() {
    for (var i = 0; i < widget.step.questions.length; i++) {
      if (!widget.isResolved(i)) return i;
    }
    return widget.step.questions.length - 1;
  }

  void _resetForNext() {
    _input = '';
    _showHint = false;
    _lastCorrect = null;
    _attempts = 0;
    _current = _firstUnresolved();
  }

  Future<void> _submit(double value) async {
    final correct = await widget.onAnswered(_current, value);
    if (!mounted) return;
    setState(() {
      _lastCorrect = correct;
      _attempts++;
      if (!correct && _attempts >= 2) _showHint = true;
    });
    if (correct) {
      await Future.delayed(const Duration(milliseconds: 550));
      if (mounted) setState(_resetForNext);
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final total = step.questions.length;
    final allDone = widget.satisfied;

    if (allDone) {
      return const StepFrame(
        badge: 'Quiz',
        child: _QuizComplete(),
      );
    }

    final q = step.questions[_current];
    return StepFrame(
      badge: 'Quiz · ${_current + 1} of $total',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ProgressDots(total: total, isResolved: widget.isResolved),
          const SizedBox(height: 20),
          Text(
            q.question,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w700, height: 1.3),
          ),
          const SizedBox(height: 24),
          if (_lastCorrect == true)
            const Icon(Icons.check_circle, color: AppTheme.accent, size: 48)
          else if (q.inputType == 'multiple_choice')
            _MultipleChoice(
              choices: q.choices,
              onSelected: (i) => _submit(i.toDouble()),
            )
          else
            _NumberPadInput(
              input: _input,
              lastCorrect: _lastCorrect,
              onKey: (k) => setState(() {
                if (k == '<') {
                  if (_input.isNotEmpty) {
                    _input = _input.substring(0, _input.length - 1);
                  }
                } else if (k == '.' && _input.contains('.')) {
                  // ignore extra dot
                } else {
                  _input += k;
                }
                _lastCorrect = null;
              }),
              onSubmit: () {
                final v = double.tryParse(_input);
                if (v != null) _submit(v);
              },
            ),
          const SizedBox(height: 16),
          if (_lastCorrect == false)
            const Text('Not quite — try again',
                style: TextStyle(color: AppTheme.warn)),
          if (q.hint != null)
            _HintArea(
              hint: q.hint!,
              expanded: _showHint,
              onToggle: () => setState(() => _showHint = !_showHint),
              onUseHint: () {
                widget.onHint(_current);
                setState(_resetForNext);
              },
            ),
        ],
      ),
    );
  }
}

class _QuizComplete extends StatelessWidget {
  const _QuizComplete();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: const [
        Icon(Icons.task_alt_rounded, color: AppTheme.accent, size: 64),
        SizedBox(height: 12),
        Text('Quiz complete!',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        SizedBox(height: 6),
        Text('Scroll up for the recap',
            style: TextStyle(color: Colors.white70)),
      ],
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.total, required this.isResolved});
  final int total;
  final bool Function(int) isResolved;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < total; i++)
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isResolved(i)
                  ? AppTheme.accent
                  : Colors.white.withValues(alpha: 0.25),
            ),
          ),
      ],
    );
  }
}

class _NumberPadInput extends StatelessWidget {
  const _NumberPadInput({
    required this.input,
    required this.lastCorrect,
    required this.onKey,
    required this.onSubmit,
  });

  final String input;
  final bool? lastCorrect;
  final ValueChanged<String> onKey;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '<'];
    return Column(
      children: [
        Container(
          width: 220,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: lastCorrect == false
                  ? AppTheme.warn
                  : Colors.white.withValues(alpha: 0.2),
            ),
          ),
          alignment: Alignment.center,
          child: Text(input.isEmpty ? '0' : input,
              style:
                  const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: 240,
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.6,
            children: [
              for (final k in keys)
                _Key(label: k == '<' ? '⌫' : k, onTap: () => onKey(k)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: onSubmit, child: const Text('Check answer')),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Center(
          child: Text(label,
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

class _MultipleChoice extends StatelessWidget {
  const _MultipleChoice({required this.choices, required this.onSelected});

  final List<String> choices;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < choices.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SizedBox(
              width: 280,
              child: OutlinedButton(
                onPressed: () => onSelected(i),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: Text(choices[i], style: const TextStyle(fontSize: 16)),
              ),
            ),
          ),
      ],
    );
  }
}

class _HintArea extends StatelessWidget {
  const _HintArea({
    required this.hint,
    required this.expanded,
    required this.onToggle,
    required this.onUseHint,
  });

  final String hint;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onUseHint;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextButton.icon(
          onPressed: onToggle,
          icon: Icon(expanded ? Icons.lightbulb : Icons.lightbulb_outline,
              size: 18),
          label: Text(expanded ? 'Hide hint' : 'Need a hint?'),
        ),
        if (expanded) ...[
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(hint, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 8),
          TextButton(
              onPressed: onUseHint,
              child: const Text('Use hint & skip →')),
        ],
      ],
    );
  }
}
