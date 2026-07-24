import 'package:flutter/material.dart';

import '../../core/models/reaction_diagram.dart';

/// CPK-style element colours (light/dark pair, used as a radial-gradient
/// highlight so each atom reads as a shaded 3D sphere). Falls back to a
/// neutral grey for any element not listed, so new reactions never need a
/// code change — only a new [ReactionDiagramSpec] in content JSON.
class _ElementPalette {
  const _ElementPalette._();

  static const Map<String, (Color, Color)> _colors = {
    'H': (Color(0xFFF5F5F5), Color(0xFFB0B0B0)),
    'O': (Color(0xFF85B7EB), Color(0xFF0C447C)),
    'MG': (Color(0xFFF0997B), Color(0xFF993C1D)),
    'NA': (Color(0xFFCBA6F0), Color(0xFF5B2C8A)),
    'CL': (Color(0xFFA8E6A1), Color(0xFF2E7D32)),
    'C': (Color(0xFF9E9E9E), Color(0xFF2B2B2B)),
    'N': (Color(0xFF9FB6F5), Color(0xFF283593)),
    'S': (Color(0xFFFFF08A), Color(0xFFAB8B00)),
    'CA': (Color(0xFFD9D9C8), Color(0xFF6B6B52)),
    'ZN': (Color(0xFFC9CEDB), Color(0xFF546073)),
    'FE': (Color(0xFFE0A177), Color(0xFF8A4A1E)),
    'CU': (Color(0xFFE3956A), Color(0xFFA24E1E)),
    'K': (Color(0xFFD9B3F0), Color(0xFF6A2E8C)),
    'AL': (Color(0xFFD3D8DD), Color(0xFF6E7780)),
    'I': (Color(0xFFC9A0DC), Color(0xFF5E2A73)),
    'PB': (Color(0xFFB5B8C4), Color(0xFF4A4F5C)),
    'BA': (Color(0xFF7FD4A0), Color(0xFF1B6B3A)),
    'AG': (Color(0xFFE8E8E8), Color(0xFF8A8A8A)),
  };

  static (Color, Color) of(String element) =>
      _colors[element.trim().toUpperCase()] ??
      (const Color(0xFFCFCFCF), const Color(0xFF616161));
}

/// Resolved, render-ready atom (colours looked up from [ReactionAtomSpec.element]).
class _Atom {
  const _Atom({
    required this.start,
    required this.end,
    required this.radius,
    required this.colorLight,
    required this.colorDark,
    required this.label,
    required this.role,
  });

  final Offset start;
  final Offset end;
  final double radius;
  final Color colorLight;
  final Color colorDark;
  final String label;
  final ReactionAtomRole role;

  Offset positionAt(double t) => Offset.lerp(start, end, t)!;

  /// Reactants stay solid then fade out in the back half as they're consumed;
  /// products stay hidden then fade in as they form. Role-neutral atoms are
  /// always fully opaque (hand-authored / atom-count diagrams just move).
  double opacityAt(double t) {
    switch (role) {
      case ReactionAtomRole.reactant:
        return (1 - ((t - 0.5) / 0.35)).clamp(0.0, 1.0);
      case ReactionAtomRole.product:
        return ((t - 0.5) / 0.4).clamp(0.0, 1.0);
      case ReactionAtomRole.none:
        return 1.0;
    }
  }
}

class _ReactionPainter extends CustomPainter {
  _ReactionPainter({
    required this.atoms,
    required this.bonds,
    required this.t,
  });

  final List<_Atom> atoms;
  final List<ReactionBondSpec> bonds;
  final double t;

  bool get _hasRoles => atoms.any((a) => a.role != ReactionAtomRole.none);

