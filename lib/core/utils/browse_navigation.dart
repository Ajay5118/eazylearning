import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/subject.dart';

/// Parent browse routes preserved when opening a lesson (chapters / modules).
class LessonBrowseContext {
  const LessonBrowseContext({
    this.chapterId,
    this.moduleId,
    this.subjectId,
  });

  final String? chapterId;
  final String? moduleId;
  final String? subjectId;

  static const empty = LessonBrowseContext();

  factory LessonBrowseContext.fromQuery(Map<String, String> params) {
    return LessonBrowseContext(
      chapterId: params['chapterId'],
      moduleId: params['moduleId'],
      subjectId: params['subjectId'],
    );
  }

  LessonBrowseContext merge(LessonBrowseContext other) {
    return LessonBrowseContext(
      chapterId: chapterId ?? other.chapterId,
      moduleId: moduleId ?? other.moduleId,
      subjectId: subjectId ?? other.subjectId,
    );
  }

  String queryString({bool leadingQuestionMark = true}) {
    final parts = <String>[];
    if (chapterId != null && chapterId!.isNotEmpty) {
      parts.add('chapterId=$chapterId');
    }
    if (moduleId != null && moduleId!.isNotEmpty) {
      parts.add('moduleId=$moduleId');
    }
    if (subjectId != null && subjectId!.isNotEmpty) {
      parts.add('subjectId=$subjectId');
    }
    if (parts.isEmpty) return '';
    return '${leadingQuestionMark ? '?' : ''}${parts.join('&')}';
  }
}

/// Locate a lesson inside the catalog for resume / deep links.
LessonBrowseContext? browseContextForLesson(
  List<Subject> subjects,
  String lessonId,
) {
  for (final subject in subjects) {
    for (final module in subject.modules) {
      for (final chapter in module.chapters) {
        if (chapter.lessons.any((l) => l.id == lessonId)) {
          return LessonBrowseContext(
            chapterId: chapter.id,
            moduleId: module.id,
            subjectId: subject.id,
          );
        }
      }
    }
  }
  return null;
}

String lessonPath(String lessonId, [LessonBrowseContext? ctx]) {
  final q = (ctx ?? LessonBrowseContext.empty).queryString();
  return '/lesson/$lessonId$q';
}

String chapterPath(String chapterId, [LessonBrowseContext? ctx]) {
  final q = (ctx ?? LessonBrowseContext.empty).queryString();
  return '/chapter/$chapterId$q';
}

/// Leave the lesson player and return to the lessons list or shell.
void exitLesson(BuildContext context, LessonBrowseContext ctx) {
  final router = GoRouter.of(context);
  if (router.canPop()) {
    router.pop();
    return;
  }
  if (ctx.chapterId != null && ctx.chapterId!.isNotEmpty) {
    router.go(chapterPath(ctx.chapterId!, ctx));
    return;
  }
  router.go('/home');
}

/// From the lessons list, return to chapters / modules.
void exitToChapters(BuildContext context, LessonBrowseContext ctx) {
  final router = GoRouter.of(context);
  if (router.canPop()) {
    router.pop();
    return;
  }
  if (ctx.moduleId != null && ctx.moduleId!.isNotEmpty) {
    router.go('/module/${ctx.moduleId}');
    return;
  }
  if (ctx.subjectId != null && ctx.subjectId!.isNotEmpty) {
    router.go('/subject/${ctx.subjectId}');
    return;
  }
  router.go('/subjects');
}
