import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../utils/chemical_formula.dart';

/// A parsed "3Fe" / "4H₂O" style term from one side of an equation string.
@immutable
class _Term {
  const _Term(this.coeff, this.formula);

  final int coeff;
  final String formula;

  /// How the term should be labeled on its diagram bubble, e.g. "4H₂O" or
  /// just "Fe₃O₄" when the coefficient is 1 (implicit, not shown).
  String get display => coeff == 1 ? formula : '$coeff$formula';
}

/// Whether an atom bubble is a reactant (fades out as it's consumed), a
/// product (fades in as it forms), or role-neutral ([none]) — the default
/// for hand-authored/atom-count diagrams, which just move without fading.
enum ReactionAtomRole { none, reactant, product }

/// One atom (or, for auto-derived diagrams, one whole molecule "term" like
/// "4H₂O") in a [ReactionDiagramSpec]: an [element] that drives the on-screen
/// colour via the CPK-style palette, an optional [label] to display instead
/// of the bare element symbol, and where it sits before/after the reaction.
/// Content authors only need to place atoms — colours are resolved
/// automatically so this works for any element, not just Mg/O.
@immutable
class ReactionAtomSpec {
  const ReactionAtomSpec({
    required this.element,
    required this.start,
    required this.end,
    this.radius = 26,
    this.role = ReactionAtomRole.none,
    String? label,
  }) : _label = label;

  final String element;
  final Offset start;
  final Offset end;
  final double radius;
  final ReactionAtomRole role;
  final String? _label;

  String get label => _label ?? element;

  factory ReactionAtomSpec.fromJson(Map<String, dynamic> json) {
    return ReactionAtomSpec(
      element: (json['element'] as String?) ?? '?',
      start: _offsetFromJson(json['start']),
      end: _offsetFromJson(json['end']),
      radius: (json['radius'] as num?)?.toDouble() ?? 26,
      label: json['label'] as String?,
    );
  }

  static Offset _offsetFromJson(dynamic raw) {
    final list = (raw as List?) ?? const [0, 0];
    final dx = (list.isNotEmpty ? list[0] as num : 0).toDouble();
    final dy = (list.length > 1 ? list[1] as num : 0).toDouble();
    return Offset(dx, dy);
  }
}

/// A bond line between two atom indices (into [ReactionDiagramSpec.atoms])
/// that fades out early in the animation — e.g. the O=O bond breaking as
/// the reaction proceeds.
@immutable
class ReactionBondSpec {
  const ReactionBondSpec({
    required this.a,
    required this.b,
    this.fadeOutBy = 0.15,
  });

  final int a;
  final int b;
  final double fadeOutBy;

  factory ReactionBondSpec.fromJson(Map<String, dynamic> json) {
    return ReactionBondSpec(
      a: (json['a'] as num?)?.toInt() ?? 0,
      b: (json['b'] as num?)?.toInt() ?? 0,
      fadeOutBy: (json['fade_out_by'] as num?)?.toDouble() ?? 0.15,
    );
  }
}

/// A reactants-to-products diagram: a fixed set of atoms that animate from
/// their reactant positions to their product positions, with bonds that
/// fade as they break. Authored per-lesson in content JSON under an
/// equation step's `reaction_diagram`, so any chemical reaction can supply
/// its own layout without new widget code.
@immutable
class ReactionDiagramSpec {
  const ReactionDiagramSpec({
    required this.atoms,
    this.bonds = const [],
    this.canvasWidth = 600,
    this.canvasHeight = 260,
  });

  final List<ReactionAtomSpec> atoms;
  final List<ReactionBondSpec> bonds;
  final double canvasWidth;
  final double canvasHeight;

  factory ReactionDiagramSpec.fromJson(Map<String, dynamic> json) {
    final rawAtoms = (json['atoms'] as List?) ?? const [];
    final rawBonds = (json['bonds'] as List?) ?? const [];
    return ReactionDiagramSpec(
      atoms: rawAtoms
          .whereType<Map>()
          .map((e) => ReactionAtomSpec.fromJson(e.cast<String, dynamic>()))
          .toList(),
      bonds: rawBonds
          .whereType<Map>()
          .map((e) => ReactionBondSpec.fromJson(e.cast<String, dynamic>()))
          .toList(),
      canvasWidth: (json['canvas_width'] as num?)?.toDouble() ?? 600,
      canvasHeight: (json['canvas_height'] as num?)?.toDouble() ?? 260,
    );
  }

