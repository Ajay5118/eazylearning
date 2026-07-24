import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/models/subject.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/grade_band.dart';
import '../../widgets/common/icon_map.dart';
import '../../widgets/common/tap_scale.dart';
import '../../widgets/common/staggered_item.dart';
import '../../widgets/common/shimmer_loading.dart';

/// Subjects tab: choose a subject. Lesson counts respect the selected grade
/// band (set in Profile).
class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final band = ref.watch(settingsProvider).gradeBand;
    final isLocal = ref.watch(isLocalContentProvider);

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: SafeArea(
        child: catalog.when(
          loading: () => const ShimmerCardList(count: 3, cardHeight: 100),
          error: (e, _) => const AppErrorState(message: 'Could not load content'),
          data: (subjects) {
            if (subjects.isEmpty) {
              return const AppEmptyState(
                message: 'No subjects available yet',
                icon: Icons.school_rounded,
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: subjects.length + 2,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16, top: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isLocal ? 'Testing' : 'Subjects',
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                        ),
                        if (isLocal)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.cardGoldStart.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.cardGoldStart.withValues(alpha: 0.25),
                              ),
                            ),
                            child: const Text(
                              'Local',
                              style: TextStyle(
                                color: AppColors.cardGoldStart,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          )
                        else
                          _BandChip(band: band),
                      ],
                    ),
                  );
                }
                if (i > subjects.length) return const SizedBox(height: 20);
                final s = subjects[i - 1];
                return StaggeredItem(
                  index: i - 1,
                  child: _SubjectCard(
                    subject: s,
                    lessonsInBand: _countInBand(s, band),
                    onTap: () => context.push('/subject/${s.id}'),
                    showModuleCount: isLocal,
                  ),
                );
              },
            );
          },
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
      child: TapScale(
        onTap: onTap,
        child: Container(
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
              const Gap(16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AutoSizeText(
                      subject.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      minFontSize: 14,
                    ),
                    const Gap(4),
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
    );
  }
}

