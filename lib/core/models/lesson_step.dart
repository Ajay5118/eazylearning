import 'package:flutter/foundation.dart';

import '../utils/json_coerce.dart';
import '../utils/youtube_video.dart';
import 'reaction_diagram.dart';
import 'reaction_step_content.dart';
import 'theory_block.dart';

/// The kind of content a step renders. Lessons follow this canonical order:
/// theory → video → equation → interaction → quiz → summary.
enum StepType {
  theory,
  video,
  equation,
  interaction,
  quiz,
  summary,
  visual,
  reaction,
  unknown,
}

/// What the student must do before the next step is revealed.
enum UnlockCondition { scroll, interact, answerCorrect }

StepType _stepTypeFromString(String? raw) {
  switch (raw) {
    case 'theory':
      return StepType.theory;
    case 'video':
      return StepType.video;
    case 'equation':
      return StepType.equation;
    case 'interaction':
      return StepType.interaction;
    case 'quiz':
      return StepType.quiz;
    case 'summary':
      return StepType.summary;
    case 'visual':
      return StepType.visual;
    case 'reaction':
      return StepType.reaction;
    default:
      return StepType.unknown;
  }
}

UnlockCondition unlockConditionFromString(String? raw) {
  switch (raw) {
    case 'interact':
      return UnlockCondition.interact;
    case 'answer_correct':
      return UnlockCondition.answerCorrect;
    case 'scroll':
    default:
      return UnlockCondition.scroll;
  }
}

/// Base class for every step. Acts as a closed (sealed-style) union:
/// use [LessonStep.fromJson] to build the correct concrete subtype, then
/// switch on [type] when rendering.
@immutable
abstract class LessonStep {
  const LessonStep({
    required this.stepNumber,
    required this.type,
    required this.unlockCondition,
  });

  final int stepNumber;
  final StepType type;
  final UnlockCondition unlockCondition;

  /// Number of graded quiz questions this step contributes (0 for non-quiz).
  int get quizQuestionCount => 0;

  factory LessonStep.fromJson(Map<String, dynamic> json) {
    final type = _stepTypeFromString(json['type'] as String?);
    final stepNumber = (json['step_number'] as num?)?.toInt() ?? 0;
    final unlock = unlockConditionFromString(json['unlock_condition'] as String?);
    final content = (json['content'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};

    switch (type) {
      case StepType.theory:
        return TheoryStep.fromContent(stepNumber, unlock, content);
      case StepType.video:
        return VideoStep.fromContent(stepNumber, unlock, content);
      case StepType.equation:
        return EquationStep.fromContent(stepNumber, unlock, content);
      case StepType.visual:
      case StepType.interaction:
        return InteractionStep.fromContent(stepNumber, unlock, content);
      case StepType.quiz:
        return QuizStep.fromContent(stepNumber, unlock, content);
      case StepType.summary:
        return SummaryStep.fromContent(stepNumber, unlock, content);
      case StepType.reaction:
        return ReactionStep.fromContent(stepNumber, unlock, content);
      case StepType.unknown:
        return UnknownStep(stepNumber: stepNumber, unlockCondition: unlock);
    }
  }
}

/// Stage 1 — "what is what": concept explanation, optional bullet points.
class TheoryStep extends LessonStep {
  const TheoryStep({
    required super.stepNumber,
    required super.unlockCondition,
    required this.title,
    required this.body,
    this.points = const [],
    this.latexBlocks = const [],
    this.blocks = const [],
    this.image,
    this.caption,
    this.source,
    this.alt,
    this.haptic,
    this.sound,
  }) : super(type: StepType.theory);

  final String title;
  final String body;
  final List<String> points;

  /// Inline LaTeX formulas rendered below the body (e.g. ["W = F \\cdot d"]).
  final List<String> latexBlocks;

  /// Richer mixed content (markdown text + data tables), rendered in order
  /// alongside/after [body] and [points] — e.g. a step-by-step "hit and
  /// trial" equation-balancing walkthrough with atom-count tables.
  final List<TheoryBlock> blocks;
  final String? image;

