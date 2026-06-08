import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../app/theme.dart';
import '../../core/models/subject.dart';
import '../../core/providers/providers.dart';

/// Home tab: daily streak + score at the top, and a "Continue" section that
/// jumps the student straight back into any paused lesson.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(progressRefreshProvider); // rebuild after lessons change progress
    final progress = ref.watch(progressServiceProvider);
    final catalog = ref.watch(catalogProvider);

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: SafeArea(
        child: catalog.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load content:\n$e')),
        data: (subjects) {
          final titles = _lessonTitles(subjects);
          final inProgress = progress
              .inProgressLessonIds()
              .where(titles.containsKey)
              .toList();

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 8),
              Text('Hey there 👋',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 15)),
              const SizedBox(height: 2),
              const Text('Ready to learn?',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 18),
              _StatsRow(
                streak: progress.streak,
                stars: progress.totalStars,
                completed: progress.lessonsCompleted,
              ),
              const SizedBox(height: 26),
              Text('Continue learning',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.85))),
              const SizedBox(height: 10),
              if (inProgress.isEmpty)
                _EmptyContinue(onBrowse: () => context.go('/subjects'))
              else
                for (final id in inProgress)
                  _ContinueCard(
                    title: titles[id]!,
                    progressPct:
                        (progress.getLessonProgress(id).score).clamp(0, 100),
                    onTap: () => context.push('/lesson/$id'),
                  ),
            ],
          );
          },
        ),
      ),
    );
  }

  Map<String, String> _lessonTitles(List<Subject> subjects) {
    final map = <String, String>{};
    for (final s in subjects) {
      for (final m in s.modules) {
        for (final c in m.chapters) {
          for (final l in c.lessons) {
            map[l.id] = l.title;
          }
        }
      }
    }
    return map;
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
            child: _StatCard(
                icon: Icons.local_fire_department_rounded,
                color: const Color(0xFFFF6B6B),
                value: '$streak',
                label: streak == 1 ? 'day streak' : 'day streak')),
        const SizedBox(width: 12),
        Expanded(
            child: _StatCard(
                icon: Icons.star_rounded,
                color: const Color(0xFFFFD166),
                value: '$stars',
                label: 'stars')),
        const SizedBox(width: 12),
        Expanded(
            child: _StatCard(
                icon: Icons.check_circle_rounded,
                color: AppTheme.accent,
                value: '$completed',
                label: 'done')),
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
          const SizedBox(height: 6),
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

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.title,
    required this.progressPct,
    required this.onTap,
  });
  final String title;
  final num progressPct;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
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
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (progressPct / 100).clamp(0, 1).toDouble(),
                        minHeight: 6,
                        backgroundColor: Colors.white.withValues(alpha: 0.1),
                        valueColor:
                            const AlwaysStoppedAnimation(AppTheme.accent),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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
              size: 40, color: Colors.white.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          const Text('No lessons in progress',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Pick a subject and start your first lesson.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
          const SizedBox(height: 14),
          FilledButton(onPressed: onBrowse, child: const Text('Browse subjects')),
        ],
      ),
    );
  }
}
