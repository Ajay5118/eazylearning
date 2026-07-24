import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/models/lesson.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/grade_band.dart';
import '../../core/utils/browse_navigation.dart';
import '../../core/utils/lesson_path_logic.dart';
import '../../widgets/browse/lesson_path_painter.dart';
import '../../widgets/common/tap_scale.dart';
import '../../widgets/common/shimmer_loading.dart';

/// Candy Crush-style lesson path: circular nodes on a curved zig-zag trail,
/// with lock / active / complete states and star display.
class LessonsScreen extends ConsumerWidget {
  const LessonsScreen({super.key, required this.chapterId});

  final String chapterId;

  static const _nodeSize = 104.0;
  static const _nodeRadius = _nodeSize / 2;
  static const _rowHeight = 196.0;
  static const _topPadding = 12.0;
  static const _bottomPadding = 36.0;
  static const _horizontalInset = 48.0;

  void _popToChapters(BuildContext context) {
    final params = GoRouterState.of(context).uri.queryParameters;
    exitToChapters(
      context,
      LessonBrowseContext.fromQuery(params),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(progressRefreshProvider);
    final gradeBand = ref.watch(settingsProvider.select((s) => s.gradeBand));
    final chapterAsync = ref.watch(chapterProvider(chapterId));
    final progress = ref.watch(progressServiceProvider);
    final isLocal = ref.watch(isLocalContentProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => _popToChapters(context),
        ),
        automaticallyImplyLeading: false,
        title: chapterAsync.maybeWhen(
          data: (c) => Text(c?.title ?? 'Lessons'),
          orElse: () => const Text('Lessons'),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: chapterAsync.when(
          loading: () => const Center(child: ShimmerCardList(count: 4, cardHeight: 100)),
          error: (e, _) => const AppErrorState(message: 'Could not load lessons'),
          data: (chapter) {
            if (chapter == null) {
              return const Center(child: Text('Chapter not found'));
            }
            final lessons = isLocal
                ? chapter.lessons
                    .where((l) => gradeInBand(l.grade, gradeBand))
                    .toList()
                : chapter.lessons;

            if (lessons.isEmpty) {
              return const _EmptyBand();
            }

            return LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final leftX = _horizontalInset + _nodeRadius;
                final rightX = width - _horizontalInset - _nodeRadius;
                final pathHeight = _topPadding +
                    lessons.length * _rowHeight +
                    _bottomPadding;
                final minHeight = constraints.maxHeight;
                final effectiveHeight =
                    pathHeight < minHeight ? minHeight : pathHeight;

                final segmentActive = [
                  for (var i = 0; i < lessons.length - 1; i++)
                    isPathSegmentActiveWithProgress(i, lessons, progress),
                ];

                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: SizedBox(
                    height: effectiveHeight,
                    width: width,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: LessonPathPainter(
                              nodeCount: lessons.length,
                              leftX: leftX,
                              rightX: rightX,
                              topPadding: _topPadding,
                              rowHeight: _rowHeight,
                              nodeRadius: _nodeRadius,
                              segmentActive: segmentActive,
                            ),
                          ),
                        ),
                        for (var i = 0; i < lessons.length; i++)
                          _positionedNode(
                            index: i,
                            lesson: lessons[i],
                            state: lessonPathState(i, lessons, progress),
                            leftX: leftX,
                            rightX: rightX,
                            onTap: () {
                              final s = lessonPathState(i, lessons, progress);
                              if (!s.unlocked) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Complete the previous lesson to unlock this one.',
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                                return;
                              }
                              final browse = LessonBrowseContext.fromQuery(
                                GoRouterState.of(context).uri.queryParameters,
                              ).merge(LessonBrowseContext(chapterId: chapterId));
                              context.push(
                                lessonPath(lessons[i].id, browse),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _positionedNode({
    required int index,
    required Lesson lesson,
    required LessonPathState state,
    required double leftX,
    required double rightX,
    required VoidCallback onTap,
  }) {
    final centerX = index.isEven ? leftX : rightX;
    final top = _topPadding + index * _rowHeight;

    return Positioned(
      left: centerX - 84,
      top: top,
      width: 168,
      child: _LessonNode(
        index: index,
        lesson: lesson,
        state: state,
        onTap: onTap,
      ),
    );
  }
}

class _LessonNode extends StatefulWidget {
  const _LessonNode({
    required this.index,
    required this.lesson,
    required this.state,
    required this.onTap,
  });

  final int index;
  final Lesson lesson;
  final LessonPathState state;
  final VoidCallback onTap;

  @override
  State<_LessonNode> createState() => _LessonNodeState();
}

class _LessonNodeState extends State<_LessonNode>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow;

  @override
  void initState() {
    super.initState();
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.state.active) _glow.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _LessonNode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.active && !oldWidget.state.active) {
      _glow.repeat(reverse: true);
    } else if (!widget.state.active && oldWidget.state.active) {
      _glow
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final index = widget.index;
    final lesson = widget.lesson;
    final gradient = _nodeGradient(state);
    final glow = state.completed
        ? AppColors.cardGoldStart
        : state.active
            ? AppColors.cardGoldStart
            : AppColors.starEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: TapScale(
            onTap: widget.onTap,
            child: SizedBox(
              width: 124,
              height: 124,
              child: AnimatedBuilder(
                animation: _glow,
                builder: (context, child) {
                  final t = state.active ? _glow.value : 0.0;
                  final ringAlpha = 0.45 + 0.55 * t;
                  final softAlpha = 0.18 + 0.32 * t;
                  final blur = 10.0 + 18.0 * t;
                  final spread = 1.0 + 3.0 * t;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      if (state.active) ...[
                        // Soft outer bloom that pulses outward.
                        Container(
                          width: 118 + 6 * t,
                          height: 118 + 6 * t,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.cardGoldStart
                                    .withValues(alpha: softAlpha),
                                blurRadius: blur,
                                spreadRadius: spread,
                              ),
                              BoxShadow(
                                color: AppColors.buttonPurpleStart
                                    .withValues(alpha: softAlpha * 0.55),
                                blurRadius: blur * 0.8,
                                spreadRadius: spread * 0.5,
                              ),
                            ],
                          ),
                        ),
                        // Crisp 3px glowing outer ring.
                        Container(
                          width: 116,
                          height: 116,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.cardGoldStart
                                  .withValues(alpha: ringAlpha),
                              width: 3,
                            ),
                          ),
                        ),
                      ],
                      child!,
                    ],
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: gradient,
                    border: Border.all(
                      color: state.active
                          ? Colors.white.withValues(alpha: 0.7)
                          : Colors.white.withValues(alpha: 0.18),
                      width: state.active ? 3 : 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: glow.withValues(
                          alpha: state.active
                              ? 0.55
                              : (state.unlocked ? 0.45 : 0.15),
                        ),
                        blurRadius: state.active ? 28 : 18,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        !state.unlocked
                            ? Icons.lock_rounded
                            : state.completed
                                ? Icons.check_rounded
                                : Icons.play_arrow_rounded,
                        color: state.unlocked
                            ? (state.completed
                                ? AppColors.lightTextPrimary
                                : AppColors.darkTextPrimary)
                            : AppColors.darkTextSecondary,
                        size: 40,
                      ),
                      Positioned(
                        top: 10,
                        left: 0,
                        right: 0,
                        child: Text(
                          '${index + 1}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: (state.unlocked
                                    ? AppColors.lightTextPrimary
                                    : AppColors.darkTextSecondary)
                                .withValues(alpha: 0.75),
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _Stars(stars: state.completed ? state.stars : 0),
        const SizedBox(height: 6),
        SizedBox(
          width: 168,
          child: Text(
            lesson.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: state.active
                  ? AppColors.cardGoldStart
                  : state.unlocked
                      ? AppColors.darkTextPrimary
                      : AppColors.darkTextSecondary,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Grade ${lesson.grade} · ${lesson.estimatedMinutes} min',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.darkTextSecondary.withValues(alpha: 0.85),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  LinearGradient _nodeGradient(LessonPathState state) {
    if (!state.unlocked) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.starEmpty.withValues(alpha: 0.65),
          AppColors.darkSurface2,
        ],
      );
    }
    if (state.completed) return AppColors.cardGradient;
    if (state.active) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.buttonPurpleStart, AppColors.buttonDeepVioletEnd],
      );
    }
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        AppColors.buttonPurpleStart.withValues(alpha: 0.75),
        AppColors.buttonDeepVioletEnd.withValues(alpha: 0.85),
      ],
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 18,
            color: i < stars ? AppColors.starGold : AppColors.starEmpty,
          ),
      ],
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
          'No lessons for your selected grade band yet.\n'
          'Try a different grade at sign-up.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.darkTextSecondary),
        ),
      ),
    );
  }
}
