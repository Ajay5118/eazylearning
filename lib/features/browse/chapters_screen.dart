import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/models/chapter.dart';
import '../../core/models/subject.dart';
import '../../core/providers/providers.dart';
import '../../core/services/progress_service.dart';
import '../../core/utils/grade_band.dart';
import '../../core/utils/browse_navigation.dart';
import '../../widgets/browse/chapter_path_painter.dart';
import '../../widgets/browse/lesson_path_painter.dart';
import '../../widgets/common/tap_scale.dart';
import '../../widgets/common/shimmer_loading.dart';

/// Candy Crush-style chapter path: vertical rhombus nodes on a gold-orange
/// gradient, with active (purple), locked (cream), and complete states.
class ChaptersScreen extends ConsumerWidget {
  const ChaptersScreen({super.key, this.moduleId, this.subjectId})
      : assert(moduleId != null || subjectId != null);

  final String? moduleId;
  final String? subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(progressRefreshProvider);
    final gradeBand = ref.watch(settingsProvider.select((s) => s.gradeBand));
    final progress = ref.watch(progressServiceProvider);
    final isLocal = ref.watch(isLocalContentProvider);

    if (subjectId != null) {
      final chaptersAsync = ref.watch(chaptersForSubjectProvider(subjectId!));
      final subjectAsync = ref.watch(subjectProvider(subjectId!));

      return Scaffold(
        extendBodyBehindAppBar: true,
        body: chaptersAsync.when(
          loading: () => const Center(child: ShimmerCardList(count: 4, cardHeight: 140)),
          error: (e, _) => const AppErrorState(message: 'Could not load chapters'),
          data: (chapters) => _buildChapterPath(
            context: context,
            chapters: isLocal
                ? chapters
                    .where((c) =>
                        c.lessons.any((l) => gradeInBand(l.grade, gradeBand)))
                    .toList()
                : chapters,
            progress: progress,
            gradeBand: gradeBand,
            headerTitle: subjectAsync.maybeWhen(
              data: (s) => s.title,
              orElse: () => 'Chapters',
            ),
            headerSubtitle: 'CHAPTERS',
            moduleIndex: 1,
            parentSubjectId: subjectId,
          ),
        ),
      );
    }

    final moduleAsync = ref.watch(moduleProvider(moduleId!));
    final catalog = ref.watch(catalogProvider);

