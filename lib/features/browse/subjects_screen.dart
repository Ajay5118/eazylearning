import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/config/app_config.dart';
import '../../core/models/subject.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/grade_band.dart';
import '../../widgets/common/icon_map.dart';

/// Subjects tab: choose a subject. Lesson counts respect the selected grade
/// band (set in Profile).
class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final band = ref.watch(settingsProvider).gradeBand;

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: SafeArea(
        child: catalog.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Could not load content:\n$e')),
          data: (subjects) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Subjects',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  _BandChip(band: band),
                ],
              ),
              const SizedBox(height: 16),
              for (final s in subjects)
                _SubjectCard(
                  subject: s,
                  lessonsInBand: _countInBand(s, band),
                  onTap: () => context.push('/subject/${s.id}'),
                  showModuleCount: !AppConfig.useRemoteApi,
                ),
            ],
          ),
        ),
      ),
    );
  }

  int _countInBand(Subject s, String band) {
    final fromModules = s.modules
        .expand((m) => m.chapters)
        .expand((c) => c.lessons)
        .where((l) => gradeInBand(l.grade, band))
        .length;
    if (fromModules > 0) return fromModules;
    return s.chapterCount ?? 0;
  }
}

class _BandChip extends StatelessWidget {
  const _BandChip({required this.band});
  final String band;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.cardGoldStart.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardGoldStart.withValues(alpha: 0.25)),
      ),
      child: Text('Grades $band',
          style: const TextStyle(
              color: AppColors.cardGoldStart, fontWeight: FontWeight.w700)),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.subject,
    required this.lessonsInBand,
    required this.onTap,
    this.showModuleCount = true,
  });
  final Subject subject;
  final int lessonsInBand;
  final VoidCallback onTap;
  final bool showModuleCount;

  @override
  Widget build(BuildContext context) {
    final gradient = subject.id.toLowerCase().contains('physics')
        ? AppColors.physicsGradient
        : AppColors.mathGradient;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              boxShadow: [
                BoxShadow(
                  color: gradient.colors.first.withValues(alpha: 0.30),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Icon(
                      iconForName(subject.icon),
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          showModuleCount
                              ? '${subject.modules.length} modules · '
                                  '$lessonsInBand lessons in your grade'
                              : '${subject.chapterCount ?? lessonsInBand} chapters',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
