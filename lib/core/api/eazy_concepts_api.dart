import '../models/chapter.dart';
import '../models/lesson.dart';
import '../models/lesson_step.dart';
import '../models/subject.dart';
import '../utils/json_coerce.dart';
import '../network/api_client.dart';
import 'api_step_mapper.dart';

/// EazyConcepts REST API — matches Postman collection `EazyConcepts API`.
class EazyConceptsApi {
  EazyConceptsApi(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> registerStudent({
    required String phone,
    required String fullName,
    required String password,
    required int gradeId,
    int? schoolId,
    String? pincode,
    String? email,
  }) =>
      _client.postJson('/api/auth/register/student/', {
        'phone': phone,
        'full_name': fullName,
        'password': password,
        'grade_id': gradeId,
        if (schoolId != null) 'school': schoolId,
        if (pincode != null && pincode.isNotEmpty) 'pincode': pincode,
        if (email != null && email.isNotEmpty) 'email': email,
      });

  Future<Map<String, dynamic>> login({
    required String phone,
    required String password,
  }) =>
      _client.postJson('/api/auth/login/', {
        'phone': phone,
        'password': password,
      });

  /// Exchange a Google ID token for JWT (backend must implement this route).
  Future<Map<String, dynamic>> loginWithGoogle({required String idToken}) =>
      _client.postJson('/api/auth/google/', {'id_token': idToken});

  Future<Map<String, dynamic>> refreshToken(String refresh) =>
      _client.postJson('/api/auth/token/refresh/', {'refresh': refresh});

  Future<Map<String, dynamic>> getProfile() =>
      _client.getJson('/api/auth/profile/');

  Future<List<Map<String, dynamic>>> listSchools() =>
      _client.getJsonList('/api/schools/');

  Future<List<Map<String, dynamic>>> listGrades() =>
      _client.getJsonList('/api/grades/');

  Future<List<Map<String, dynamic>>> listSubjects(int gradeId) =>
      _client.getJsonList('/api/grades/$gradeId/subjects/');

  Future<List<Map<String, dynamic>>> listChapters(int subjectId) =>
      _client.getJsonList('/api/subjects/$subjectId/chapters/');

  Future<List<Map<String, dynamic>>> listLessons(int chapterId) =>
      _client.getJsonList('/api/chapters/$chapterId/lessons/');

  Future<Map<String, dynamic>> getLessonDetail(int lessonId) =>
      _client.getJson('/api/lessons/$lessonId/');

  Future<Map<String, dynamic>> getStepContent(int stepId) =>
      _client.getJson('/api/steps/$stepId/');

  Future<void> recordStepProgress({
    required int stepId,
    required bool completed,
    required int timeSpentSeconds,
  }) async {
    await _client.postJson('/api/progress/', {
      'step_id': stepId,
      'completed': completed,
      'time_spent_seconds': timeSpentSeconds,
    });
  }

  Future<Map<String, dynamic>> submitQuizAnswer({
    required int stepId,
    required int questionIndex,
    required num selectedAnswer,
  }) =>
      _client.postJson('/api/progress/quiz/', {
        'step_id': stepId,
        'question_index': questionIndex,
        'selected_answer': selectedAnswer,
      });

  Future<Map<String, dynamic>> myProgressSummary() =>
      _client.getJson('/api/progress/me/');

  Subject mapSubjectSummary(Map<String, dynamic> json) {
    return Subject(
      id: '${json['id']}',
      title: jsonStringOr(json['name'], 'Subject'),
      icon: _iconFromColor(jsonString(json['color'])),
      modules: const [],
      chapterCount: (json['chapter_count'] as num?)?.toInt(),
    );
  }

  Chapter mapChapterSummary(Map<String, dynamic> json) {
    return Chapter(
      id: '${json['id']}',
      title: jsonStringOr(json['title'], 'Chapter'),
      lessons: const [],
    );
  }

  Lesson mapLessonSummary(Map<String, dynamic> json, {required int gradeNumber}) {
    return Lesson(
      id: '${json['id']}',
      title: jsonStringOr(json['title'], 'Lesson'),
      grade: gradeNumber,
      estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt() ?? 5,
      masteryThreshold: (json['mastery_threshold'] as num?)?.toInt() ?? 80,
      steps: const [],
    );
  }

  Future<Lesson> loadLessonWithStubs(int lessonId, {required int gradeNumber}) async {
    final detail = await getLessonDetail(lessonId);
    final stubs = (detail['steps'] as List?) ?? const [];
    final steps = <LessonStep>[];
    final apiIds = <int, int>{};

    for (final raw in stubs) {
      if (raw is! Map) continue;
      final stub = raw.cast<String, dynamic>();
      final order = jsonInt(stub['order']) ??
          jsonInt(stub['step_number']) ??
          steps.length + 1;
      final stepId = jsonInt(stub['id']);
      if (stepId != null) apiIds[order] = stepId;

      steps.add(ApiStepMapper.placeholderFromStub(
        order: order,
        stepType: jsonStringOr(stub['step_type'], 'theory'),
        unlock: jsonStringOr(stub['unlock_condition'], 'scroll'),
      ));
    }
    steps.sort((a, b) => a.stepNumber.compareTo(b.stepNumber));

    return Lesson(
      id: '${detail['id'] ?? lessonId}',
      title: jsonStringOr(detail['title'], 'Lesson'),
      grade: gradeNumber,
      estimatedMinutes: (detail['estimated_minutes'] as num?)?.toInt() ?? 5,
      masteryThreshold: (detail['mastery_threshold'] as num?)?.toInt() ?? 80,
      steps: steps,
      stepApiIds: apiIds,
    );
  }

  Future<LessonStep> loadStepContent(int stepId) async {
    final json = await getStepContent(stepId);
    return ApiStepMapper.fromApiStep(json);
  }

  String _iconFromColor(String? color) {
    if (color == null) return 'book';
    if (color.toLowerCase().contains('4caf')) return 'calculate';
    if (color.toLowerCase().contains('2196')) return 'science';
    return 'book';
  }
}
