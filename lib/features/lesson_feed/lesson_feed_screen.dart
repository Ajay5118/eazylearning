import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/lesson.dart';
import '../../core/models/lesson_step.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/browse_navigation.dart';
import '../../core/utils/lesson_navigation.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/steps/video_step.dart';
import '../../widgets/steps/step_scroll_handoff.dart';
import 'step_renderer.dart';
import 'unlock_controller.dart';

/// Entry point: loads the lesson, then hands off to the scroll-driven view.
class LessonFeedScreen extends ConsumerWidget {
  const LessonFeedScreen({
    super.key,
    required this.lessonId,
    this.browseContext = LessonBrowseContext.empty,
  });

  final String lessonId;
  final LessonBrowseContext browseContext;

  String? get chapterId => browseContext.chapterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(lessonProvider(lessonId));
    return Scaffold(
      body: async.when(
        loading: () => const Center(child: ShimmerCardList(count: 3, cardHeight: 120)),
        error: (e, _) => AppErrorState(message: 'Failed to load lesson', onRetry: () => ref.invalidate(lessonProvider(lessonId))),
        data: (lesson) {
          if (lesson == null) {
            return const Center(child: Text('Lesson not found'));
          }
          return _LessonFeedView(
            lesson: lesson,
            browseContext: browseContext,
          );
        },
      ),
    );
  }
}

class _LessonFeedView extends ConsumerStatefulWidget {
  const _LessonFeedView({required this.lesson, required this.browseContext});

  final Lesson lesson;
  final LessonBrowseContext browseContext;

  @override
  ConsumerState<_LessonFeedView> createState() => _LessonFeedViewState();
}

class _LessonFeedViewState extends ConsumerState<_LessonFeedView> {
  late Lesson _lesson;
  late final UnlockController _controller;
  late final PageController _pageController;
  int _currentIndex = 0;
  bool _showLockedHint = false;
  final Set<int> _loadingSteps = {};
  final Set<int> _loadedSteps = {};
  final Map<int, String> _stepLoadErrors = {};
  bool _completionNavigated = false;
  bool _openedAsCompleted = false;

