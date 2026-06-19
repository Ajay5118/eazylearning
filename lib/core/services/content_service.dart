import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/chapter.dart';
import '../models/lesson.dart';
import '../models/module.dart';
import '../models/subject.dart';

/// The single seam between the UI/business layer and the content source.
///
/// Phase 1 implementation reads bundled JSON ([JsonContentService]).
/// Phase 2 swaps in an HTTP-backed implementation (`ApiContentService`)
/// without touching any UI or business logic — every screen depends only on
/// this abstraction (via Riverpod providers).
abstract class ContentService {
  /// All subjects with their full module/chapter/lesson tree.
  Future<List<Subject>> loadCatalog();

  /// A single subject (merged across however many files back it).
  Future<Subject> loadSubject(String subjectId);

  /// Look up a single lesson by id across the whole catalog.
  Future<Lesson?> loadLesson(String lessonId);

  /// Look up a module by id across the whole catalog.
  Future<Module?> findModule(String moduleId);

  /// Look up chapters for a subject (API: no module layer).
  Future<List<Chapter>> loadChaptersForSubject(String subjectId);

  /// Look up a chapter by id across the whole catalog.
  Future<Chapter?> findChapter(String chapterId);
}

/// Reads content from bundled JSON assets described by a manifest.
///
/// `assets/content/manifest.json`:
/// ```json
/// {
///   "subjects": [
///     { "id": "mathematics", "title": "Mathematics", "icon": "calculate",
///       "files": ["math/geometry.json", "math/arithmetic.json"] }
///   ]
/// }
/// ```
class JsonContentService implements ContentService {
  JsonContentService({this.manifestPath = 'assets/content/manifest.json'});

  final String manifestPath;

  // In-memory caches so repeated navigation never re-reads/parses assets.
  List<Subject>? _catalogCache;
  final Map<String, Lesson> _lessonIndex = {};

  Future<List<Subject>> _ensureCatalog() async {
    if (_catalogCache != null) return _catalogCache!;

    final manifestRaw = await rootBundle.loadString(manifestPath);
    final manifest = jsonDecode(manifestRaw) as Map<String, dynamic>;
    final entries = (manifest['subjects'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();

    final subjects = <Subject>[];
    for (final entry in entries) {
      final id = entry['id'] as String? ?? '';
      final title = entry['title'] as String? ?? id;
      final icon = entry['icon'] as String? ?? 'book';
      final files = (entry['files'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();

      Subject? merged;
      for (final file in files) {
        final raw = await rootBundle.loadString('assets/content/$file');
        final parsed = Subject.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        merged = merged == null ? parsed : merged.mergedWith(parsed);
      }

      final subject = (merged ?? Subject(id: id, title: title, modules: const []))
          .copyWith(title: title, icon: icon);
      subjects.add(subject);
    }

    _indexLessons(subjects);
    _catalogCache = subjects;
    return subjects;
  }

  void _indexLessons(List<Subject> subjects) {
    _lessonIndex.clear();
    for (final s in subjects) {
      for (final m in s.modules) {
        for (final c in m.chapters) {
          for (final l in c.lessons) {
            _lessonIndex[l.id] = l;
          }
        }
      }
    }
  }

  @override
  Future<List<Subject>> loadCatalog() => _ensureCatalog();

  @override
  Future<Subject> loadSubject(String subjectId) async {
    final catalog = await _ensureCatalog();
    return catalog.firstWhere(
      (s) => s.id == subjectId,
      orElse: () => Subject(id: subjectId, title: subjectId, modules: const []),
    );
  }

  @override
  Future<Lesson?> loadLesson(String lessonId) async {
    await _ensureCatalog();
    return _lessonIndex[lessonId];
  }

  @override
  Future<Module?> findModule(String moduleId) async {
    final catalog = await _ensureCatalog();
    for (final s in catalog) {
      for (final m in s.modules) {
        if (m.id == moduleId) return m;
      }
    }
    return null;
  }

  @override
  Future<Chapter?> findChapter(String chapterId) async {
    final catalog = await _ensureCatalog();
    for (final s in catalog) {
      for (final m in s.modules) {
        for (final c in m.chapters) {
          if (c.id == chapterId) return c;
        }
      }
    }
    return null;
  }

  @override
  Future<List<Chapter>> loadChaptersForSubject(String subjectId) async {
    final subject = await loadSubject(subjectId);
    return subject.modules.expand((m) => m.chapters).toList();
  }

  /// Find which chapter a lesson belongs to (used for "next lesson" sequencing
  /// and breadcrumbs). Returns null if not found.
  Future<Chapter?> chapterForLesson(String lessonId) async {
    final catalog = await _ensureCatalog();
    for (final s in catalog) {
      for (final m in s.modules) {
        for (final c in m.chapters) {
          if (c.lessons.any((l) => l.id == lessonId)) return c;
        }
      }
    }
    return null;
  }
}
