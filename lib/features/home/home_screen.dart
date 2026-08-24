import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/models/lesson.dart';
import '../../core/models/lesson_progress.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/browse_navigation.dart';
import '../../widgets/common/tap_scale.dart';

/// Home tab: personalized greeting, streak/goal, and a hero Continue card.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(progressRefreshProvider);
    final progress = ref.watch(progressServiceProvider);
    final profile = ref.watch(authServiceProvider).profile;
    final resumeIds = progress.inProgressLessonIds();
    final catalogAsync = ref.watch(catalogProvider);
    final firstName = _firstName(profile?.name);

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        firstName == null ? 'Welcome back' : 'Hey, $firstName',
                        style: TextStyle(
                          color: AppColors.darkTextSecondary.withValues(alpha: 0.95),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Gap(4),
                      Text(
                        resumeIds.isEmpty
                            ? 'Ready to start learning?'
                            : 'Pick up where you left off',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(12),
                GestureDetector(
                  onTap: () => context.push('/streak'),
                  child: _StreakBadge(streak: progress.streak),
                ),
              ],
            )
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: 0.12, curve: Curves.easeOut),
            const Gap(18),
            _DailyGoalCard(activeToday: progress.wasActiveToday)
                .animate()
                .fadeIn(delay: 100.ms, duration: 400.ms)
                .slideY(begin: 0.08, curve: Curves.easeOut),
            const Gap(28),
            _SectionHeader(
              title: resumeIds.isEmpty ? 'Start here' : 'Continue learning',
              actionLabel: 'Subjects',
              onAction: () => context.go('/subjects'),
            )
                .animate()
                .fadeIn(delay: 160.ms, duration: 400.ms),
            const Gap(12),
            catalogAsync.when(
              loading: () => const _HomeSkeleton(),
              error: (_, __) => _EmptyContinue(
                onBrowse: () => context.go('/subjects'),
              ),
              data: (subjects) {
                if (resumeIds.isNotEmpty) {
                  final heroId = resumeIds.first;
                  final rest = resumeIds.skip(1).take(3).toList();
                  final heroEntry = lessonCatalogEntry(subjects, heroId);
                  final heroLp = progress.getLessonProgress(heroId);

                  return Column(
                    children: [
                      _HeroContinueCard(
                        entry: heroEntry,
                        lessonId: heroId,
                        progress: heroLp,
                        onTap: () {
                          final ctx = heroEntry?.browse ??
                              browseContextForLesson(subjects, heroId);
                          context.push(lessonPath(heroId, ctx));
                        },
                      ),
                      if (rest.isNotEmpty) ...[
                        const Gap(16),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Also in progress',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkTextSecondary,
                            ),
                          ),
                        ),
                        const Gap(10),
                        for (final id in rest)
                          _SecondaryResumeCard(
                            entry: lessonCatalogEntry(subjects, id),
                            lessonId: id,
                            progress: progress.getLessonProgress(id),
                            onTap: () {
                              final ctx = lessonCatalogEntry(subjects, id)?.browse ??
                                  browseContextForLesson(subjects, id);
                              context.push(lessonPath(id, ctx));
                            },
                          ),
                      ],
                    ],
                  );
                }

                final recommended = recommendNextLesson(subjects, progress);
                if (recommended != null) {
                  return _HeroContinueCard(
                    entry: recommended,
                    lessonId: recommended.lesson.id,
                    progress: progress.getLessonProgress(recommended.lesson.id),
                    ctaLabel: 'Start lesson',
                    eyebrow: 'Recommended',
                    onTap: () => context.push(
                      lessonPath(recommended.lesson.id, recommended.browse),
                    ),
                  );
                }

                return _EmptyContinue(
                  onBrowse: () => context.go('/subjects'),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String? _firstName(String? name) {
    if (name == null) return null;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.split(RegExp(r'\s+')).first;
  }
}

class _StreakBadge extends StatelessWidget {
  const _StreakBadge({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFF6B6B).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: const Color(0xFFFF6B6B).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            color: Color(0xFFFF6B6B),
            size: 18,
          ),
          const Gap(4),
          Text(
            '$streak',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFFFF6B6B),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.cardGoldStart,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

class _DailyGoalCard extends StatelessWidget {
  const _DailyGoalCard({required this.activeToday});

  final bool activeToday;

