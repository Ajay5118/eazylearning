import 'package:flutter/foundation.dart';

import 'module.dart';

@immutable
class Subject {
  const Subject({
    required this.id,
    required this.title,
    required this.modules,
    this.icon = 'book',
    this.chapterCount,
  });

  final String id;
  final String title;
  final String icon;
  final List<Module> modules;

  /// From API summary when modules are not loaded yet.
  final int? chapterCount;

  factory Subject.fromJson(Map<String, dynamic> json) {
    final rawModules = (json['modules'] as List?) ?? const [];
    final subjectId = (json['subject'] as String?) ?? (json['id'] as String?) ?? '';
    return Subject(
      id: subjectId,
      title: (json['title'] as String?) ?? _titleCase(subjectId),
      icon: (json['icon'] as String?) ?? 'book',
      modules: rawModules
          .whereType<Map>()
          .map((e) => Module.fromJson(e.cast<String, dynamic>()))
          .toList(),
    );
  }

  Subject copyWith({String? title, String? icon, List<Module>? modules, int? chapterCount}) {
    return Subject(
      id: id,
      title: title ?? this.title,
      icon: icon ?? this.icon,
      modules: modules ?? this.modules,
      chapterCount: chapterCount ?? this.chapterCount,
    );
  }

  /// Merge another subject's modules into this one (used when a subject's
  /// content is split across multiple JSON files). Modules with the same id
  /// have their chapters combined.
  Subject mergedWith(Subject other) {
    final byId = <String, Module>{for (final m in modules) m.id: m};
    for (final m in other.modules) {
      byId[m.id] = byId.containsKey(m.id) ? byId[m.id]!.mergedWith(m) : m;
    }
    return Subject(
      id: id,
      title: title,
      icon: icon,
      modules: byId.values.toList(),
    );
  }

  static String _titleCase(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}
