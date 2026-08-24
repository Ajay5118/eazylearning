import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';

import '../../app/app_colors.dart';
import '../../core/models/streak.dart';
import '../../core/providers/providers.dart';

/// Full streak detail: current/longest streak, this week's activity
/// calendar, and the milestone ladder with bonus points.
class StreakScreen extends ConsumerStatefulWidget {
  const StreakScreen({super.key});

  @override
  ConsumerState<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends ConsumerState<StreakScreen> {
  StreakSummary? _summary;
  StreakChange? _change;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final cached = ref.read(progressServiceProvider).cachedStreakSummary;
    if (cached != null) _summary = StreakSummary.fromJson(cached);
    _fetch();
  }

  Future<void> _fetch() async {
    final fresh = await ref.read(remoteProgressSyncProvider).fetchStreak();
    if (!mounted) return;
    setState(() {
      if (fresh != null) {
        _summary = fresh.$1;
        _change = fresh.$2.kind == StreakChangeKind.same ? null : fresh.$2;
      }
      _loading = false;
    });
    // mergeStreakSummary already wrote the fresh streak to local storage —
    // but Home/Profile stay alive in the tab shell rather than rebuilding on
    // every visit, so without this bump they'd keep showing whatever streak
    // they last had until some unrelated event (e.g. finishing a step)
    // happened to trigger a rebuild.
    if (fresh != null) ref.read(progressRefreshProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressServiceProvider);
    final summary = _summary;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Gap(4),
                  const Text('Streak',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ],
              ),
              const Gap(20),
              _StreakHero(
                key: ValueKey(_change),
                current: summary?.currentStreak ?? progress.streak,
                longest: summary?.longestStreak ?? progress.bestStreak,
                change: _change,
              ),
              const Gap(24),
              if (summary != null) ...[
                const _SectionLabel('This week'),
                const Gap(10),
                _WeekRow(days: summary.thisWeek),
                const Gap(24),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        icon: Icons.calendar_month_rounded,
                        label: 'Active days',
                        value: '${summary.totalActiveDays}',
                      ),
                    ),
                    const Gap(12),
                    Expanded(
                      child: _StatTile(
                        icon: Icons.toll_rounded,
                        label: 'Bonus points',
                        value: '${summary.streakBonusPoints}',
                      ),
                    ),
                  ],
                ),
                const Gap(24),
                if (summary.nextMilestone != null &&
                    summary.daysUntilNextMilestone != null) ...[
                  _NextMilestoneCard(
                    daysUntil: summary.daysUntilNextMilestone!,
                    milestoneDays: summary.nextMilestone!,
                    bonus: summary.nextMilestoneBonus ?? 0,
                  ),
                  const Gap(24),
                ],
                const _SectionLabel('Milestones'),
                const Gap(10),
                for (final m in summary.milestones)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MilestoneRow(milestone: m),
                  ),
              ] else if (_loading) ...[
                const Gap(40),
                const Center(child: CircularProgressIndicator()),
              ] else ...[
                const Gap(40),
                Center(
                  child: Text(
                    'Could not load streak details',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakHero extends StatelessWidget {
  const _StreakHero({
    super.key,
    required this.current,
    required this.longest,
    this.change,
  });

  final int current;
  final int longest;
  final StreakChange? change;

  bool get _isLoss => change?.kind == StreakChangeKind.loss;
  bool get _isGain => change?.kind == StreakChangeKind.gain;

  @override
  Widget build(BuildContext context) {
    final flameColor = _isLoss ? Colors.white38 : const Color(0xFFFF6B6B);

    Widget flame = Icon(
      Icons.local_fire_department_rounded,
      color: flameColor,
      size: 56,
    );
    if (_isGain) {
      flame = flame
          .animate()
          .scale(
            begin: const Offset(1, 1),
            end: const Offset(1.35, 1.35),
            duration: 280.ms,
            curve: Curves.easeOut,
          )
          .then()
          .scale(
            begin: const Offset(1.35, 1.35),
            end: const Offset(1, 1),
            duration: 320.ms,
            curve: Curves.bounceOut,
          );
    } else if (_isLoss) {
      flame = flame
          .animate()
          .shake(hz: 4, curve: Curves.easeInOut, duration: 400.ms)
          .fadeIn(duration: 100.ms);
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28),
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFFF6B6B).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFF6B6B).withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          flame,
          const Gap(8),
          Text(
            '$current',
            style: const TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.w900,
              color: Color(0xFFFF6B6B),
            ),
          ),
          Text(
            'day streak',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
          ),
          if (change != null) ...[
            const Gap(8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: (_isGain ? AppColors.success : AppColors.error)
                    .withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                _isGain
                    ? '+${change!.delta} day${change!.delta == 1 ? '' : 's'}!'
                    : 'Streak reset',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: _isGain ? AppColors.success : AppColors.error,
                ),
              ),
            )
                .animate()
                .fadeIn(delay: 200.ms, duration: 300.ms)
                .moveY(begin: 6, end: 0, curve: Curves.easeOut),
          ],
          const Gap(6),
          Text(
            'Longest: $longest days',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.days});

  final List<StreakDay> days;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final d in days)
          Column(
            children: [
              Text(
                d.day,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
              const Gap(6),
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: d.active
                      ? const Color(0xFFFF6B6B)
                      : Colors.white.withValues(alpha: 0.08),
                ),
                child: d.active
                    ? const Icon(Icons.local_fire_department_rounded,
                        color: Colors.white, size: 16)
                    : null,
              ),
            ],
          ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.cardGoldStart, size: 22),
          const Gap(6),
          Text(value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(label,
              style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.6))),
        ],
      ),
    );
  }
}

class _NextMilestoneCard extends StatelessWidget {
  const _NextMilestoneCard({
    required this.daysUntil,
    required this.milestoneDays,
    required this.bonus,
  });

  final int daysUntil;
  final int milestoneDays;
  final int bonus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardGoldStart.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardGoldStart.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.flag_rounded, color: AppColors.cardGoldStart),
          const Gap(12),
          Expanded(
            child: Text(
              '$daysUntil more day${daysUntil == 1 ? '' : 's'} to your $milestoneDays-day milestone (+$bonus pts)',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({required this.milestone});

  final StreakMilestone milestone;

  @override
  Widget build(BuildContext context) {
    final reached = milestone.reached;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: reached
            ? AppColors.cardGoldStart.withValues(alpha: 0.14)
            : AppColors.darkSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: reached
              ? AppColors.cardGoldStart.withValues(alpha: 0.35)
              : AppColors.darkBorder,
        ),
      ),
      child: Row(
        children: [
          Icon(
            reached ? Icons.emoji_events_rounded : Icons.emoji_events_outlined,
            color: reached ? AppColors.cardGoldStart : Colors.white38,
          ),
          const Gap(12),
          Expanded(
            child: Text(
              '${milestone.days}-day streak',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            '+${milestone.bonusPoints} pts',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: reached ? AppColors.cardGoldStart : Colors.white54,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700));
  }
}
