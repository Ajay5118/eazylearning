import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/lesson.dart';
import '../../core/providers/providers.dart';
import '../../widgets/steps/video_step.dart';
import 'step_renderer.dart';
import 'unlock_controller.dart';

/// Entry point: loads the lesson, then hands off to the scroll-driven view.
class LessonFeedScreen extends ConsumerWidget {
  const LessonFeedScreen({super.key, required this.lessonId});

  final String lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(lessonProvider(lessonId));
    return Scaffold(
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load lesson:\n$e')),
        data: (lesson) {
          if (lesson == null) {
            return const Center(child: Text('Lesson not found'));
          }
          return _LessonFeedView(lesson: lesson);
        },
      ),
    );
  }
}

class _LessonFeedView extends ConsumerStatefulWidget {
  const _LessonFeedView({required this.lesson});

  final Lesson lesson;

  @override
  ConsumerState<_LessonFeedView> createState() => _LessonFeedViewState();
}

class _LessonFeedViewState extends ConsumerState<_LessonFeedView> {
  late final UnlockController _controller;
  late final PageController _pageController;
  int _currentIndex = 0;
  bool _showLockedHint = false;

  @override
  void initState() {
    super.initState();
    _controller = UnlockController(
      lesson: widget.lesson,
      progress: ref.read(progressServiceProvider),
      audio: ref.read(audioServiceProvider),
      haptic: ref.read(hapticServiceProvider),
    );
    _pageController = PageController();
    // Refresh progress-dependent tab screens whenever progress changes.
    _controller.addListener(_bumpProgress);
    // Reveal the first step after first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.onStepRevealed(0);
    });
  }

  void _bumpProgress() {
    Future.microtask(() {
      if (mounted) ref.read(progressRefreshProvider.notifier).state++;
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_bumpProgress);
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
    _pageController.animateToPage(
      target,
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
    final steps = widget.lesson.steps;
    return AnimatedBuilder(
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
                  _controller.onStepRevealed(index);
                },
                itemBuilder: (context, index) {
                  final step = steps[index];
                  final immersiveShort = isImmersiveShortStep(step);
                  return Container(
                    color: immersiveShort ? Colors.black : null,
                    decoration: immersiveShort
                        ? null
                        : BoxDecoration(
                            gradient: AppTheme.gradientFor(index),
                          ),
                    child: immersiveShort
                        ? StepRenderer(
                            step: step,
                            index: index,
                            controller: _controller,
                            onAdvance: _advance,
                          )
                        : SafeArea(
                            child: StepRenderer(
                              step: step,
                              index: index,
                              controller: _controller,
                              onAdvance: _advance,
                            ),
                          ),
                  );
                },
              ),
            ),
            _TopBar(
              lesson: widget.lesson,
              currentIndex: _currentIndex,
              total: steps.length,
              onClose: () => context.pop(),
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
    );
  }
}

/// Top progress bar + close button, overlaid on the feed.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.lesson,
    required this.currentIndex,
    required this.total,
    required this.onClose,
    this.minimal = false,
  });

  final Lesson lesson;
  final int currentIndex;
  final int total;
  final VoidCallback onClose;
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
                  final done = i <= currentIndex;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: done
                            ? AppTheme.accent
                            : Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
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