    final moduleIndex = catalog.maybeWhen(
      data: (subjects) => _moduleNumber(subjects, moduleId!),
      orElse: () => 1,
    );

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: moduleAsync.when(
        loading: () => const Center(child: ShimmerCardList(count: 4, cardHeight: 140)),
        error: (e, _) => const AppErrorState(message: 'Could not load module'),
        data: (module) {
          if (module == null) {
            return const Center(child: Text('Module not found'));
          }
          final chapters = isLocal
              ? module.chapters
                  .where((c) =>
                      c.lessons.any((l) => gradeInBand(l.grade, gradeBand)))
                  .toList()
              : module.chapters;

          return _buildChapterPath(
            context: context,
            chapters: chapters,
            progress: progress,
            gradeBand: gradeBand,
            headerTitle: module.title,
            headerSubtitle: 'MODULE $moduleIndex',
            moduleIndex: moduleIndex,
            parentModuleId: moduleId,
          );
        },
      ),
    );
  }

  Widget _buildChapterPath({
    required BuildContext context,
    required List<Chapter> chapters,
    required ProgressService progress,
    required String gradeBand,
    required String headerTitle,
    required String headerSubtitle,
    required int moduleIndex,
    String? parentModuleId,
    String? parentSubjectId,
  }) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: AppColors.cardGradient),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(painter: ChapterMandalaPainter()),
        ),
        SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ModuleHeader(
                moduleIndex: moduleIndex,
                moduleTitle: headerTitle,
                subtitle: headerSubtitle,
                onBack: () => context.pop(),
              ),
              Expanded(
                child: chapters.isEmpty
                    ? const _EmptyBand()
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                        itemCount: chapters.length * 2 - 1,
                        itemBuilder: (context, i) {
                          if (i.isOdd) {
                            final above = (i - 1) ~/ 2;
                            return CurvedPathConnector(
                              fromLeft: above.isEven,
                              active: _chapterComplete(
                                      chapters[above], progress, gradeBand) ||
                                  _isActiveChapter(
                                      above, chapters, progress, gradeBand),
                              height: 52,
                            );
                          }
                          final index = i ~/ 2;
                          final chapter = chapters[index];
                          final unlocked = _isChapterUnlocked(
                              index, chapters, progress, gradeBand);
                          final complete =
                              _chapterComplete(chapter, progress, gradeBand);
                          final active = _isActiveChapter(
                              index, chapters, progress, gradeBand);

                          return _ChapterRhombus(
                            chapter: chapter,
                            unlocked: unlocked,
                            complete: complete,
                            active: active,
                            onTap: unlocked
                                ? () {
                                    context.push(chapterPath(chapter.id, LessonBrowseContext(
                                      moduleId: parentModuleId,
                                      subjectId: parentSubjectId,
                                    )));
                                  }
                                : null,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  int _moduleNumber(List<Subject> subjects, String id) {
    var n = 1;
    for (final s in subjects) {
      for (final m in s.modules) {
        if (m.id == id) return n;
        n++;
      }
    }
    return 1;
  }

  bool _chapterComplete(
    Chapter c,
    ProgressService progress,
    String gradeBand,
  ) {
    // The backend's own `is_completed` is authoritative when available —
    // more reliable than reconstructing "every lesson completed" from local
    // per-lesson state, which depends on every lesson's progress already
    // having been merged locally and on the grade-band filter lining up
    // exactly with the API's own lesson set.
    if (c.serverCompleted != null) return c.serverCompleted!;

    final inBand =
        c.lessons.where((l) => gradeInBand(l.grade, gradeBand)).toList();
    if (inBand.isEmpty) return false;
    return inBand.every((l) => progress.getLessonProgress(l.id).completed);
  }

  // Chapter locking removed — every chapter is reachable regardless of
  // whether earlier ones are complete.
  bool _isChapterUnlocked(
    int index,
    List<Chapter> chapters,
    ProgressService progress,
    String gradeBand,
  ) =>
      true;

  /// The first unlocked-but-incomplete chapter is "active" on the path.
  int _activeChapterIndex(
    List<Chapter> chapters,
    ProgressService progress,
    String gradeBand,
  ) {
    for (var i = 0; i < chapters.length; i++) {
      if (_isChapterUnlocked(i, chapters, progress, gradeBand) &&
          !_chapterComplete(chapters[i], progress, gradeBand)) {
        return i;
      }
    }
    return chapters.length - 1;
  }

  bool _isActiveChapter(
    int index,
    List<Chapter> chapters,
    ProgressService progress,
    String gradeBand,
  ) {
    return index == _activeChapterIndex(chapters, progress, gradeBand);
  }
}

class _ModuleHeader extends StatelessWidget {
  const _ModuleHeader({
    required this.moduleIndex,
    required this.moduleTitle,
    required this.subtitle,
    required this.onBack,
  });

  final int moduleIndex;
  final String moduleTitle;
  final String subtitle;
  final VoidCallback onBack;

  static const _serif = TextStyle(
    fontFamily: 'serif',
    fontFamilyFallback: ['Georgia', 'Times New Roman', 'Noto Serif'],
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 24, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onBack,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.buttonDeepVioletEnd.withValues(alpha: 0.55),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              child: const Icon(Icons.chevron_left_rounded,
                  color: Colors.white, size: 28),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: AppColors.buttonGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.buttonPurpleStart.withValues(alpha: 0.45),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              '$moduleIndex',
              style: _serif.copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subtitle,
                  style: _serif.copyWith(
                    fontSize: 13,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextPrimary.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  moduleTitle.toUpperCase(),
                  style: _serif.copyWith(
                    fontSize: 22,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterRhombus extends StatelessWidget {
  const _ChapterRhombus({
    required this.chapter,
    required this.unlocked,
    required this.complete,
    required this.active,
    required this.onTap,
  });

  final Chapter chapter;
  final bool unlocked;
  final bool complete;
  final bool active;
  final VoidCallback? onTap;

  static const _serif = TextStyle(
    fontFamily: 'serif',
    fontFamilyFallback: ['Georgia', 'Times New Roman', 'Noto Serif'],
  );

  @override
  Widget build(BuildContext context) {
    final locked = !unlocked;

    BoxDecoration decoration;
    if (locked) {
      decoration = BoxDecoration(
        color: Colors.white.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 1.5,
        ),
      );
    } else if (complete) {
      decoration = BoxDecoration(
        gradient: AppColors.buttonGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.buttonPurpleStart.withValues(alpha: 0.40),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      );
    } else {
      decoration = BoxDecoration(
        gradient: AppColors.buttonGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.buttonPurpleStart.withValues(alpha: 0.50),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      );
    }

    final textColor = locked
        ? AppColors.lightTextPrimary.withValues(alpha: 0.85)
        : Colors.white;

    return Center(
      child: TapScale(
        onTap: onTap,
        child: SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: 148,
                  height: 148,
                  decoration: decoration,
                ),
              ),
              SizedBox(
                width: 168,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (locked) ...[
                      Icon(
                        Icons.lock_outline_rounded,
                        color: AppColors.lightTextPrimary.withValues(alpha: 0.45),
                        size: 22,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (complete && !locked)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Icon(
                          Icons.star_rounded,
                          color: AppColors.starGold,
                          size: 22,
                        ),
                      ),
                    Text(
                      chapter.title.toUpperCase(),
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _serif.copyWith(
                        fontSize: 15,
                        height: 1.15,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (active && !locked && !complete)
                Positioned(
                  top: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.starGold,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'START',
                      style: _serif.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: AppColors.lightTextPrimary,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyBand extends StatelessWidget {
  const _EmptyBand();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'No chapters for your selected grade band yet.\n'
          'Try a different grade at sign-up.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.lightTextPrimary.withValues(alpha: 0.8),
            fontFamily: 'serif',
          ),
        ),
      ),
    );
  }
}
