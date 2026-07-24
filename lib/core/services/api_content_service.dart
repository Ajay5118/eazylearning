import '../api/eazy_concepts_api.dart';
import '../constants/grade_bands.dart';
import '../models/chapter.dart';
import '../models/lesson.dart';
import '../models/lesson_step.dart';
import '../models/module.dart';
import '../models/subject.dart';
import 'auth_service.dart';
import 'content_service.dart';
import 'progress_service.dart';

/// Fetches catalog and lessons from the EazyConcepts Django API.
class ApiContentService implements ContentService {
  ApiContentService(this._api, this._auth, this._progress);

  final EazyConceptsApi _api;
  final AuthService _auth;
  final ProgressService _progress;

  final Map<String, Chapter> _chapterCache = {};

  /// `listLessons` embeds each lesson's server-side progress for the current
  /// user — merge it into local storage so a fresh device/login resumes
  /// where the student actually left off instead of restarting every lesson.
  Future<void> _mergeLessonsProgress(List<Map<String, dynamic>> lessonsRaw) async {
    for (final row in lessonsRaw) {
      final lessonId = row['id'];
      if (lessonId == null) continue;
      final remote = _api.mapLessonProgress('$lessonId', row);
      if (remote != null) await _progress.mergeRemoteLessonProgress(remote);
    }
  }

  int get _gradeNumber =>
      int.tryParse(_auth.profile?.gradeBand ?? '') ?? 10;

  int get _gradeId {
    final profile = _auth.profile;
    if (profile?.gradeId != null) return profile!.gradeId!;
    return GradeBands.apiIdForNumber(_gradeNumber) ?? _gradeNumber;
  }

  @override
  Future<List<Subject>> loadCatalog() async {
    final rows = await _api.listSubjects(_gradeId);
    return rows.map(_api.mapSubjectSummary).toList();
  }

  @override
  Future<Subject> loadSubject(String subjectId) async {
    final chapters = await loadChaptersForSubject(subjectId);
    return Subject(
      id: subjectId,
      title: chapters.isNotEmpty ? 'Subject' : 'Subject',
      icon: 'book',
      modules: [
        Module(
          id: 'subject-$subjectId',
          title: 'Chapters',
          gradeBand: _gradeNumber.toString(),
          icon: 'book',
          chapters: chapters,
        ),
      ],
    );
  }

  @override
  Future<List<Chapter>> loadChaptersForSubject(String subjectId) async {
    final rows = await _api.listChapters(int.parse(subjectId));
    final chapters = <Chapter>[];
    for (final row in rows) {
      final chapter = _api.mapChapterSummary(row);
      final lessonsRaw = await _api.listLessons(int.parse(chapter.id));
      await _mergeLessonsProgress(lessonsRaw);
      final lessons = lessonsRaw
          .map((j) => _api.mapLessonSummary(j, gradeNumber: _gradeNumber))
          .toList();
      final full = Chapter(
        id: chapter.id,
        title: chapter.title,
        lessons: lessons,
        serverCompleted: chapter.serverCompleted,
        lessonsCompleted: chapter.lessonsCompleted,
        totalLessons: chapter.totalLessons,
      );
      _chapterCache[full.id] = full;
      chapters.add(full);
    }
    return chapters;
  }

  @override
  Future<Lesson?> loadLesson(String lessonId) async {
    return _api.loadLessonWithStubs(
      int.parse(lessonId),
      gradeNumber: _gradeNumber,
    );
  }

  Future<LessonStep> loadStepContent(Lesson lesson, int stepNumber) async {
    final stepId = lesson.apiStepIdFor(stepNumber);
    if (stepId == null) {
      throw StateError('No API step id for step $stepNumber');
    }
    return _api.loadStepContent(stepId);
  }

  @override
  Future<Module?> findModule(String moduleId) async {
    if (moduleId.startsWith('subject-')) {
      final subjectId = moduleId.substring('subject-'.length);
      final subject = await loadSubject(subjectId);
      return subject.modules.isEmpty ? null : subject.modules.first;
    }
    return null;
  }

  @override
  Future<Chapter?> findChapter(String chapterId) async {
    final cached = _chapterCache[chapterId];
    final lessonsRaw = await _api.listLessons(int.parse(chapterId));
    await _mergeLessonsProgress(lessonsRaw);
    final lessons = lessonsRaw
        .map((j) => _api.mapLessonSummary(j, gradeNumber: _gradeNumber))
        .toList();
    if (lessons.isEmpty && cached == null) return null;
    return Chapter(
      id: chapterId,
      title: cached?.title ?? 'Chapter',
      lessons: lessons,
      serverCompleted: cached?.serverCompleted,
      lessonsCompleted: cached?.lessonsCompleted,
      totalLessons: cached?.totalLessons,
    );
  }
}
