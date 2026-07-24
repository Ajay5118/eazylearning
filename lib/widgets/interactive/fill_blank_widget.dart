import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// One blank slot in a [FillBlankWidget]'s `template` — the backend gives a
/// plain-text [answer] (what the student is expected to type, e.g.
/// "ZnSO4") and a nicer [displayAnswer] with proper subscripts ("ZnSO₄")
/// shown once it's answered correctly.
class FillBlankSpec {
  const FillBlankSpec({
    required this.id,
    required this.answer,
    this.displayAnswer,
    this.caseSensitive = false,
  });

  final String id;
  final String answer;
  final String? displayAnswer;
  final bool caseSensitive;

  factory FillBlankSpec.fromJson(Map<String, dynamic> json) {
    return FillBlankSpec(
      id: (json['id'] as String?) ?? '',
      answer: (json['answer'] as String?) ?? '',
      displayAnswer: json['display_answer'] as String?,
      caseSensitive: json['case_sensitive'] as bool? ?? false,
    );
  }
}

/// "Complete the equation" — a template string with `___` placeholders,
/// each filled from a text field and checked against its own [FillBlankSpec].
/// Works for any template/blank set the backend sends, not a hardcoded
/// equation.
class FillBlankWidget extends StatefulWidget {
  const FillBlankWidget({
    super.key,
    required this.template,
    required this.blanks,
    this.hint,
    this.successMessage,
    this.onInteracted,
    this.onUnitTick,
  });

  final String template;
  final List<FillBlankSpec> blanks;
  final String? hint;
  final String? successMessage;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory FillBlankWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final rawBlanks = (params['blanks'] as List?) ?? const [];
    return FillBlankWidget(
      template: (params['template'] as String?) ?? '',
      blanks: rawBlanks
          .whereType<Map>()
          .map((e) => FillBlankSpec.fromJson(e.cast<String, dynamic>()))
          .toList(),
      hint: params['hint'] as String?,
      successMessage: params['success_message'] as String?,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<FillBlankWidget> createState() => _FillBlankWidgetState();
}

class _FillBlankWidgetState extends State<FillBlankWidget> {
  late final List<TextEditingController> _controllers;
  late final List<bool?> _correct;
  bool _solved = false;
  bool _showHint = false;
  bool _checkedOnce = false;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(widget.blanks.length, (_) => TextEditingController());
    _correct = List<bool?>.filled(widget.blanks.length, null);
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _check() {
    if (_solved) return;
    widget.onUnitTick?.call();
    setState(() {
      _checkedOnce = true;
      var allCorrect = true;
      for (var i = 0; i < widget.blanks.length; i++) {
        final blank = widget.blanks[i];
        final given = _controllers[i].text.trim();
        final expected = blank.answer.trim();
        final match = blank.caseSensitive
            ? given == expected
            : given.toLowerCase() == expected.toLowerCase();
        _correct[i] = match;
        if (!match) allCorrect = false;
      }
      if (allCorrect) _solved = true;
    });
    if (_solved) widget.onInteracted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final segments = widget.template.split('___');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 10,
          children: [
            for (var i = 0; i < segments.length; i++) ...[
              if (segments[i].isNotEmpty)
                Text(
                  segments[i],
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
                ),
              if (i < segments.length - 1 && i < widget.blanks.length)
                _BlankField(
                  controller: _controllers[i],
                  correct: _correct[i],
                  solved: _solved,
                  displayAnswer: widget.blanks[i].displayAnswer ?? widget.blanks[i].answer,
                  onSubmitted: (_) => _check(),
                ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        if (_solved)
          _SuccessBanner(message: widget.successMessage ?? 'Correct!')
        else ...[
          FilledButton(onPressed: _check, child: const Text('Check answer')),
          if (_checkedOnce && _correct.any((c) => c == false)) ...[
            const SizedBox(height: 10),
            const Text('Not quite — try again', style: TextStyle(color: AppTheme.warn)),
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
      ],
    );
  }
}

class _BlankField extends StatelessWidget {
  const _BlankField({
    required this.controller,
    required this.correct,
    required this.solved,
    required this.displayAnswer,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool? correct;
  final bool solved;
  final String displayAnswer;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    if (solved) {
      return Text(
        displayAnswer,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: AppTheme.accent,
        ),
      );
    }

    final borderColor = correct == null
        ? Colors.white24
        : (correct! ? AppTheme.accent : AppTheme.warn);

    return IntrinsicWidth(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 90),
        child: TextField(
          controller: controller,
          textAlign: TextAlign.center,
          onSubmitted: onSubmitted,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.08),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.accent, width: 2),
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
