import 'package:flutter/foundation.dart';

import 'lesson.dart';

@immutable
class Chapter {
  const Chapter({
    required this.id,
    required this.title,
    required this.lessons,
  });

  final String id;
  final String title;
  final List<Lesson> lessons;

  factory Chapter.fromJson(Map<String, dynamic> json) {
    final rawLessons = (json['lessons'] as List?) ?? const [];
    return Chapter(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled chapter',
      lessons: rawLessons
          .whereType<Map>()
          .map((e) => Lesson.fromJson(e.cast<String, dynamic>()))
          .toList(),
    );
  }
}