  /// Resolves a diagram for an equation step's `content`, in priority order:
  /// 1. An explicit `reaction_diagram` block (hand-authored layout).
  /// 2. Auto-derived from the plain `equation` string (e.g. "3Fe + 4H₂O →
  ///    Fe₃O₄ + 4H₂") into one bubble per molecule term, labeled with its
  ///    coefficient. This scales to any equation size — a handful of
  ///    molecule bubbles reads far better than one bubble per individual
  ///    atom, which turns into an unreadable smear once coefficients grow
  ///    past 2-3.
  /// 3. Auto-derived from `annotation.lhs_atoms` / `annotation.rhs_atoms`
  ///    element counts, as a last-resort fallback if no equation string is
  ///    parseable.
  static ReactionDiagramSpec? fromContent(Map<String, dynamic> content) {
    final rawDiagram = (content['reaction_diagram'] as Map?)?.cast<String, dynamic>();
    if (rawDiagram != null) return ReactionDiagramSpec.fromJson(rawDiagram);

    final equation = content['equation'] as String?;
    if (equation != null && equation.trim().isNotEmpty) {
      final fromEquation = ReactionDiagramSpec.fromEquationTerms(equation);
      if (fromEquation != null) return fromEquation;
    }

    final annotation = (content['annotation'] as Map?)?.cast<String, dynamic>();
    final lhs = (annotation?['lhs_atoms'] as Map?)?.cast<String, dynamic>();
    final rhs = (annotation?['rhs_atoms'] as Map?)?.cast<String, dynamic>();
    if (lhs == null || rhs == null || lhs.isEmpty) return null;

    Map<String, int> toCounts(Map<String, dynamic> m) =>
        {for (final e in m.entries) e.key: (e.value as num).toInt()};

    return ReactionDiagramSpec.autoLayout(
      lhsAtoms: toCounts(lhs),
      rhsAtoms: toCounts(rhs),
    );
  }

  /// Byproduct/condition words that appear as equation terms but aren't
  /// molecules (so they get no bubble): heat, light, energy, etc. Compared
  /// case-insensitively against the whole term, with any state suffix like
  /// "(g)" already stripped.
  static const _nonMoleculeTerms = {
    'heat', 'light', 'energy', 'electricity', 'sound',
    'δ', 'Δ', 'hv', 'hν', 'heat energy',
  };

  static bool _isMolecule(String formula) {
    final bare = formula.replaceAll(RegExp(r'\(.*?\)|\s'), '').toLowerCase();
    if (bare.isEmpty) return false;
    return !_nonMoleculeTerms.contains(formula.trim().toLowerCase()) &&
        !_nonMoleculeTerms.contains(bare);
  }

  /// Builds one bubble per real molecule term (coefficient + formula) parsed
  /// out of a plain equation string like "CaO + H₂O → Ca(OH)₂ + Heat".
  ///
  /// Reactants sit on the left and products on the right; as the animation
  /// plays, reactants slide toward the product they form and fade out (they
  /// are consumed) while the product fades in — reading as a real
  /// "reactants → product" transformation rather than every bubble piling
  /// into one cluster. Non-molecule terms (Heat, Light, Energy, …) are
  /// dropped so they never get a spurious bubble.
  ///
  /// Returns null if the string has no recognizable arrow, or no real
  /// molecules on a side.
  static ReactionDiagramSpec? fromEquationTerms(String equation) {
    final arrowMatch = RegExp(r'(→|->)').firstMatch(equation);
    if (arrowMatch == null) return null;

    final lhsTerms = _parseTerms(equation.substring(0, arrowMatch.start))
        .where((t) => _isMolecule(t.formula))
        .toList();
    final rhsTerms = _parseTerms(equation.substring(arrowMatch.end))
        .where((t) => _isMolecule(t.formula))
        .toList();
    if (lhsTerms.isEmpty || rhsTerms.isEmpty) return null;

    const canvasWidth = 600.0;
    const canvasHeight = 260.0;
    const leftX = 140.0;
    const rightX = 460.0;

    double rowY(int row, int total) {
      if (total <= 1) return canvasHeight / 2;
      final step = (canvasHeight - 90) / (total - 1);
      return 45 + step * row;
    }

    double radiusFor(String label) => (26 + label.length * 2.4).clamp(26, 46);

    final rhsPositions = [
      for (var i = 0; i < rhsTerms.length; i++) Offset(rightX, rowY(i, rhsTerms.length)),
    ];

    // Match each reactant to the first product sharing its primary element,
    // so it slides toward the product it helps form.
    final matchIndexFor = <int>[];
    for (final term in lhsTerms) {
      final element = primaryElement(term.formula);
      var matchIndex = rhsTerms.length == 1 ? 0 : -1;
      for (var j = 0; j < rhsTerms.length; j++) {
        if (element != null && parseFormulaAtoms(rhsTerms[j].formula).containsKey(element)) {
          matchIndex = j;
          break;
        }
      }
      matchIndexFor.add(matchIndex);
    }

    final atoms = <ReactionAtomSpec>[];
    for (var i = 0; i < lhsTerms.length; i++) {
      final term = lhsTerms[i];
      final start = Offset(leftX, rowY(i, lhsTerms.length));
      final element = primaryElement(term.formula);
      final atomsInFormula = parseFormulaAtoms(term.formula);
      final matchIndex = matchIndexFor[i];

      // Reactants drift toward (just short of) the product they form, then
      // fade out — so they read as merging into it, not stacking on it.
      final target = matchIndex >= 0 ? rhsPositions[matchIndex] : Offset(rightX, start.dy);
      final end = Offset.lerp(start, target, 0.7)!;

      atoms.add(ReactionAtomSpec(
        element: element ?? (atomsInFormula.keys.isEmpty ? term.formula : atomsInFormula.keys.first),
        label: term.display,
        start: start,
        end: end,
        radius: radiusFor(term.display),
        role: ReactionAtomRole.reactant,
      ));
    }

    // Products hold their position and fade in as they form.
    for (var j = 0; j < rhsTerms.length; j++) {
      final term = rhsTerms[j];
      atoms.add(ReactionAtomSpec(
        element: primaryElement(term.formula) ?? term.formula,
        label: term.display,
        start: rhsPositions[j],
        end: rhsPositions[j],
        radius: radiusFor(term.display),
        role: ReactionAtomRole.product,
      ));
    }

    return ReactionDiagramSpec(atoms: atoms, canvasWidth: canvasWidth, canvasHeight: canvasHeight);
  }

