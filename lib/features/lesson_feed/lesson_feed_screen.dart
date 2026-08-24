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
  bool _completionCelebrated = false;
  bool _openedAsCompleted = false;
  bool _showCompletionResults = false;
  bool _chapterJustCompleted = false;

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
    _maybeCelebrateMilestone();
    _maybeShowCompletionResults();
  }

  void _maybeCelebrateMilestone() {
    final update = _controller.consumeStreakUpdate();
    if (update?.milestoneReached == null || !mounted) return;
    ref.read(hapticServiceProvider).fire('success');
    ref.read(audioServiceProvider).play('streak');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFFF6B6B),
        content: Text(
          '🔥 ${update!.milestoneReached}-day streak! +${update.bonusPointsAwarded} pts',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Future<void> _maybeShowCompletionResults() async {
    if (_openedAsCompleted ||
        _completionCelebrated ||
        _lesson.steps.isEmpty) {
      return;
    }

    final lastIndex = _lesson.steps.length - 1;
    if (!_controller.isSatisfied(lastIndex)) return;
    if (!_controller.progress.completed) return;

    _completionCelebrated = true;
    // `chapterProvider`/`chaptersForSubjectProvider` are plain FutureProviders
    // — once resolved they're cached for the rest of the app session and
    // never refetched on their own. Without invalidating here, a chapter's
    // `serverCompleted`/`lessonsCompleted` snapshot (which the browse screens
    // trust over local state) stays stuck at whatever it was when first
    // opened, so the next chapter/lesson can appear locked forever even
    // after this lesson (and the whole chapter) is actually done.
    final chapterId = widget.browseContext.chapterId;
    if (chapterId != null && chapterId.isNotEmpty) {
      ref.invalidate(chapterProvider(chapterId));
    }
    final subjectId = widget.browseContext.subjectId;
    if (subjectId != null && subjectId.isNotEmpty) {
      ref.invalidate(chaptersForSubjectProvider(subjectId));
    }
    final chapterDone = await _isChapterFullyComplete();
    if (!mounted) return;

    _completionConfetti.play();
    ref.read(hapticServiceProvider).fire('long_rich');
    ref.read(audioServiceProvider).play(
          chapterDone ? 'chapter_complete' : 'lesson_complete',
        );

    // Land on the last step (usually summary) so takeaway is visible under
    // the results sheet, then present stars / points.
    if (_currentIndex != lastIndex) {
      await _ensureStepLoaded(lastIndex);
      if (!mounted) return;
      _goToStep(lastIndex);
    }

    if (!mounted) return;
    setState(() {
      _chapterJustCompleted = chapterDone;
      _showCompletionResults = true;
    });
  }

  /// True when every lesson in the current chapter is marked complete locally
  /// (including the lesson that just finished).
  Future<bool> _isChapterFullyComplete() async {
    final chapterId = widget.browseContext.chapterId;
    if (chapterId == null || chapterId.isEmpty) return false;

    final chapter = await ref.read(chapterProvider(chapterId).future);
    if (chapter == null || chapter.lessons.isEmpty) return false;

    final progress = ref.read(progressServiceProvider);
    return chapter.lessons.every(
      (lesson) => progress.getLessonProgress(lesson.id).completed,
    );
  }

  void _finishToLessons() => _exitLesson();

  void _exitLesson() {
    _controller.onStepLeft(_currentIndex);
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
    _controller.onStepLeft(_currentIndex);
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
        if (!didPop) _exitLesson();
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
                onClose: _exitLesson,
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
              if (_showCompletionResults)
                _LessonResultsOverlay(
                  lessonTitle: _lesson.title,
                  stars: _controller.progress.stars,
                  score: _controller.progress.score,
                  chapterComplete: _chapterJustCompleted,
                  continueLabel: widget.browseContext.chapterId != null
                      ? 'Back to lessons'
                      : 'Back to home',
                  onContinue: _finishToLessons,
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
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: visited
                                ? AppTheme.accent
                                : unlocked
                                ? Colors.white.withValues(alpha: 0.45)
                                : Colors.white.withValues(alpha: 0.25),
                            border: i == currentIndex
                                ? Border.all(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    width: 2,
                                  )
                                : null,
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

/// Full-screen celebration after finishing a lesson — stars + mastery, then
/// back to the lessons path (no auto-advance to the next lesson).
class _LessonResultsOverlay extends StatelessWidget {
  const _LessonResultsOverlay({
    required this.lessonTitle,
    required this.stars,
    required this.score,
    required this.chapterComplete,
    required this.continueLabel,
    required this.onContinue,
  });

  final String lessonTitle;
  final int stars;
  final double score;
  final bool chapterComplete;
  final String continueLabel;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.78),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  color: Color(0xFFFFD166),
                  size: 88,
                ),
                const SizedBox(height: 18),
                Text(
                  chapterComplete ? 'Chapter complete!' : 'Lesson complete!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  lessonTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(
                          i < stars
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: i < stars
                              ? const Color(0xFFFFD166)
                              : Colors.white24,
                          size: 44,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${score.round()}% mastery',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onContinue,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.accent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: Text(
                      continueLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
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