  @override
  void initState() {
    super.initState();
    _lesson = widget.lesson;
    final progress = ref.read(progressServiceProvider).getLessonProgress(_lesson.id);
    _openedAsCompleted = progress.completed;
    _controller = UnlockController(
      lesson: _lesson,
      progress: ref.read(progressServiceProvider),
      audio: ref.read(audioServiceProvider),
      haptic: ref.read(hapticServiceProvider),
      remoteSync: ref.read(isLocalContentProvider)
          ? null
          : ref.read(remoteProgressSyncProvider),
    );
    final startIndex = lessonResumeIndex(
      lesson: _lesson,
      progress: progress,
      frontier: _controller.frontier,
    );
    _currentIndex = startIndex;
    _pageController = PageController(initialPage: startIndex);
    _controller.addListener(_onControllerUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prefetchAround(startIndex);
      _controller.onStepRevealed(startIndex);
    });
  }

  Future<void> _ensureStepLoaded(int index) async {
    if (index < 0 || index >= _lesson.steps.length) return;
    if (_loadedSteps.contains(index)) return;
    if (_loadingSteps.contains(index)) return;
    if (_lesson.stepApiIds.isEmpty) {
      _loadedSteps.add(index);
      return;
    }

    _loadingSteps.add(index);
    try {
      final stepNumber = _lesson.steps[index].stepNumber;
      final loaded = await loadStepContent(ref, _lesson, stepNumber);
      if (!mounted) return;
      final steps = List<LessonStep>.from(_lesson.steps);
      steps[index] = loaded;
      setState(() {
        _lesson = _lesson.copyWith(steps: steps);
        _loadedSteps.add(index);
        _stepLoadErrors.remove(index);
      });
      _controller.updateLesson(_lesson);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stepLoadErrors[index] = e.toString();
      });
    } finally {
      _loadingSteps.remove(index);
    }
  }

  Future<void> _retryStep(int index) async {
    _loadedSteps.remove(index);
    _stepLoadErrors.remove(index);
    await _ensureStepLoaded(index);
  }

  void _prefetchAround(int index) {
    _ensureStepLoaded(index);
    _ensureStepLoaded(index + 1);
    _ensureStepLoaded(index + 2);
  }

  bool _isStepLoading(int index) =>
      _lesson.stepApiIds.isNotEmpty &&
      !_loadedSteps.contains(index) &&
      _loadingSteps.contains(index);

  void _onControllerUpdate() {
    _bumpProgress();
    _maybeNavigateAfterComplete();
  }

  Future<void> _maybeNavigateAfterComplete() async {
    if (_openedAsCompleted || _completionNavigated || _lesson.steps.isEmpty) {
      return;
    }

    final lastIndex = _lesson.steps.length - 1;
    if (!_controller.isSatisfied(lastIndex)) return;
    if (!_controller.progress.completed) return;

    _completionNavigated = true;
    await Future.delayed(const Duration(milliseconds: 1800));
    if (!mounted) return;

    await _ensureStepLoaded(lastIndex);
    if (!mounted) return;

    String? nextId;
    if (widget.browseContext.chapterId != null) {
      final chapter = await ref
          .read(chapterProvider(widget.browseContext.chapterId!).future);
      if (chapter != null) {
        nextId = resolveNextLessonId(
          lesson: _lesson,
          chapterLessons: chapter.lessons,
        );
      }
    } else {
      for (final step in _lesson.steps) {
        if (step is SummaryStep && step.nextLessonId != null) {
          nextId = step.nextLessonId;
          break;
        }
      }
    }

    if (!mounted) return;

    if (nextId != null) {
      context.pushReplacement(lessonPath(nextId, widget.browseContext));
      return;
    }

    exitLesson(context, widget.browseContext);
  }

  void _bumpProgress() {
    Future.microtask(() {
      if (mounted) ref.read(progressRefreshProvider.notifier).state++;
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerUpdate);
    _controller.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _advance() {
    final target = math.min(_currentIndex + 1, _controller.frontier);
    if (target == _currentIndex) {
      _flashLockedHint();
      return;
    }
    _goToStep(target);
  }

  void _goToPreviousStep() {
    if (_currentIndex <= 0) return;
    _goToStep(_currentIndex - 1);
  }

  void _goToStep(int index) {
    if (index < 0 || index > _controller.frontier) return;
    if (index == _currentIndex) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _flashLockedHint() {
    ref.read(hapticServiceProvider).fire('single_hard');
    setState(() => _showLockedHint = true);
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _showLockedHint = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final steps = _lesson.steps;
    if (steps.isEmpty) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'This lesson has no steps yet.\nAsk your teacher to publish content.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
            ),
          ),
        ),
      );
    }
    return PopScope(
      canPop: GoRouter.of(context).canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) exitLesson(context, widget.browseContext);
      },
      child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                // If the student pushes past the unlocked frontier, nudge them.
                if (n is OverscrollNotification &&
                    n.overscroll > 0 &&
                    _currentIndex >= _controller.frontier &&
                    _currentIndex < steps.length - 1) {
                  _flashLockedHint();
                }
                return false;
              },
              child: PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                physics: _LockingScrollPhysics(
                  maxPage: () => _controller.frontier,
                  parent: const PageScrollPhysics(),
                ),
                itemCount: steps.length,
                onPageChanged: (index) {
                  // Backstop: never let the page rest beyond the frontier.
                  if (index > _controller.frontier) {
                    _pageController.animateToPage(
                      _controller.frontier,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                    _flashLockedHint();
                    return;
                  }
                  setState(() => _currentIndex = index);
                  _prefetchAround(index);
                  _controller.onStepRevealed(index);
                },
                itemBuilder: (context, index) {
                  final stepError = _stepLoadErrors[index];
                  if (stepError != null) {
                    return SizedBox.expand(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: AppTheme.gradientFor(index),
                        ),
                        child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Could not load this step',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                stepError,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: () => _retryStep(index),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                  }
                  if (_isStepLoading(index)) {
                    return SizedBox.expand(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: AppTheme.gradientFor(index),
                        ),
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                    );
                  }
                  final step = steps[index];
                  final immersiveShort = isImmersiveShortStep(step);
                  return SizedBox.expand(
                    child: Container(
                      color: immersiveShort ? Colors.black : null,
                      decoration: immersiveShort
                          ? null
                          : BoxDecoration(
                              gradient: AppTheme.gradientFor(index),
                            ),
                      child: immersiveShort
                        ? StepScrollHandoff(
                            onPreviousStep: index > 0 && index == _currentIndex
                                ? _goToPreviousStep
                                : null,
                            child: StepRenderer(
                              step: step,
                              index: index,
                              controller: _controller,
                              onAdvance: _advance,
                              browseContext: widget.browseContext,
                            ),
                          )
                        : SafeArea(
                            child: StepScrollHandoff(
                              onPreviousStep: index > 0 && index == _currentIndex
                                  ? _goToPreviousStep
                                  : null,
                              child: StepRenderer(
                                step: step,
                                index: index,
                                controller: _controller,
                                onAdvance: _advance,
                                browseContext: widget.browseContext,
                              ),
                            ),
                          ),
                    ),
                  );
                },
              ),
            ),
            _TopBar(
              lesson: _lesson,
              currentIndex: _currentIndex,
              frontier: _controller.frontier,
              total: steps.length,
              onClose: () => exitLesson(context, widget.browseContext),
              onJumpToStep: _goToStep,
              minimal: isImmersiveShortStep(steps[_currentIndex]),
            ),
            _ScrollAffordance(
              visible: _currentIndex < steps.length - 1,
              unlocked: _currentIndex < _controller.frontier,
              onTap: _advance,
              iconOnly: isImmersiveShortStep(steps[_currentIndex]),
            ),
            if (_showLockedHint) const _LockedHint(),
          ],
        );
      },
    ),
    );
  }
}