  static List<_Term> _parseTerms(String side) {
    return side
        .split('+')
        .map((raw) => raw.trim())
        .where((t) => t.isNotEmpty)
        .map((t) {
          final m = RegExp(r'^(\d+)\s*(.+)$').firstMatch(t);
          if (m != null) {
            return _Term(int.parse(m.group(1)!), m.group(2)!.trim());
          }
          return _Term(1, t);
        })
        .where((t) => t.formula.isNotEmpty)
        .toList();
  }

  /// Builds a diagram purely from reactant/product element counts — no
  /// authored positions needed. Atoms of the same element are paired
  /// reactant→product 1:1; any left over (e.g. the skeletal/unbalanced case,
  /// where LHS has more of an element than RHS) simply stay where they
  /// started, visually showing they didn't find a place in the product —
  /// which doubles as a hint that the equation isn't balanced yet.
  factory ReactionDiagramSpec.autoLayout({
    required Map<String, int> lhsAtoms,
    required Map<String, int> rhsAtoms,
  }) {
    const canvasWidth = 600.0;
    const canvasHeight = 260.0;
    const leftX = 150.0;
    const rightX = 450.0;

    double rowY(int row, int total) {
      if (total <= 1) return canvasHeight / 2;
      final step = (canvasHeight - 80) / (total - 1);
      return 40 + step * row;
    }

    double radiusFor(String element) {
      switch (element.trim().toUpperCase()) {
        case 'H':
          return 16;
        case 'O':
        case 'N':
        case 'C':
          return 22;
        default:
          return 28;
      }
    }

    // Product atoms converge onto a single shared point rather than each
    // getting its own row — this is what makes e.g. Mg + O actually read as
    // one combined MgO molecule instead of two circles floating apart.
    Offset clusterOffset(Offset center, int index, int total) {
      if (total <= 1) return center;
      final angle = (2 * math.pi * index) / total;
      const radius = 18.0;
      return center + Offset(radius * math.cos(angle), radius * math.sin(angle));
    }

    final rightTotal = rhsAtoms.values.fold<int>(0, (a, b) => a + b);
    final productCenter = Offset(rightX, canvasHeight / 2);
    final rightSlotsByElement = <String, List<Offset>>{};
    var rightIndex = 0;
    rhsAtoms.forEach((element, count) {
      final slots = <Offset>[];
      for (var i = 0; i < count; i++) {
        slots.add(clusterOffset(productCenter, rightIndex, rightTotal));
        rightIndex++;
      }
      rightSlotsByElement[element] = slots;
    });

    final leftTotal = lhsAtoms.values.fold<int>(0, (a, b) => a + b);
    final atoms = <ReactionAtomSpec>[];
    var leftRow = 0;
    lhsAtoms.forEach((element, count) {
      for (var i = 0; i < count; i++) {
        final start = Offset(leftX, rowY(leftRow, leftTotal));
        final queue = rightSlotsByElement[element];
        final end = (queue != null && queue.isNotEmpty) ? queue.removeAt(0) : start;
        atoms.add(ReactionAtomSpec(
          element: element,
          start: start,
          end: end,
          radius: radiusFor(element),
        ));
        leftRow++;
      }
    });

    // Product-only atoms with no reactant counterpart (rare) — they simply
    // appear already in place.
    rightSlotsByElement.forEach((element, queue) {
      for (final slot in queue) {
        atoms.add(ReactionAtomSpec(
          element: element,
          start: slot,
          end: slot,
          radius: radiusFor(element),
        ));
      }
    });

    return ReactionDiagramSpec(atoms: atoms, canvasWidth: canvasWidth, canvasHeight: canvasHeight);
  }
}
