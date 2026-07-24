import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gap/gap.dart';

import '../../app/theme.dart';
import '../../core/models/lesson_step.dart';
import '../../widgets/common/html_content.dart';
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
    this.isReview = false,
    this.isCorrect,
  });

  final QuizStep step;
  final bool satisfied;

  /// True when this quiz was already done *before* this lesson session
  /// started — i.e. the student is revisiting it for revision, not just
  /// finishing it live. Shows a read-only recap instead of the completion
  /// celebration.
  final bool isReview;
  final bool Function(int questionIndex) isResolved;

  /// Whether the question was originally answered correctly (vs resolved
  /// via hint). Only meaningful when [isReview] is true.
  final bool Function(int questionIndex)? isCorrect;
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
    if (widget.step.questions.isEmpty) return 0;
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
      return StepFrame(
        badge: 'Quiz',
        child: widget.isReview
            ? _QuizReview(
                questions: step.questions,
                isCorrect: widget.isCorrect ?? (_) => true,
              )
            : const _QuizComplete(),
      );
    }

    if (step.questions.isEmpty) {
      return const StepFrame(
        badge: 'Quiz',
        child: SizedBox(
          height: 120,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final q = step.questions[_current];
    return StepFrame(
      badge: 'Quiz · ${_current + 1} of $total',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = MediaQuery.sizeOf(context).height < 760;
          final padWidth = (constraints.maxWidth - 8).clamp(220.0, 320.0);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (q.hint != null) const SizedBox(height: 40),
                  _ProgressDots(total: total, isResolved: widget.isResolved),
                  SizedBox(height: compact ? 12 : 20),
                  Text(
                    q.question,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: compact ? 19 : 22,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: compact ? 16 : 24),
                  if (_lastCorrect == true)
                    Icon(
                          Icons.check_circle_rounded,
                          color: AppTheme.accent,
                          size: compact ? 48 : 56,
                        )
                        .animate()
                        .scale(
                          begin: const Offset(0.4, 0.4),
                          curve: Curves.elasticOut,
                          duration: 500.ms,
                        )
                        .fadeIn(duration: 200.ms)
                  else if (q.inputType == 'multiple_choice')
                    _MultipleChoice(
                      choices: q.choices,
                      maxWidth: constraints.maxWidth,
                      onSelected: (i) => _submit(i.toDouble()),
                    )
                  else
                    _NumberPadInput(
                      input: _input,
                      lastCorrect: _lastCorrect,
                      padWidth: padWidth,
                      compact: compact,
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
                  SizedBox(height: compact ? 10 : 16),
                  if (_lastCorrect == false)
                    const Text(
                      'Not quite — try again',
                      style: TextStyle(color: AppTheme.warn),
                    ),
                  const SizedBox(height: StepFrame.scrollBottomClearance),
                ],
              ),
              if (q.hint != null)
                Positioned(
                  top: 0,
                  right: 0,
                  child: _HintCorner(
                    hint: q.hint!,
                    expanded: _showHint,
                    highlight: _attempts >= 2,
                    onToggle: () => setState(() => _showHint = !_showHint),
                    onUseHint: () {
                      widget.onHint(_current);
                      setState(_resetForNext);
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _QuizComplete extends StatefulWidget {
  const _QuizComplete();

  @override
  State<_QuizComplete> createState() => _QuizCompleteState();
}

class _QuizCompleteState extends State<_QuizComplete> {
  late final ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 4));
    WidgetsBinding.instance.addPostFrameCallback((_) => _confetti.play());
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.task_alt_rounded, color: AppTheme.accent, size: 80)
                .animate()
                .scale(
                  begin: const Offset(0.3, 0.3),
                  curve: Curves.elasticOut,
                  duration: 700.ms,
                )
                .fadeIn(duration: 250.ms),
            const Gap(16),
            const Text(
                  'Quiz complete!',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                )
                .animate()
                .fadeIn(delay: 300.ms, duration: 400.ms)
                .slideY(begin: 0.3, curve: Curves.easeOut),
            const Gap(8),
            const Text(
              'Tap Next for the recap',
              style: TextStyle(fontSize: 15, color: Colors.white70),
            ).animate().fadeIn(delay: 500.ms, duration: 400.ms),
          ],
        ),
        ConfettiWidget(
          confettiController: _confetti,
          blastDirectionality: BlastDirectionality.explosive,
          shouldLoop: false,
          numberOfParticles: 32,
          gravity: 0.3,
          maxBlastForce: 22,
          minBlastForce: 8,
          colors: const [
            AppTheme.accent,
            Color(0xFFFF6B6B),
            Color(0xFFFFD166),
            Colors.purpleAccent,
            Colors.white,
          ],
        ),
      ],
    );
  }
}

