import 'dart:math' as math;

import 'package:confetti/confetti.dart';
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
        loading: () =>
            const Center(child: ShimmerCardList(count: 3, cardHeight: 120)),
        error: (e, _) => AppErrorState(
          message: 'Failed to load lesson',
          onRetry: () => ref.invalidate(lessonProvider(lessonId)),
        ),
        data: (lesson) {
          if (lesson == null) {
            return const Center(child: Text('Lesson not found'));
          }
          return _LessonFeedView(lesson: lesson, browseContext: browseContext);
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
  late final ConfettiController _completionConfetti;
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
    _completionConfetti = ConfettiController(
      duration: const Duration(seconds: 5),
    );
    final progress = ref
        .read(progressServiceProvider)
        .getLessonProgress(_lesson.id);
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
      _lesson.stepApiIds.isNotEmpty && !_loadedSteps.contains(index);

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
    _completionConfetti.play();
    await Future.delayed(const Duration(milliseconds: 1800));
    if (!mounted) return;

    await _ensureStepLoaded(lastIndex);
    if (!mounted) return;

    String? nextId;
    if (widget.browseContext.chapterId != null) {
      final chapter = await ref.read(
        chapterProvider(widget.browseContext.chapterId!).future,
      );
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
    _completionConfetti.dispose();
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
              PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                // Navigation is button-driven (see _StepNavBar) — swipe/scroll
                // no longer moves between steps.
                physics: const NeverScrollableScrollPhysics(),
                itemCount: steps.length,
                onPageChanged: (index) {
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
                  final renderer = StepRenderer(
                    step: step,
                    index: index,
                    controller: _controller,
                    onAdvance: _advance,
                    browseContext: widget.browseContext,
                    isCurrent: index == _currentIndex,
                  );
                  return SizedBox.expand(
                    child: Container(
                      color: immersiveShort ? Colors.black : null,
                      decoration: immersiveShort
                          ? null
                          : BoxDecoration(
                              gradient: AppTheme.gradientFor(index),
                            ),
                      child: immersiveShort
                          ? renderer
                          : SafeArea(child: renderer),
                    ),
                  );
                },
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
              _StepNavBar(
                showPrevious: _currentIndex > 0,
                showNext: _currentIndex < steps.length - 1,
                unlocked: _currentIndex < _controller.frontier,
                onPrevious: _goToPreviousStep,
                onNext: _advance,
                minimal: isImmersiveShortStep(steps[_currentIndex]),
              ),
              if (_showLockedHint) const _LockedHint(),
              Align(
                alignment: Alignment.topCenter,
                child: ConfettiWidget(
                  confettiController: _completionConfetti,
                  blastDirectionality: BlastDirectionality.explosive,
                  shouldLoop: false,
                  numberOfParticles: 40,
                  gravity: 0.25,
                  maxBlastForce: 30,
                  minBlastForce: 10,
                  colors: const [
                    AppTheme.accent,
                    Color(0xFFFF6B6B),
                    Color(0xFFFFD166),
                    Colors.purpleAccent,
                    Colors.white,
                  ],
                ),
              ),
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

/// Bottom Previous/Next navigation — the only way to move between steps
/// now that swipe/scroll paging is disabled. "Next" stays tappable even
/// when the current step isn't finished yet, so tapping it gives feedback
/// (via [onNext]'s own locked-hint handling) instead of doing nothing.
class _StepNavBar extends StatelessWidget {
  const _StepNavBar({
    required this.showPrevious,
    required this.showNext,
    required this.unlocked,
    required this.onPrevious,
    required this.onNext,
    this.minimal = false,
  });

  final bool showPrevious;
  final bool showNext;
  final bool unlocked;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final bool minimal;

  @override
  Widget build(BuildContext context) {
    if (!showPrevious && !showNext) return const SizedBox.shrink();

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, minimal ? 12 : 20),
          child: Row(
            children: [
              if (showPrevious)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onPrevious,
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Previous'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: Colors.black.withValues(alpha: 0.25),
                    ),
                  ),
                ),
              if (showPrevious && showNext) const SizedBox(width: 12),
              if (showNext)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onNext,
                    icon: Icon(
                      unlocked
                          ? Icons.arrow_forward_rounded
                          : Icons.lock_outline_rounded,
                      size: 18,
                    ),
                    label: const Text('Next'),
                    style: FilledButton.styleFrom(
                      backgroundColor: unlocked
                          ? AppTheme.accent
                          : Colors.white.withValues(alpha: 0.12),
                      foregroundColor: unlocked ? Colors.black : Colors.white70,
                      padding: const EdgeInsets.symmetric(vertical: 14),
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

class _LockedHint extends StatelessWidget {
  const _LockedHint();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 130,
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
