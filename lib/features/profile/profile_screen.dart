import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/constants/grade_bands.dart';
import '../../core/models/user_profile.dart';
import '../../core/providers/providers.dart';
import '../../widgets/common/staggered_item.dart';

/// Profile tab: account info, stats, sound/haptics, and logout.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(progressRefreshProvider);
    final settings = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final progress = ref.watch(progressServiceProvider);
    final profile = ref.watch(authServiceProvider).profile;

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Gap(8),
            const Text('Profile',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: 0.15, curve: Curves.easeOut),
            const Gap(18),

            if (profile != null) ...[
              _AccountCard(profile: profile),
              const Gap(22),
            ],

            Row(
              children: [
                Expanded(
                    child: StaggeredItem(
                      index: 0,
                      child: GestureDetector(
                        onTap: () => context.push('/streak'),
                        child: _Stat(
                            icon: Icons.local_fire_department_rounded,
                            color: AppColors.error,
                            value: '${progress.streak}',
                            label: 'Streak'),
                      ),
                    )),
                const Gap(12),
                Expanded(
                    child: StaggeredItem(
                      index: 1,
                      child: _Stat(
                        icon: Icons.star_rounded,
                        color: AppColors.starGold,
                        value: '${progress.totalStars}',
                        label: 'Stars'),
                    )),
                const Gap(12),
                Expanded(
                    child: StaggeredItem(
                      index: 2,
                      child: _Stat(
                        icon: Icons.check_circle_rounded,
                        color: AppColors.success,
                        value: '${progress.lessonsCompleted}',
                        label: 'Lessons'),
                    )),
              ],
            ),
            const Gap(12),
            _Stat(
              icon: Icons.toll_rounded,
              color: AppColors.cardGoldStart,
              value: '${progress.streakBonusPoints}',
              label: 'Streak bonus points',
            ),
            const Gap(26),

            _SectionTitle('Feedback'),
            const Gap(8),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    value: settings.soundEnabled,
                    onChanged: ctrl.toggleSound,
                    title: const Text('Sound'),
                    secondary: const Icon(Icons.volume_up_rounded),
                    activeThumbColor: AppColors.cardGoldStart,
                  ),
                  Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                  SwitchListTile(
                    value: settings.hapticEnabled,
                    onChanged: ctrl.toggleHaptic,
                    title: const Text('Haptics'),
                    secondary: const Icon(Icons.vibration_rounded),
                    activeThumbColor: AppColors.cardGoldStart,
                  ),
                ],
              ),
            ),
            const Gap(28),

            _SectionTitle('Data'),
            const Gap(8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.restart_alt_rounded,
                    color: AppColors.error),
                title: const Text('Reset all progress'),
                subtitle: const Text('Clears stars, streak and lesson progress'),
                onTap: () => _confirmReset(context, ref),
              ),
            ),
            const Gap(12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.logout_rounded, color: AppColors.error),
                title: const Text('Log out'),
                subtitle: const Text('Sign out of this device'),
                onTap: () => _logout(context, ref),
              ),
            ),
            const Gap(20),
            Center(
              child: Text('Phase 1 · offline',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.3))),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset all progress?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reset')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(progressServiceProvider).resetAll();
      ref.read(progressRefreshProvider.notifier).state++;
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    await ref.read(authControllerProvider.notifier).logout();
    if (context.mounted) context.go('/login');
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardGoldStart.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            profile.name,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.lightTextPrimary,
            ),
          ),
          const Gap(6),
          Text(
            profile.email,
            style: TextStyle(
              color: AppColors.lightTextPrimary.withValues(alpha: 0.85),
            ),
          ),
          const Gap(4),
          Text(
            profile.schoolName,
            style: TextStyle(
              color: AppColors.lightTextPrimary.withValues(alpha: 0.85),
              fontWeight: FontWeight.w600,
            ),
          ),
          const Gap(4),
          Text(
            GradeBands.label(profile.gradeBand),
            style: TextStyle(
              color: AppColors.lightTextPrimary.withValues(alpha: 0.72),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Gap(4),
          Text(
            '+${profile.phone}',
            style: TextStyle(
              color: AppColors.lightTextPrimary.withValues(alpha: 0.72),
              fontSize: 13,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 100.ms, duration: 450.ms).slideY(begin: 0.1, curve: Curves.easeOut);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700));
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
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