/// Read-only recap shown when revisiting an already-completed quiz — every
/// question with its correct answer, marked ✓ if originally answered
/// correctly or with a hint icon if resolved by using the hint instead.
/// Nothing here is editable; the quiz's score/completion never changes.
class _QuizReview extends StatelessWidget {
  const _QuizReview({required this.questions, required this.isCorrect});

  final List<QuizQuestion> questions;
  final bool Function(int questionIndex) isCorrect;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.fact_check_rounded,
              color: Colors.white.withValues(alpha: 0.6),
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              'Quiz recap',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < questions.length; i++) ...[
          _QuizReviewCard(
            index: i,
            question: questions[i],
            correct: isCorrect(i),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: StepFrame.scrollBottomClearance),
      ],
    );
  }
}

class _QuizReviewCard extends StatelessWidget {
  const _QuizReviewCard({
    required this.index,
    required this.question,
    required this.correct,
  });

  final int index;
  final QuizQuestion question;
  final bool correct;

  String get _answerText {
    if (question.inputType == 'multiple_choice') {
      final i = question.answer.toInt();
      if (i >= 0 && i < question.choices.length) return question.choices[i];
      return question.answer.toString();
    }
    final value = question.answer;
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final tint = correct ? AppTheme.accent : Colors.amber;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            correct ? Icons.check_circle_rounded : Icons.lightbulb_rounded,
            color: tint,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Q${index + 1}. ${question.question}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Answer: $_answerText',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.7),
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
    required this.padWidth,
    this.compact = false,
  });

  final String input;
  final bool? lastCorrect;
  final ValueChanged<String> onKey;
  final VoidCallback onSubmit;
  final double padWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '<'];
    return Column(
      children: [
        Container(
          width: padWidth,
          padding: EdgeInsets.symmetric(vertical: compact ? 10 : 14),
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
          child: Text(
            input.isEmpty ? '0' : input,
            style: TextStyle(
              fontSize: compact ? 28 : 32,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        SizedBox(
          width: padWidth,
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: compact ? 6 : 8,
            crossAxisSpacing: compact ? 6 : 8,
            childAspectRatio: compact ? 1.85 : 1.6,
            children: [
              for (final k in keys)
                _Key(
                  label: k == '<' ? '⌫' : k,
                  compact: compact,
                  onTap: () => onKey(k),
                ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        FilledButton(onPressed: onSubmit, child: const Text('Check answer')),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap, this.compact = false});
  final String label;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: compact ? 20 : 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _MultipleChoice extends StatelessWidget {
  const _MultipleChoice({
    required this.choices,
    required this.onSelected,
    required this.maxWidth,
  });

  final List<String> choices;
  final ValueChanged<int> onSelected;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < choices.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SizedBox(
              width: maxWidth.clamp(220.0, 320.0),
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

class _HintCorner extends StatelessWidget {
  const _HintCorner({
    required this.hint,
    required this.expanded,
    required this.highlight,
    required this.onToggle,
    required this.onUseHint,
  });

  final String hint;
  final bool expanded;
  final bool highlight;
  final VoidCallback onToggle;
  final VoidCallback onUseHint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Material(
          color: highlight
              ? AppTheme.accent.withValues(alpha: 0.25)
              : Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    expanded ? Icons.lightbulb : Icons.lightbulb_outline,
                    size: 20,
                    color: highlight ? AppTheme.accent : Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    expanded ? 'Hide' : 'Hint',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: highlight ? AppTheme.accent : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.accent.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HtmlContent(data: hint, fontSize: 15),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: onUseHint,
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.accent,
                      padding: EdgeInsets.zero,
                    ),
                    child: const Text('Use hint & skip →'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
