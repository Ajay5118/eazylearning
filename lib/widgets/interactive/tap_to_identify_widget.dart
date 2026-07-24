import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/media_url.dart';

/// One tappable hotspot on the image, positioned as a fraction (0-1) of the
/// image's width/height so it stays correct at any render size.
class TapTarget {
  const TapTarget({
    required this.id,
    required this.label,
    required this.x,
    required this.y,
  });

  final String id;
  final String label;
  final double x;
  final double y;

  factory TapTarget.fromJson(Map<String, dynamic> json) {
    return TapTarget(
      id: (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      x: (json['x'] as num?)?.toDouble() ?? 0.5,
      y: (json['y'] as num?)?.toDouble() ?? 0.5,
    );
  }
}

/// "Tap each part of the diagram to identify it" — an image with invisible
/// hotspots; tapping one reveals its label permanently. Unlocks once every
/// target has been found. Works for any labeled diagram the backend sends
/// (anatomy, geography, circuit parts, etc.), not a fixed image.
class TapToIdentifyWidget extends StatefulWidget {
  const TapToIdentifyWidget({
    super.key,
    required this.imageUrl,
    required this.targets,
    this.hint,
    this.successMessage,
    this.onInteracted,
    this.onUnitTick,
  });

  final String imageUrl;
  final List<TapTarget> targets;
  final String? hint;
  final String? successMessage;
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory TapToIdentifyWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final rawTargets = (params['targets'] as List?) ?? const [];
    return TapToIdentifyWidget(
      imageUrl: resolveMediaUrl(params['image_url'] as String?) ?? '',
      targets: rawTargets
          .whereType<Map>()
          .map((e) => TapTarget.fromJson(e.cast<String, dynamic>()))
          .toList(),
      hint: params['hint'] as String?,
      successMessage: params['success_message'] as String?,
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<TapToIdentifyWidget> createState() => _TapToIdentifyWidgetState();
}

class _TapToIdentifyWidgetState extends State<TapToIdentifyWidget> {
  final Set<String> _found = {};
  bool _showHint = false;

  bool get _allFound =>
      widget.targets.isNotEmpty && _found.length >= widget.targets.length;

  void _onTapTarget(TapTarget target) {
    if (_found.contains(target.id)) return;
    widget.onUnitTick?.call();
    setState(() => _found.add(target.id));
    if (_allFound) widget.onInteracted?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${_found.length}/${widget.targets.length} identified',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: Colors.white.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 10),
        AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(color: Colors.black.withValues(alpha: 0.25)),
                    if (widget.imageUrl.isNotEmpty)
                      Image.network(
                        widget.imageUrl,
                        fit: BoxFit.fill,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Icon(
                            Icons.image_not_supported_outlined,
                            color: Colors.white38,
                            size: 32,
                          ),
                        ),
                      ),
                    for (final t in widget.targets)
                      Positioned(
                        left: t.x * constraints.maxWidth - 22,
                        top: t.y * constraints.maxHeight - 22,
                        child: _TargetDot(
                          label: t.label,
                          found: _found.contains(t.id),
                          onTap: () => _onTapTarget(t),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        if (_allFound) ...[
          const SizedBox(height: 16),
          _SuccessBanner(message: widget.successMessage ?? 'All identified!'),
        ] else ...[
          const SizedBox(height: 10),
          Text(
            'Tap each highlighted part on the image.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.55)),
          ),
          if (widget.hint != null) ...[
            const SizedBox(height: 8),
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

class _TargetDot extends StatelessWidget {
  const _TargetDot({
    required this.label,
    required this.found,
    required this.onTap,
  });

  final String label;
  final bool found;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (found) {
      return IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.accent.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 6,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 14),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 2),
          ),
          child: const Icon(Icons.add, color: Colors.white, size: 20),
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
