import 'package:flutter/foundation.dart';

import '../utils/json_coerce.dart';

/// The multi-format equation the API sends for a `reaction` step: a word
/// equation, ready-made LaTeX, plain balanced/skeletal strings, and any
/// condition written over the arrow (heat, light, catalyst, ...).
@immutable
class ReactionEquationSpec {
  const ReactionEquationSpec({
    this.type,
    this.word,
    this.latex,
    this.balanced,
    this.skeletal,
    this.conditions = const [],
  });

  final String? type;
  final String? word;
  final String? latex;
  final String? balanced;
  final String? skeletal;
  final List<String> conditions;

  factory ReactionEquationSpec.fromJson(Map<String, dynamic> json) {
    return ReactionEquationSpec(
      type: jsonString(json['type']),
      word: jsonString(json['word']),
      latex: jsonString(json['latex']),
      balanced: jsonString(json['balanced']),
      skeletal: jsonString(json['skeletal']),
      conditions: (json['conditions'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

/// One molecule/particle group shown during an animation stage — e.g. "2
/// silver-grey Mg ribbons on the left" or "1 white MgO powder in the centre".
@immutable
class ReactionMoleculeSpec {
  const ReactionMoleculeSpec({
    required this.formula,
    required this.display,
    this.size = 40,
    this.color = '#CFCFCF',
    this.count = 1,
    this.shape = 'sphere',
    this.state = 'solid',
    this.position = 'center',
  });

  final String formula;
  final String display;
  final double size;

  /// Hex colour string, e.g. `#B0BEC5`.
  final String color;
  final int count;

  /// `ribbon` | `dumbbell` | `powder` | `sphere` — drives the rendered shape.
  final String shape;

  /// `solid` | `gas` | `liquid` — drives a small state badge.
  final String state;

  /// `left` | `right` | `center` — horizontal placement in the stage.
  final String position;

  factory ReactionMoleculeSpec.fromJson(Map<String, dynamic> json) {
    return ReactionMoleculeSpec(
      formula: jsonStringOr(json['formula']),
      display: jsonStringOr(json['display'], jsonStringOr(json['formula'])),
      size: jsonDouble(json['size']) ?? 40,
      color: jsonStringOr(json['color'], '#CFCFCF'),
      count: jsonInt(json['count']) ?? 1,
      shape: jsonStringOr(json['shape'], 'sphere'),
      state: jsonStringOr(json['state'], 'solid'),
      position: jsonStringOr(json['position'], 'center'),
    );
  }
}

/// One atom in a `mode: "bond_structure"` stage — a precisely positioned
/// node (normalized 0-1 coordinates within the stage canvas) with its own
/// colour, and a label that already includes any charge notation the
/// backend sent (e.g. "Mg²⁺").
@immutable
class ReactionAtomNode {
  const ReactionAtomNode({
    required this.id,
    required this.element,
    required this.label,
    required this.x,
    required this.y,
    this.color = '#CFCFCF',
    this.radius = 26,
    this.charge,
  });

  final String id;
  final String element;
  final String label;

  /// Normalized position (0.0-1.0) within the stage canvas.
  final double x;
  final double y;
  final String color;
  final double radius;
  final String? charge;

  factory ReactionAtomNode.fromJson(Map<String, dynamic> json) {
    final element = jsonStringOr(json['element']);
    return ReactionAtomNode(
      id: jsonStringOr(json['id']),
      element: element,
      label: jsonStringOr(json['label'], element),
      x: jsonDouble(json['x']) ?? 0.5,
      y: jsonDouble(json['y']) ?? 0.5,
      color: jsonStringOr(json['color'], '#CFCFCF'),
      radius: jsonDouble(json['radius']) ?? 26,
      charge: jsonString(json['charge']),
    );
  }
}

/// A bond/connection between two [ReactionAtomNode]s (by id) in a
/// `bond_structure` stage — `single` | `double` | `ionic`.
@immutable
class ReactionBondEdge {
  const ReactionBondEdge({
    required this.from,
    required this.to,
    this.type = 'single',
    this.color,
  });

  final String from;
  final String to;
  final String type;
  final String? color;

  factory ReactionBondEdge.fromJson(Map<String, dynamic> json) {
    return ReactionBondEdge(
      from: jsonStringOr(json['from']),
      to: jsonStringOr(json['to']),
      type: jsonStringOr(json['type'], 'single'),
      color: jsonString(json['color']),
    );
  }

  static List<ReactionBondEdge> listFromJson(dynamic raw) {
    final list = (raw as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => ReactionBondEdge.fromJson(e.cast<String, dynamic>()))
        .toList();
  }
}

/// One frame of the reaction's animation — before / during / after. Either
/// a `particle` stage (bubble-style [molecules]) or a `bond_structure`
/// stage ([atoms] + [bonds] drawn as a real bond diagram) — a stage only
/// ever populates the fields matching its animation's `mode`.
@immutable
class ReactionStageSpec {
  const ReactionStageSpec({
    required this.id,
    required this.label,
    this.effect,
    this.caution,
    this.molecules = const [],
    this.atoms = const [],
    this.bonds = const [],
    this.breakingBonds = const [],
    this.transition,
    this.description = '',
    this.durationMs = 2000,
  });

  final int id;
  final String label;
  final String? effect;
  final String? caution;
  final List<ReactionMoleculeSpec> molecules;

  /// `bond_structure` mode: positioned atom nodes and their bonds.
  final List<ReactionAtomNode> atoms;
  final List<ReactionBondEdge> bonds;

  /// Bonds shown breaking apart this stage (rendered faded/dashed even
  /// though they're no longer in [bonds]).
  final List<ReactionBondEdge> breakingBonds;
  final String? transition;
  final String description;
  final int durationMs;

  factory ReactionStageSpec.fromJson(Map<String, dynamic> json) {
    final rawMolecules = (json['molecules'] as List?) ?? const [];
    final rawAtoms = (json['atoms'] as List?) ?? const [];
    return ReactionStageSpec(
      id: jsonInt(json['id']) ?? 0,
      label: jsonStringOr(json['label']),
      effect: jsonString(json['effect']),
      caution: jsonString(json['caution']),
      molecules: rawMolecules
          .whereType<Map>()
          .map((e) => ReactionMoleculeSpec.fromJson(e.cast<String, dynamic>()))
          .toList(),
      atoms: rawAtoms
          .whereType<Map>()
          .map((e) => ReactionAtomNode.fromJson(e.cast<String, dynamic>()))
          .toList(),
      bonds: ReactionBondEdge.listFromJson(json['bonds']),
      breakingBonds: ReactionBondEdge.listFromJson(json['breaking_bonds']),
      transition: jsonString(json['transition']),
      description: jsonStringOr(json['description']),
      durationMs: jsonInt(json['duration_ms']) ?? 2000,
    );
  }
}

/// The full staged animation for a reaction step.
@immutable
class ReactionAnimationSpec {
  const ReactionAnimationSpec({
    this.mode = 'particle',
    this.stages = const [],
    this.bondLegend = const {},
  });

  final String mode;
  final List<ReactionStageSpec> stages;

  /// `bond_structure` mode: human-readable meaning of each bond type, e.g.
  /// `{"ionic": "Electron transfer — shown as dashed purple line"}`.
  final Map<String, String> bondLegend;

  factory ReactionAnimationSpec.fromJson(Map<String, dynamic> json) {
    final rawStages = (json['stages'] as List?) ?? const [];
    final rawLegend = (json['bond_legend'] as Map?)?.cast<String, dynamic>();
    return ReactionAnimationSpec(
      mode: jsonStringOr(json['mode'], 'particle'),
      stages: rawStages
          .whereType<Map>()
          .map((e) => ReactionStageSpec.fromJson(e.cast<String, dynamic>()))
          .toList(),
      bondLegend: rawLegend == null
          ? const {}
          : {for (final e in rawLegend.entries) e.key: e.value.toString()},
    );
  }
}
