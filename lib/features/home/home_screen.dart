import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:percent_indicator/percent_indicator.dart';

import '../../app/app_colors.dart';
import '../../app/theme.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/browse_navigation.dart';
import '../../widgets/common/tap_scale.dart';
import '../../widgets/common/staggered_item.dart';

/// Home tab: daily streak + score at the top, and a "Continue" section that
/// jumps the student straight back into any paused lesson.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(progressRefreshProvider);
    final progress = ref.watch(progressServiceProvider);
    final resumeIds = progress.inProgressLessonIds();
    final catalogAsync = ref.watch(catalogProvider);

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Gap(8),
            Text('Hey there 👋',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6), fontSize: 15))
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: 0.15, curve: Curves.easeOut),
            const Gap(2),
            const Text('Ready to learn?',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))
                .animate()
                .fadeIn(delay: 80.ms, duration: 400.ms)
                .slideY(begin: 0.15, curve: Curves.easeOut),
            const Gap(18),
            _StatsRow(
              streak: progress.streak,
              stars: progress.totalStars,
              completed: progress.lessonsCompleted,
            ),
            const Gap(26),
            Text('Continue learning',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.85)))
                .animate()
                .fadeIn(delay: 200.ms, duration: 400.ms),
            const Gap(10),
            if (resumeIds.isEmpty)
              _EmptyContinue(onBrowse: () => context.go('/subjects'))
            else
              for (final id in resumeIds)
                catalogAsync.maybeWhen(
                  data: (subjects) => _ResumeLessonCard(
                    lessonId: id,
                    progressPct:
                        progress.getLessonProgress(id).score.clamp(0, 100),
                    onTap: () {
                      final ctx = browseContextForLesson(subjects, id);
                      context.push(lessonPath(id, ctx));
                    },
                  ),
                  orElse: () => _ResumeLessonCard(
                    lessonId: id,
                    progressPct:
                        progress.getLessonProgress(id).score.clamp(0, 100),
                    onTap: () => context.push(lessonPath(id)),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow(
      {required this.streak, required this.stars, required this.completed});
  final int streak;
  final int stars;
  final int completed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
            child: StaggeredItem(
              index: 0,
              child: _StatCard(
                icon: Icons.local_fire_department_rounded,
                color: const Color(0xFFFF6B6B),
                value: '$streak',
                label: 'streak'),
            )),
        const Gap(12),
        Expanded(
            child: StaggeredItem(
              index: 1,
              child: _StatCard(
                icon: Icons.star_rounded,
                color: const Color(0xFFFFD166),
                value: '$stars',
                label: 'stars'),
            )),
        const Gap(12),
        Expanded(
            child: StaggeredItem(
              index: 2,
              child: _StatCard(
                icon: Icons.check_circle_rounded,
                color: AppTheme.accent,
                value: '$completed',
                label: 'done'),
            )),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF16161F),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 26),
          const Gap(6),
          Text(value,
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text(label,
              style: TextStyle(
                  fontSize: 12, color: Colors.white.withValues(alpha: 0.6))),
        ],
      ),
    );
  }
}

class _ResumeLessonCard extends ConsumerWidget {
  const _ResumeLessonCard({
    required this.lessonId,
    required this.progressPct,
    required this.onTap,
  });

  final String lessonId;
  final num progressPct;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessonAsync = ref.watch(lessonProvider(lessonId));
    final title = lessonAsync.maybeWhen(
      data: (lesson) => lesson?.title ?? 'Lesson $lessonId',
      orElse: () => 'Resume lesson',
    );

    return TapScale(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    color: AppTheme.accent, size: 28),
              ),
              const Gap(16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    const Gap(8),
                    LinearPercentIndicator(
                      percent: (progressPct / 100).clamp(0, 1).toDouble(),
                      lineHeight: 6,
                      animation: true,
                      animationDuration: 800,
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      progressColor: AppTheme.accent,
                      barRadius: const Radius.circular(4),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
              const Gap(8),
              const Icon(Icons.chevron_right_rounded),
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
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF16161F),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(Icons.rocket_launch_rounded,
              size: 48, color: Colors.white.withValues(alpha: 0.5)),
          const Gap(12),
          const Text('No lessons in progress',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const Gap(6),
          Text('Pick a subject and start your first lesson.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, color: Colors.white.withValues(alpha: 0.55))),
          const Gap(16),
          FilledButton(onPressed: onBrowse, child: const Text('Browse subjects')),
        ],
      ),
    );
  }
}
