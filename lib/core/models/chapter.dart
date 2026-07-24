import 'package:flutter/foundation.dart';

import 'lesson.dart';

@immutable
class Chapter {
  const Chapter({
    required this.id,
    required this.title,
    required this.lessons,
    this.serverCompleted,
    this.lessonsCompleted,
    this.totalLessons,
  });

  final String id;
  final String title;
  final List<Lesson> lessons;

  /// The backend's own `is_completed` for this chapter (from `listChapters`'
  /// `user_progress`) — null for bundled/local content, where completion is
  /// reconstructed from per-lesson local state instead. When present, this
  /// is authoritative: more reliable than reconstructing "every lesson
  /// completed" client-side, which depends on every lesson's progress
  /// already having been merged locally and on grade-band filtering lining
  /// up exactly with the API's own lesson set.
  final bool? serverCompleted;
  final int? lessonsCompleted;
  final int? totalLessons;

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
