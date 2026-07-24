import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme.dart';
import '../../core/models/lesson_step.dart';
import '../../core/utils/md_to_html.dart';
import '../../core/utils/media_url.dart';
import '../../widgets/common/html_content.dart';
import '../../widgets/common/responsive_latex.dart';
import '../../widgets/common/theory_blocks_view.dart';
import 'step_frame.dart';

/// Stage 1 — "what is what". A focused concept explanation with optional
/// bullet points. Unlocks on scroll.
class TheoryStepView extends StatelessWidget {
  const TheoryStepView({super.key, required this.step});

  final TheoryStep step;

  @override
  Widget build(BuildContext context) {
    return StepFrame(
      badge: 'Concept',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF6C5CE7), AppTheme.accent]),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.lightbulb_rounded,
                color: Colors.white, size: 32),
          ),
          const SizedBox(height: 20),
          if (step.title.isNotEmpty)
            Text(
              step.title,
              style:
                  const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
          if (step.image != null) ...[
            const SizedBox(height: 18),
            _StepImage(url: step.image!, alt: step.alt),
            if (step.caption != null) ...[
              const SizedBox(height: 10),
              Text(
                step.caption!,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ],
            if (step.source != null) ...[
              const SizedBox(height: 4),
              Text(
                step.source!,
                style: TextStyle(
                  fontSize: 11.5,
                  fontStyle: FontStyle.italic,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ],
          ],
          if (step.body.isNotEmpty) ...[
            const SizedBox(height: 14),
            HtmlContent(data: mdToHtml(step.body)),
          ],
          if (step.latexBlocks.isNotEmpty) ...[
            const SizedBox(height: 18),
            for (final latex in step.latexBlocks)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ResponsiveLatex(
                  latex: latex,
                  fontSize: 26,
                ),
              ),
          ],
          if (step.points.isNotEmpty) ...[
            const SizedBox(height: 18),
            for (final p in step.points)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 4, right: 10),
                      child: Icon(Icons.check_circle_rounded,
                          color: AppTheme.accent, size: 18),
                    ),
                    Expanded(
                      child: HtmlContent(data: p, fontSize: 16),
                    ),
                  ],
                ),
              ),
          ],
          if (step.blocks.isNotEmpty) ...[
            const SizedBox(height: 18),
            TheoryBlocksView(blocks: step.blocks),
          ],
        ],
      ),
    );
  }
}

class _StepImage extends StatelessWidget {
  const _StepImage({required this.url, this.alt});

  final String url;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveMediaUrl(url)!;
    final errorPlaceholder = Container(
      height: 160,
      alignment: Alignment.center,
      color: Colors.white.withValues(alpha: 0.05),
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: Colors.white38,
        size: 32,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: resolved.toLowerCase().endsWith('.svg')
          ? SvgPicture.network(
              resolved,
              semanticsLabel: alt,
              placeholderBuilder: (_) => errorPlaceholder,
            )
          : Image.network(
              resolved,
              semanticLabel: alt,
              errorBuilder: (_, __, ___) => errorPlaceholder,
            ),
    );
  }
}
