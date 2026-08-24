import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/models/lesson.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/browse_navigation.dart';
import '../../core/utils/grade_band.dart';
import '../../core/utils/lesson_path_logic.dart';
import '../../widgets/browse/lesson_path_painter.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/common/tap_scale.dart';

/// Candy Crush-style lesson path: circular nodes on a curved zig-zag trail,
/// with lock / active / complete states and star display.
class LessonsScreen extends ConsumerWidget {
  const LessonsScreen({super.key, required this.chapterId});

  final String chapterId;

  static const _nodeSize = 104.0;
  static const _glowBox = 124.0;
  static const _circleRadius = _nodeSize / 2;
  static const _nodeCenterY = _glowBox / 2;
  static const _rowHeight = 208.0;
  static const _topPadding = 20.0;
  static const _bottomPadding = 48.0;
  static const _horizontalInset = 40.0;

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
          loading: () =>
              const Center(child: ShimmerCardList(count: 4, cardHeight: 100)),
          error: (e, _) =>
              const AppErrorState(message: 'Could not load lessons'),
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

            final activeIndex = activeLessonIndex(
              lessons,
              progress.getLessonProgress,
            );

            return _LessonPathView(
              lessons: lessons,
              activeIndex: activeIndex,
              chapterId: chapterId,
              progressLookup: (i) => lessonPathState(i, lessons, progress),
              segmentActive: [
                for (var i = 0; i < lessons.length - 1; i++)
                  isPathSegmentActiveWithProgress(i, lessons, progress),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LessonPathView extends StatefulWidget {
  const _LessonPathView({
    required this.lessons,
    required this.activeIndex,
    required this.chapterId,
    required this.progressLookup,
    required this.segmentActive,
  });

  final List<Lesson> lessons;
  final int activeIndex;
  final String chapterId;
  final LessonPathState Function(int index) progressLookup;
  final List<bool> segmentActive;

  @override
  State<_LessonPathView> createState() => _LessonPathViewState();
}

class _LessonPathViewState extends State<_LessonPathView> {
  final _scroll = ScrollController();
  bool _didScrollToActive = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
  }

  @override
  void didUpdateWidget(covariant _LessonPathView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeIndex != widget.activeIndex) {
      _didScrollToActive = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
    }
  }

  void _scrollToActive() {
    if (!mounted || _didScrollToActive || !_scroll.hasClients) return;
    final target = LessonsScreen._topPadding +
        widget.activeIndex * LessonsScreen._rowHeight -
        80;
    final max = _scroll.position.maxScrollExtent;
    _scroll.animateTo(
      target.clamp(0.0, max),
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeOutCubic,
    );
    _didScrollToActive = true;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final leftX = LessonsScreen._horizontalInset + LessonsScreen._circleRadius;
        final rightX =
            width - LessonsScreen._horizontalInset - LessonsScreen._circleRadius;
        final pathHeight = LessonsScreen._topPadding +
            widget.lessons.length * LessonsScreen._rowHeight +
            LessonsScreen._bottomPadding;
        final effectiveHeight =
            pathHeight < constraints.maxHeight ? constraints.maxHeight : pathHeight;

        return SingleChildScrollView(
          controller: _scroll,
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
                      nodeCount: widget.lessons.length,
                      leftX: leftX,
                      rightX: rightX,
                      topPadding: LessonsScreen._topPadding,
                      rowHeight: LessonsScreen._rowHeight,
                      nodeCenterY: LessonsScreen._nodeCenterY,
                      circleRadius: LessonsScreen._circleRadius,
                      segmentActive: widget.segmentActive,
                    ),
                  ),
                ),
                for (var i = 0; i < widget.lessons.length; i++)
                  _positionedNode(
                    context: context,
                    index: i,
                    lesson: widget.lessons[i],
                    state: widget.progressLookup(i),
                    leftX: leftX,
                    rightX: rightX,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _positionedNode({
    required BuildContext context,
    required int index,
    required Lesson lesson,
    required LessonPathState state,
    required double leftX,
    required double rightX,
  }) {
    final centerX = index.isEven ? leftX : rightX;
    final top = LessonsScreen._topPadding + index * LessonsScreen._rowHeight;

    return Positioned(
      left: centerX - 88,
      top: top,
      width: 176,
      child: _LessonNode(
        index: index,
        lesson: lesson,
        state: state,
        onTap: () {
          if (!state.unlocked) {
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
          ).merge(LessonBrowseContext(chapterId: widget.chapterId));
          context.push(lessonPath(lesson.id, browse));
        },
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
              width: LessonsScreen._glowBox,
              height: LessonsScreen._glowBox,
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
                  width: LessonsScreen._nodeSize,
                  height: LessonsScreen._nodeSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: gradient,
                    border: Border.all(
                      color: state.active
                          ? Colors.white.withValues(alpha: 0.75)
                          : state.completed
                              ? AppColors.cardGoldStart.withValues(alpha: 0.55)
                              : Colors.white.withValues(alpha: 0.16),
                      width: state.active || state.completed ? 3 : 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: glow.withValues(
                          alpha: state.active
                              ? 0.55
                              : (state.unlocked ? 0.4 : 0.12),
                        ),
                        blurRadius: state.active ? 26 : 16,
                        offset: const Offset(0, 8),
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
                                .withValues(alpha: 0.8),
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
        const SizedBox(height: 6),
        _Stars(stars: state.completed ? state.stars : 0),
        const SizedBox(height: 6),
        SizedBox(
          width: 176,
          child: Text(
            lesson.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              height: 1.2,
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
          '${lesson.estimatedMinutes} min',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.darkTextSecondary.withValues(alpha: 0.9),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (state.active) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.cardGoldStart.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(
                color: AppColors.cardGoldStart.withValues(alpha: 0.4),
              ),
            ),
            child: const Text(
              'UP NEXT',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w800,
                color: AppColors.cardGoldStart,
              ),
            ),
          ),
        ],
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
            size: 16,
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