  /// Short caption shown under [image] (distinct from [body]).
  final String? caption;

  /// Citation shown under [caption], e.g. "NCERT Class 10 Biology, Ch. 5".
  final String? source;

  /// Accessibility description for [image] — not shown visually.
  final String? alt;
  final String? haptic;
  final String? sound;

  factory TheoryStep.fromContent(
    int stepNumber,
    UnlockCondition unlock,
    Map<String, dynamic> c,
  ) {
    return TheoryStep(
      stepNumber: stepNumber,
      unlockCondition: unlock,
      title: (c['title'] as String?) ?? '',
      body: (c['body'] as String?) ?? '',
      points: (c['points'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      latexBlocks:
          (c['latex_blocks'] as List?)?.map((e) => e.toString()).toList() ??
              const [],
      blocks: TheoryBlock.listFromJson(c['blocks']),
      image: c['image'] as String?,
      caption: c['caption'] as String?,
      source: c['source'] as String?,
      alt: c['alt'] as String?,
      haptic: jsonString(c['haptic']),   // safe: API sends false (bool) sometimes
      sound: jsonString(c['sound']),
    );
  }
}

/// Stage 2 — concept video (YouTube or asset GIF) right after theory.
class VideoStep extends LessonStep {
  const VideoStep({
    required super.stepNumber,
    required super.unlockCondition,
    required this.title,
    this.caption,
    this.youtubeId,
    this.youtubeUrl,
    this.videoUrl,
    this.format = 'video',
    this.asset,
    this.haptic,
    this.sound,
  }) : super(type: StepType.video);

  final String title;
  final String? caption;

  /// Bare YouTube id or full URL (watch / shorts / youtu.be).
  final String? youtubeId;

  /// Optional full URL — use for Shorts: `https://youtube.com/shorts/ID`.
  final String? youtubeUrl;

  /// Optional CDN mp4 from API `video` step type.
  final String? videoUrl;

  /// `video` (default, 16:9) or `short` (9:16 vertical).
  final String format;

  /// Bundled asset path for GIF/loop, e.g. `assets/videos/foo.gif`.
  final String? asset;
  final String? haptic;
  final String? sound;

  YoutubeVideoRef? get youtube => YoutubeVideoRef.parse(
        youtubeId: youtubeId,
        youtubeUrl: youtubeUrl,
        format: format,
      );

  factory VideoStep.fromContent(
    int stepNumber,
    UnlockCondition unlock,
    Map<String, dynamic> c,
  ) {
    return VideoStep(
      stepNumber: stepNumber,
      unlockCondition: unlock,
      title: (c['title'] as String?) ?? '',
      caption: c['caption'] as String?,
      youtubeId: c['youtube_id'] as String?,
      youtubeUrl: c['youtube_url'] as String?,
      videoUrl: c['video_url'] as String? ?? c['url'] as String?,
      format: (c['format'] as String?) ?? 'video',
      asset: c['asset'] as String?,
      haptic: c['haptic'] as String?,
      sound: c['sound'] as String?,
    );
  }
}

/// Stage 3 — equations / formulas, animated token-by-token.
class EquationStep extends LessonStep {
  const EquationStep({
    required super.stepNumber,
    required super.unlockCondition,
    required this.equation,
    this.title,
    this.latex,
    this.animation = 'token_by_token',
    this.caption,
    this.haptic,
    this.sound,
    this.wordEquation,
    this.reactantsLabel,
    this.productsLabel,
    this.reactionDiagram,
    this.captionBlocks = const [],
  }) : super(type: StepType.equation);

  /// Optional heading shown above the equation, e.g. "1.1.1 — Writing a
  /// Chemical Equation Using Formulae".
  final String? title;
  final String equation;
  /// Optional explicit LaTeX. When set, used instead of [equation] for display.
  final String? latex;
  final String animation;
  final String? caption;
  final String? haptic;
  final String? sound;

  /// Optional word-equation shown below the symbolic equation, e.g.
  /// "Magnesium + Oxygen → Magnesium oxide".
  final String? wordEquation;

  /// Label under the reactants side of [wordEquation] (defaults to "Reactants").
  final String? reactantsLabel;

  /// Label under the products side of [wordEquation] (defaults to "Product").
  final String? productsLabel;

  /// Optional reactants-to-products atom diagram shown below the equation.
  /// Works for any reaction — the atoms/bonds/positions are authored per
  /// lesson in content JSON, not hardcoded per element.
  final ReactionDiagramSpec? reactionDiagram;

  /// Richer explanation shown below the diagram — same mixed markdown-text
  /// + data-table schema as a theory step's `blocks` (e.g. an atom-count
  /// table explaining why a skeletal equation is unbalanced).
  final List<TheoryBlock> captionBlocks;

  factory EquationStep.fromContent(
    int stepNumber,
    UnlockCondition unlock,
    Map<String, dynamic> c,
  ) {
    return EquationStep(
      stepNumber: stepNumber,
      unlockCondition: unlock,
      title: c['title'] as String?,
      equation: (c['equation'] as String?) ?? '',
      latex: c['latex'] as String?,
      animation: (c['animation'] as String?) ?? 'token_by_token',
      caption: c['caption'] as String?,
      haptic: c['haptic'] as String?,
      sound: c['sound'] as String?,
      wordEquation: c['word_equation'] as String?,
      reactantsLabel: c['reactants_label'] as String?,
      productsLabel: c['products_label'] as String?,
      reactionDiagram: ReactionDiagramSpec.fromContent(c),
      captionBlocks: TheoryBlock.listFromJson(c['caption_blocks']),
    );
  }
}

/// A full staged-reaction explainer: facts, a multi-format equation, and a
/// particle animation walking reactants → transition → products (e.g. NCERT
/// Activity 1.1, magnesium burning in air). Sent by the API as
/// `step_type: "reaction"`.
class ReactionStep extends LessonStep {
  const ReactionStep({
    required super.stepNumber,
    required super.unlockCondition,
    required this.title,
    this.subtitle,
    this.facts = const [],
    this.equation,
    this.animation,
    this.colorBefore,
    this.colorAfter,
    this.observableChanges = const [],
  }) : super(type: StepType.reaction);

  final String title;
  final String? subtitle;
  final List<String> facts;
  final ReactionEquationSpec? equation;
  final ReactionAnimationSpec? animation;
  final String? colorBefore;
  final String? colorAfter;
  final List<String> observableChanges;

  factory ReactionStep.fromContent(
    int stepNumber,
    UnlockCondition unlock,
    Map<String, dynamic> c,
  ) {
    final rawEquation = (c['equation'] as Map?)?.cast<String, dynamic>();
    final rawAnimation = (c['animation'] as Map?)?.cast<String, dynamic>();
    final rawColorChange = (c['color_change'] as Map?)?.cast<String, dynamic>();

    return ReactionStep(
      stepNumber: stepNumber,
      unlockCondition: unlock,
      title: jsonStringOr(c['title']),
      subtitle: jsonString(c['subtitle']),
      facts: (c['facts'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      equation:
          rawEquation == null ? null : ReactionEquationSpec.fromJson(rawEquation),
      animation: rawAnimation == null
          ? null
          : ReactionAnimationSpec.fromJson(rawAnimation),
      colorBefore: jsonString(rawColorChange?['before']),
      colorAfter: jsonString(rawColorChange?['after']),
      observableChanges: (c['observable_changes'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

/// Stage 4 — interactive visualization.
class InteractionStep extends LessonStep {
  const InteractionStep({
    required super.stepNumber,
    required super.unlockCondition,
    required this.widgetName,
    required this.params,
    this.caption,
    this.haptic,
    this.sound,
  }) : super(type: StepType.interaction);

  final String widgetName;
  final Map<String, dynamic> params;
  final String? caption;
  final String? haptic;
  final String? sound;

  factory InteractionStep.fromContent(
    int stepNumber,
    UnlockCondition unlock,
    Map<String, dynamic> c,
  ) {
    return InteractionStep(
      stepNumber: stepNumber,
      // Visualization steps default to interact-to-unlock.
      unlockCondition: unlock,
      widgetName: (c['widget'] as String?) ?? 'PlaceholderInteraction',
      params: (c['params'] as Map?)?.cast<String, dynamic>() ?? const {},
      caption: c['caption'] as String?,
      haptic: c['haptic'] as String?,
      sound: c['sound'] as String?,
    );
  }
}

/// A single quiz question.
class QuizQuestion {
  const QuizQuestion({
    required this.question,
    required this.answer,
    this.tolerance = 0.0,
    this.inputType = 'number_pad',
    this.choices = const [],
    this.hint,
  });

  final String question;

  /// Numeric expected answer (number_pad) or correct option index (multiple_choice).
  final double answer;
  final double tolerance;
  final String inputType; // number_pad | multiple_choice
  final List<String> choices;
  final String? hint;

  bool isCorrect(double value) => (value - answer).abs() <= tolerance;

  factory QuizQuestion.fromJson(Map<String, dynamic> c) {
    return QuizQuestion(
      question: jsonStringOr(c['question']),
      answer: jsonDouble(c['answer']) ?? 0.0,
      tolerance: jsonDouble(c['tolerance']) ?? 0.0,
      inputType: jsonStringOr(c['input_type'], 'number_pad'),
      choices:
          (c['choices'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      hint: jsonString(c['hint']),
    );
  }
}

/// Stage 5 — a quiz set of 3–5 questions, answered in sequence.
class QuizStep extends LessonStep {
  const QuizStep({
    required super.stepNumber,
    required super.unlockCondition,
    required this.questions,
    this.hapticCorrect,
    this.hapticWrong,
    this.soundCorrect,
    this.soundWrong,
  }) : super(type: StepType.quiz);

  final List<QuizQuestion> questions;
  final String? hapticCorrect;
  final String? hapticWrong;
  final String? soundCorrect;
  final String? soundWrong;

  @override
  int get quizQuestionCount => questions.length;

  factory QuizStep.fromContent(
    int stepNumber,
    UnlockCondition unlock,
    Map<String, dynamic> c,
  ) {
    final rawQuestions = (c['questions'] as List?) ?? const [];
    var questions = rawQuestions
        .whereType<Map>()
        .map((e) => QuizQuestion.fromJson(e.cast<String, dynamic>()))
        .toList();

    // Backward compatibility: a single inline question.
    if (questions.isEmpty && c['question'] != null) {
      questions = [QuizQuestion.fromJson(c)];
    }

    return QuizStep(
      stepNumber: stepNumber,
      unlockCondition: unlock,
      questions: questions,
      hapticCorrect: c['haptic_correct'] as String?,
      hapticWrong: c['haptic_wrong'] as String?,
      soundCorrect: c['sound_correct'] as String?,
      soundWrong: c['sound_wrong'] as String?,
    );
  }
}

/// Stage 6 — quick recap / summary with a CTA to the next lesson.
class SummaryStep extends LessonStep {
  const SummaryStep({
    required super.stepNumber,
    required super.unlockCondition,
    required this.keyTakeaway,
    this.points = const [],
    this.nextLessonId,
    this.haptic,
    this.sound,
  }) : super(type: StepType.summary);

  final String keyTakeaway;
  final List<String> points;
  final String? nextLessonId;
  final String? haptic;
  final String? sound;

  factory SummaryStep.fromContent(
    int stepNumber,
    UnlockCondition unlock,
    Map<String, dynamic> c,
  ) {
    return SummaryStep(
      stepNumber: stepNumber,
      unlockCondition: unlock,
      keyTakeaway: (c['key_takeaway'] as String?) ?? '',
      points: (c['points'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      nextLessonId: c['next_lesson_id'] as String?,
      haptic: c['haptic'] as String?,
      sound: c['sound'] as String?,
    );
  }
}

class UnknownStep extends LessonStep {
  const UnknownStep({
    required super.stepNumber,
    required super.unlockCondition,
  }) : super(type: StepType.unknown);
}
