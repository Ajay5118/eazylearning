import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/models/theory_block.dart';
import '../../core/utils/md_to_html.dart';
import 'html_content.dart';

/// Renders a list of [TheoryBlock]s in order — markdown text and data
/// tables. Shared by theory steps (`content.blocks`) and equation steps
/// (`content.caption_blocks`), which use the exact same block schema.
class TheoryBlocksView extends StatelessWidget {
  const TheoryBlocksView({super.key, required this.blocks});

  final List<TheoryBlock> blocks;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final block in blocks) ...[
          _TheoryBlockView(block: block),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

/// Dispatches a single [TheoryBlock] to its renderer — markdown text or a
/// data table (e.g. an atom-count balancing check).
class _TheoryBlockView extends StatelessWidget {
  const _TheoryBlockView({required this.block});

  final TheoryBlock block;

  @override
  Widget build(BuildContext context) {
    final b = block;
    if (b is TheoryTextBlock) {
      return HtmlContent(data: mdToHtml(b.content), fontSize: 16);
    }
    if (b is TheoryTableBlock) {
      return _TheoryTable(block: b);
    }
    return const SizedBox.shrink();
  }
}

/// Renders a [TheoryTableBlock] as a bordered grid. When [TheoryTableBlock.rowStyle]
/// is `"success"` every row is tinted green (fully balanced); otherwise each
/// row is coloured per its `highlight_mismatch_col` cell (✅ green / ❌ red).
class _TheoryTable extends StatelessWidget {
  const _TheoryTable({required this.block});

  final TheoryTableBlock block;

  @override
  Widget build(BuildContext context) {
    final highlightCol = block.highlightMismatchCol;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (block.caption != null) ...[
          Text(
            block.caption!,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white24),
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Table(
            border: TableBorder.symmetric(
              inside: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
            ),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                children: [
                  for (final header in block.headers) _cell(header, bold: true),
                ],
              ),
              for (final row in block.rows)
                TableRow(
                  decoration: BoxDecoration(color: _rowColor(row, highlightCol)),
                  children: [
                    for (var i = 0; i < row.length; i++)
                      _cell(row[i], bold: i == highlightCol),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(String text, {required bool bold}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          color: Colors.white.withValues(alpha: 0.9),
        ),
      ),
    );
  }

  Color? _rowColor(List<String> row, int? highlightCol) {
    if (block.rowStyle == 'success') {
      return AppTheme.accent.withValues(alpha: 0.1);
    }
    if (highlightCol == null || highlightCol >= row.length) return null;
    final cell = row[highlightCol];
    if (cell.contains('✅')) return AppTheme.accent.withValues(alpha: 0.1);
    if (cell.contains('❌')) return Colors.redAccent.withValues(alpha: 0.1);
    return null;
  }
}
