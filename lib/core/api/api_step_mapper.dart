import 'dart:convert';

import '../models/lesson_step.dart';
import '../models/reaction_diagram.dart';
import '../models/theory_block.dart';
import '../utils/json_coerce.dart';
import 'interaction_params_builder.dart';

/// Maps EazyConcepts API step payloads to app [LessonStep] models.
class ApiStepMapper {
  ApiStepMapper._();

  static LessonStep placeholderFromStub({
    required int order,
    required String stepType,
    required String unlock,
  }) {
    final unlockCondition = _unlock(unlock);
    final type = _normalizeType(stepType);

    switch (type) {
      case StepType.theory:
        return TheoryStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          title: 'Loading…',
          body: '',
        );
      case StepType.video:
        return VideoStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          title: '',
        );
      case StepType.equation:
        return EquationStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          equation: '',
        );
      case StepType.interaction:
        return InteractionStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          widgetName: 'PlaceholderInteraction',
          params: const {},
        );
      case StepType.quiz:
        return QuizStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          questions: const [],
        );
      case StepType.summary:
        return SummaryStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          keyTakeaway: '',
        );
      case StepType.reaction:
        return ReactionStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          title: 'Loading…',
        );
      default:
        return UnknownStep(stepNumber: order, unlockCondition: unlockCondition);
    }
  }

  static Map<String, dynamic> _parseContent(dynamic raw) {
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    if (raw is String && raw.isNotEmpty) {
      try {
        if (raw.startsWith('{')) {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            return Map<String, dynamic>.from(decoded);
          }
        }
      } catch (_) {}
    }
    return const {};
  }

  static LessonStep fromApiStep(Map<String, dynamic> json) {
    final order = jsonInt(json['order']) ??
        jsonInt(json['step_number']) ??
        1;
    final stepType = jsonStringOr(json['step_type'], 'theory');
    final unlock = jsonStringOr(json['unlock_condition'], 'scroll');
    final content = _parseContent(json['content']);

    return _fromContent(
      order: order,
      stepType: stepType,
      unlock: unlock,
      content: content,
    );
  }

  static LessonStep _fromContent({
    required int order,
    required String stepType,
    required String unlock,
    required Map<String, dynamic> content,
  }) {
    final unlockCondition = _unlock(unlock);
    final type = _normalizeType(stepType);

    switch (type) {
      case StepType.theory:
      case StepType.visual:
        if (stepType == 'image') {
          return TheoryStep(
            stepNumber: order,
            unlockCondition: unlockCondition,
            title: jsonString(content['title']) ??
                jsonStringOr(content['caption']),
            body: '',
            image: jsonString(content['url']),
            caption: jsonString(content['caption']),
            source: jsonString(content['source']),
            alt: jsonString(content['alt']),
            haptic: jsonString(content['haptic']),
            sound: jsonString(content['sound']),
          );
        }
        return TheoryStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          title: jsonStringOr(content['title']),
          body: jsonStringOr(content['body']),
          points: (content['points'] as List?)?.map((e) => e.toString()).toList() ??
              const [],
          blocks: TheoryBlock.listFromJson(content['blocks']),
          image: jsonString(content['image']) ?? jsonString(content['url']),
          haptic: jsonString(content['haptic']),
          sound: jsonString(content['sound']),
        );

      case StepType.video:
        final url = jsonString(content['youtube_url']);
        final format = jsonString(content['format']);
        final isShort = stepType == 'youtube' &&
            (format == 'short' || (url?.contains('/shorts/') ?? false));
        return VideoStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          title: jsonStringOr(content['title']),
          caption: jsonString(content['caption']),
          youtubeId: jsonString(content['youtube_id']),
          youtubeUrl: url,
          videoUrl: jsonString(content['url']),
          format: isShort ? 'short' : (format ?? 'video'),
          haptic: jsonString(content['haptic']),
          sound: jsonString(content['sound']),
        );

      case StepType.equation:
        return EquationStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          title: jsonString(content['title']),
          equation: jsonStringOr(content['equation']),
          latex: jsonString(content['latex']),
          animation: jsonStringOr(content['animation'], 'token_by_token'),
          caption: jsonString(content['caption']),
          haptic: jsonString(content['haptic']),
          sound: jsonString(content['sound']),
          wordEquation: jsonString(content['word_equation']),
          reactantsLabel: jsonString(content['reactants_label']),
          productsLabel: jsonString(content['products_label']),
          reactionDiagram: ReactionDiagramSpec.fromContent(content),
          captionBlocks: TheoryBlock.listFromJson(content['caption_blocks']),
        );

      case StepType.interaction:
        final params = InteractionParamsBuilder.build(content);
        return InteractionStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          widgetName: _mapWidget(content['widget'], params),
          params: params,
          caption: jsonString(content['caption']),
          haptic: jsonString(content['haptic']),
          sound: jsonString(content['sound']),
        );

      case StepType.quiz:
        final questions = (content['questions'] as List?) ?? const [];
        return QuizStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          questions: questions
              .whereType<Map>()
              .map((e) => QuizQuestion.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
          hapticCorrect: jsonString(content['haptic_correct']),
          hapticWrong: jsonString(content['haptic_wrong']),
          soundCorrect: jsonString(content['sound_correct']),
          soundWrong: jsonString(content['sound_wrong']),
        );

      case StepType.summary:
        return SummaryStep(
          stepNumber: order,
          unlockCondition: unlockCondition,
          keyTakeaway: jsonStringOr(content['key_takeaway']),
          points: (content['points'] as List?)?.map((e) => e.toString()).toList() ??
              const [],
          nextLessonId: jsonString(content['next_lesson_id']),
          haptic: jsonString(content['haptic']),
          sound: jsonString(content['sound']),
        );

      case StepType.reaction:
        return ReactionStep.fromContent(order, unlockCondition, content);

      default:
        return UnknownStep(stepNumber: order, unlockCondition: unlockCondition);
    }
  }

  static StepType _normalizeType(String raw) {
    switch (raw) {
      case 'theory':
      case 'image':
        return StepType.theory;
      case 'video':
      case 'youtube':
        return StepType.video;
      case 'equation':
        return StepType.equation;
      case 'interaction':
        return StepType.interaction;
      case 'quiz':
        return StepType.quiz;
      case 'summary':
        return StepType.summary;
      case 'reaction':
        return StepType.reaction;
      default:
        return StepType.unknown;
    }
  }

  static UnlockCondition _unlock(String raw) {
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

  static String _mapWidget(dynamic name, Map<String, dynamic> params) {
    final key = jsonString(name);
    if (key == null || key.isEmpty) {
      final mode = jsonString(params['mode']);
      if (mode == 'point' ||
          mode == 'segment' ||
          mode == 'two_points' ||
          params['points'] is List) {
        return 'CoordinateGeometryWidget';
      }
      if (params.isNotEmpty) return 'GraphPlotterWidget';
      return 'PlaceholderInteraction';
    }
    const map = {
      'GraphPlotterWidget': 'GraphPlotterWidget',
      'graph_plotter': 'GraphPlotterWidget',
      'graph_2d': 'GraphPlotterWidget',
      'math_graph': 'GraphPlotterWidget',
      'equation_graph': 'GraphPlotterWidget',
      'sin_wave': 'GraphPlotterWidget',
      'physics_graph': 'GraphPlotterWidget',
      'physics_projectile': 'GraphPlotterWidget',
      'projectile': 'GraphPlotterWidget',
      'CoordinateGeometryWidget': 'CoordinateGeometryWidget',
      'coordinate_geometry': 'CoordinateGeometryWidget',
      'coordinate_plane': 'CoordinateGeometryWidget',
      'plot_point': 'CoordinateGeometryWidget',
      'line_segment': 'CoordinateGeometryWidget',
      'DivisionBeesWidget': 'DivisionBeesWidget',
      'division_bees': 'DivisionBeesWidget',
      'bees_puzzle': 'DivisionBeesWidget',
      'ChemistryActivityWidget': 'ChemistryActivityWidget',
      'chemistry_activity': 'ChemistryActivityWidget',
      'ncert_activity': 'ChemistryActivityWidget',
      'BalanceEquationWidget': 'BalanceEquationWidget',
      'balance_equation': 'BalanceEquationWidget',
      'FillBlankWidget': 'FillBlankWidget',
      'fill_blank': 'FillBlankWidget',
      'MatchPairsWidget': 'MatchPairsWidget',
      'match_pairs': 'MatchPairsWidget',
      'SortStepsWidget': 'SortStepsWidget',
      'sort_steps': 'SortStepsWidget',
      'TapToIdentifyWidget': 'TapToIdentifyWidget',
      'tap_to_identify': 'TapToIdentifyWidget',
      'DualSliderWidget': 'DualSliderWidget',
      'dual_slider': 'DualSliderWidget',
      'number_line': 'GraphPlotterWidget',
      'ProjectileSimulator': 'GraphPlotterWidget',
      'FractionVisualizer': 'FractionVisualizer',
      'CylinderExplorer3D': 'CylinderExplorer3D',
      'DraggableBlocksWidget': 'DraggableBlocksWidget',
    };
    return map[key] ?? key;
  }
}
