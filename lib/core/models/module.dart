import 'package:flutter/foundation.dart';

import 'chapter.dart';

@immutable
class Module {
  const Module({
    required this.id,
    required this.title,
    required this.gradeBand,
    required this.icon,
    required this.chapters,
  });

  final String id;
  final String title;
  final String gradeBand;
  final String icon;
  final List<Chapter> chapters;

  /// Append chapters from another file that shares this module id.
  Module mergedWith(Module other) {
    return Module(
      id: id,
      title: title,
      gradeBand: gradeBand,
      icon: icon,
      chapters: [...chapters, ...other.chapters],
    );
  }

  factory Module.fromJson(Map<String, dynamic> json) {
    final rawChapters = (json['chapters'] as List?) ?? const [];
    return Module(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled module',
      gradeBand: (json['grade_band'] as String?) ?? '',
      icon: (json['icon'] as String?) ?? 'book',
      chapters: rawChapters
          .whereType<Map>()
          .map((e) => Chapter.fromJson(e.cast<String, dynamic>()))
          .toList(),
    );
  }
}
