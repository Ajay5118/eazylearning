import 'package:flutter/foundation.dart';

/// One piece of a theory step's `blocks` array — either a markdown [TextBlock]
/// or a [TableBlock] (e.g. an atom-count table for balancing an equation).
/// Rendered in order, interleaved with each other.
@immutable
abstract class TheoryBlock {
  const TheoryBlock();

  factory TheoryBlock.fromJson(Map<String, dynamic> json) {
    switch (json['type'] as String?) {
      case 'text':
        return TheoryTextBlock(content: (json['content'] as String?) ?? '');
      case 'table':
        return TheoryTableBlock.fromJson(json);
      default:
        return const TheoryUnknownBlock();
    }
  }

  static List<TheoryBlock> listFromJson(dynamic raw) {
    final list = (raw as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => TheoryBlock.fromJson(e.cast<String, dynamic>()))
        .toList();
  }
}

/// A markdown-formatted paragraph (bold/italic/inline-code/newlines).
class TheoryTextBlock extends TheoryBlock {
  const TheoryTextBlock({required this.content});

  final String content;
}

/// A data table, e.g. an atom-count check for balancing an equation.
/// [rowStyle] `"success"` tints every row green (fully balanced); otherwise
/// each row is coloured per-cell using [highlightMismatchCol] (a ✅/❌ column).
class TheoryTableBlock extends TheoryBlock {
  const TheoryTableBlock({
    required this.headers,
    required this.rows,
    this.caption,
    this.rowStyle,
    this.highlightMismatchCol,
  });

  final List<String> headers;
  final List<List<String>> rows;
  final String? caption;
  final String? rowStyle;
  final int? highlightMismatchCol;

  factory TheoryTableBlock.fromJson(Map<String, dynamic> json) {
    final rawRows = (json['rows'] as List?) ?? const [];
    return TheoryTableBlock(
      headers: (json['headers'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      rows: rawRows
          .whereType<List>()
          .map((r) => r.map((e) => e.toString()).toList())
          .toList(),
      caption: json['caption'] as String?,
      rowStyle: json['row_style'] as String?,
      highlightMismatchCol: (json['highlight_mismatch_col'] as num?)?.toInt(),
    );
  }
}

class TheoryUnknownBlock extends TheoryBlock {
  const TheoryUnknownBlock();
}