  void _drawAtom(Canvas canvas, _Atom atom, Offset center, double opacity) {
    if (opacity <= 0.01) return;
    final gradient = RadialGradient(
      center: const Alignment(-0.3, -0.4),
      radius: 0.9,
      colors: [
        atom.colorLight.withValues(alpha: opacity),
        atom.colorDark.withValues(alpha: opacity),
      ],
    );
    final rect = Rect.fromCircle(center: center, radius: atom.radius);
    final paint = Paint()..shader = gradient.createShader(rect);
    canvas.drawCircle(center, atom.radius, paint);

    final textPainter = TextPainter(
      text: TextSpan(
        text: atom.label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: opacity),
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  /// A static "→" between the reactant and product zones, so equation-derived
  /// diagrams read clearly left-to-right.
  void _drawArrow(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final startX = size.width * 0.44;
    final endX = size.width * 0.56;
    canvas.drawLine(Offset(startX, cy), Offset(endX, cy), paint);
    canvas.drawLine(Offset(endX, cy), Offset(endX - 10, cy - 7), paint);
    canvas.drawLine(Offset(endX, cy), Offset(endX - 10, cy + 7), paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_hasRoles) _drawArrow(canvas, size);

    for (final bond in bonds) {
      final opacity = (1 - (t / bond.fadeOutBy)).clamp(0.0, 1.0);
      if (opacity <= 0) continue;
      final a = atoms[bond.a].positionAt(t);
      final b = atoms[bond.b].positionAt(t);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = const Color(0xFF5F5E5A).withValues(alpha: opacity)
          ..strokeWidth = 4,
      );
    }

    for (final atom in atoms) {
      _drawAtom(canvas, atom, atom.positionAt(t), atom.opacityAt(t));
    }
  }

  @override
  bool shouldRepaint(covariant _ReactionPainter oldDelegate) =>
      oldDelegate.t != t;
}

/// Animated reactants → products atom diagram. Fully data-driven via
/// [spec] so the same widget renders any reaction — atoms merge, split or
/// swap partners purely based on the start/end positions authored in
/// content JSON.
class ReactionDiagramView extends StatefulWidget {
  const ReactionDiagramView({
    super.key,
    required this.spec,
    this.active = true,
  });

  final ReactionDiagramSpec spec;

  /// When true, the diagram plays (or replays) its reactants → products animation.
  final bool active;

  @override
  State<ReactionDiagramView> createState() => _ReactionDiagramViewState();
}

class _ReactionDiagramViewState extends State<ReactionDiagramView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<_Atom> _atoms;

  @override
  void initState() {
    super.initState();
    _atoms = _buildAtoms(widget.spec);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.active) {
      _schedulePlay();
    }
  }

  List<_Atom> _buildAtoms(ReactionDiagramSpec spec) {
    return spec.atoms.map((a) {
      final (light, dark) = _ElementPalette.of(a.element);
      return _Atom(
        start: a.start,
        end: a.end,
        radius: a.radius,
        colorLight: light,
        colorDark: dark,
        label: a.label,
        role: a.role,
      );
    }).toList();
  }

  void _schedulePlay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) _controller.forward(from: 0);
    });
  }

  @override
  void didUpdateWidget(ReactionDiagramView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The step's content (e.g. a different reaction) may be swapped in while
    // this widget stays mounted at the same list position — rebuild the
    // atoms so the animation reflects the new spec instead of replaying the
    // stale one it first mounted with.
    if (oldWidget.spec != widget.spec) {
      setState(() => _atoms = _buildAtoms(widget.spec));
      if (widget.active) _schedulePlay();
      return;
    }
    if (widget.active && !oldWidget.active) {
      _schedulePlay();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _replay() {
    if (_controller.isAnimating) return;
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final scale = (maxWidth / spec.canvasWidth).clamp(0.0, 1.0);
            return SizedBox(
              width: spec.canvasWidth * scale,
              height: spec.canvasHeight * scale,
              child: FittedBox(
                fit: BoxFit.contain,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = Curves.easeInOut.transform(_controller.value);
                    return CustomPaint(
                      size: Size(spec.canvasWidth, spec.canvasHeight),
                      painter: _ReactionPainter(
                        atoms: _atoms,
                        bonds: spec.bonds,
                        t: t,
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: _replay,
          icon: const Icon(Icons.replay_rounded, size: 18, color: Colors.white70),
          label: const Text('Replay', style: TextStyle(color: Colors.white70)),
        ),
      ],
    );
  }
}