  @override
  Widget build(BuildContext context) {
    final progress = activeToday ? 1.0 : 0.0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.buttonPurpleStart.withValues(alpha: 0.35),
            AppColors.buttonDeepVioletEnd.withValues(alpha: 0.55),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.cardGoldStart.withValues(alpha: 0.18),
              border: Border.all(
                color: AppColors.cardGoldStart.withValues(alpha: 0.45),
                width: 2,
              ),
            ),
            child: Icon(
              activeToday ? Icons.check_rounded : Icons.bolt_rounded,
              color: AppColors.cardGoldStart,
              size: 28,
            ),
          ),
          const Gap(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activeToday ? 'Daily goal complete' : 'Daily goal',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const Gap(2),
                Text(
                  activeToday
                      ? 'You practiced today — streak is safe'
                      : 'Open a lesson today to keep your streak',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                const Gap(10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    color: AppColors.cardGoldStart,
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

class _HeroContinueCard extends StatelessWidget {
  const _HeroContinueCard({
    required this.lessonId,
    required this.progress,
    required this.onTap,
    this.entry,
    this.ctaLabel = 'Continue',
    this.eyebrow = 'Continue',
  });

  final String lessonId;
  final LessonCatalogEntry? entry;
  final LessonProgress progress;
  final VoidCallback onTap;
  final String ctaLabel;
  final String eyebrow;

  @override
  Widget build(BuildContext context) {
    final lesson = entry?.lesson;
    final title = lesson?.title ?? 'Lesson';
    final subtitle = entry == null
        ? 'In progress'
        : '${entry!.subjectTitle} · ${entry!.chapterTitle}';
    final pct = _stepProgress(lesson, progress);
    final minutes = lesson?.estimatedMinutes;

    return TapScale(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: AppColors.buttonGradient,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: AppColors.buttonPurpleStart.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.cardGoldStart.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: AppColors.cardGoldStart.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    eyebrow.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w800,
                      color: AppColors.cardGoldStart,
                    ),
                  ),
                ),
                const Spacer(),
                if (minutes != null)
                  Text(
                    '$minutes min',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
              ],
            ),
            const Gap(14),
            Text(
              title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.2),
            ),
            const Gap(6),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.72),
              ),
            ),
            const Gap(16),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      color: AppColors.cardGoldStart,
                    ),
                  ),
                ),
                const Gap(12),
                Text(
                  '${(pct * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.cardGoldStart,
                  ),
                ),
              ],
            ),
            const Gap(16),
            Container(
              width: double.infinity,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.cardGoldStart,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    ctaLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.lightTextPrimary,
                      fontSize: 16,
                    ),
                  ),
                  const Gap(6),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 20,
                    color: AppColors.lightTextPrimary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecondaryResumeCard extends StatelessWidget {
  const _SecondaryResumeCard({
    required this.lessonId,
    required this.progress,
    required this.onTap,
    this.entry,
  });

  final String lessonId;
  final LessonCatalogEntry? entry;
  final LessonProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = entry?.lesson.title ?? 'Lesson';
    final meta = entry == null
        ? 'In progress'
        : '${entry!.subjectTitle} · ${entry!.chapterTitle}';
    final pct = _stepProgress(entry?.lesson, progress);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TapScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.darkSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.darkBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.buttonPurpleStart.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: AppColors.cardGoldStart,
                ),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const Gap(3),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.darkTextSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Gap(8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        color: AppColors.cardGoldStart,
                      ),
                    ),
                  ],
                ),
              ),
              const Gap(8),
              Text(
                '${(pct * 100).round()}%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkTextSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyContinue extends StatelessWidget {
  const _EmptyContinue({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.buttonPurpleStart.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.rocket_launch_rounded,
              color: AppColors.cardGoldStart,
              size: 28,
            ),
          ),
          const Gap(14),
          const Text(
            'No lessons in progress',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const Gap(6),
          Text(
            'Browse a subject and start your next lesson — your progress will show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: Colors.white.withValues(alpha: 0.62),
            ),
          ),
          const Gap(16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onBrowse,
              child: const Text('Browse subjects'),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 210,
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(24),
      ),
    );
  }
}

/// Prefer step-based progress for resume cards; fall back to quiz score.
double _stepProgress(Lesson? lesson, LessonProgress progress) {
  final total = lesson?.steps.length ?? 0;
  if (total > 0) {
    final done = progress.completedSteps.length.clamp(0, total);
    if (done > 0 || progress.started) {
      final reached = (progress.lastStepIndex + 1).clamp(1, total);
      final fromSteps = done / total;
      final fromIndex = reached / total;
      return (fromSteps > fromIndex ? fromSteps : fromIndex).clamp(0.0, 1.0);
    }
  }
  return (progress.score / 100).clamp(0.0, 1.0);
}