/// Top progress bar + close button, overlaid on the feed.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.lesson,
    required this.currentIndex,
    required this.frontier,
    required this.total,
    required this.onClose,
    required this.onJumpToStep,
    this.minimal = false,
  });

  final Lesson lesson;
  final int currentIndex;
  final int frontier;
  final int total;
  final VoidCallback onClose;
  final ValueChanged<int> onJumpToStep;
  final bool minimal;

  @override
  Widget build(BuildContext context) {
    if (minimal) {
      return Positioned(
        top: 0,
        left: 0,
        child: SafeArea(
          child: IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
            color: Colors.white,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: 0.35),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Row(
          children: [
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
              color: Colors.white,
            ),
            Expanded(
              child: Row(
                children: List.generate(total, (i) {
                  final visited = i <= currentIndex;
                  final unlocked = i <= frontier;
                  final canJump = unlocked && i != currentIndex;
                  return Expanded(
                    child: GestureDetector(
                      onTap: canJump ? () => onJumpToStep(i) : null,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 28,
                        alignment: Alignment.center,
                        child: Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: visited
                                ? AppTheme.accent
                                : unlocked
                                    ? Colors.white.withValues(alpha: 0.45)
                                    : Colors.white.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// The animated scroll-up hint (text hidden in immersive Short mode).
class _ScrollAffordance extends StatefulWidget {
  const _ScrollAffordance({
    required this.visible,
    required this.unlocked,
    required this.onTap,
    this.iconOnly = false,
  });

  final bool visible;
  final bool unlocked;
  final VoidCallback onTap;
  final bool iconOnly;

  @override
  State<_ScrollAffordance> createState() => _ScrollAffordanceState();
}

class _ScrollAffordanceState extends State<_ScrollAffordance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();
    if (widget.iconOnly && !widget.unlocked) return const SizedBox.shrink();
    return Positioned(
      bottom: 24,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !widget.unlocked,
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedOpacity(
            opacity: widget.unlocked ? 1 : 0.45,
            duration: const Duration(milliseconds: 250),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!widget.iconOnly) ...[
                  Text(
                    widget.unlocked ? 'Scroll up to continue' : 'Finish to unlock',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                AnimatedBuilder(
                  animation: _bob,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, -6 * _bob.value),
                    child: child,
                  ),
                  child: Icon(
                    widget.unlocked
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.lock_outline_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LockedHint extends StatelessWidget {
  const _LockedHint();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 96,
      left: 24,
      right: 24,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Text(
            'Complete this step to keep going',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

/// Blocks forward scrolling past the unlocked frontier while leaving
/// back-scroll and page snapping (via the parent) fully intact.
class _LockingScrollPhysics extends ScrollPhysics {
  const _LockingScrollPhysics({required this.maxPage, super.parent});

  final int Function() maxPage;

  @override
  _LockingScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _LockingScrollPhysics(
      maxPage: maxPage,
      parent: buildParent(ancestor),
    );
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final double maxAllowed = (maxPage() * position.viewportDimension)
        .clamp(0.0, position.maxScrollExtent)
        .toDouble();

    // Already at/over the frontier and trying to go further forward.
    if (value > position.pixels && position.pixels >= maxAllowed) {
      return value - position.pixels;
    }
    // Crossing the frontier edge mid-drag: clamp to it.
    if (value > maxAllowed && position.pixels < maxAllowed) {
      return value - maxAllowed;
    }
    return super.applyBoundaryConditions(position, value);
  }
}
