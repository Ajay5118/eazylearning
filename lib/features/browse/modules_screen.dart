import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/models/module.dart';
import '../../core/providers/providers.dart';
import '../../core/utils/grade_band.dart';
import '../../widgets/common/icon_map.dart';
import '../../widgets/common/tap_scale.dart';
import '../../widgets/common/staggered_item.dart';
import '../../widgets/common/shimmer_loading.dart';

/// Lists the modules of a subject (e.g. Geometry, Algebra), filtered to the
/// selected grade band.
class ModulesScreen extends ConsumerWidget {
  const ModulesScreen({super.key, required this.subjectId});

  final String subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(progressRefreshProvider);
    final gradeBand = ref.watch(settingsProvider.select((s) => s.gradeBand));
    final subjectAsync = ref.watch(subjectProvider(subjectId));

    return Scaffold(
      appBar: AppBar(
        title: subjectAsync.maybeWhen(
          data: (s) => Text(s.title),
          orElse: () => const Text('Modules'),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: subjectAsync.when(
          loading: () => const ShimmerCardList(count: 3, cardHeight: 128),
          error: (e, _) => const AppErrorState(message: 'Could not load modules'),
          data: (subject) {
            final modules = subject.modules
                .where((m) => m.chapters
                    .expand((c) => c.lessons)
                    .any((l) => gradeInBand(l.grade, gradeBand)))
                .toList();

            if (modules.isEmpty) {
              return const _EmptyBand();
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              itemCount: modules.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      'Choose a module',
                      style: TextStyle(
                        color: AppColors.darkTextSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }
                final m = modules[i - 1];
                return StaggeredItem(
                  index: i - 1,
                  child: _ModuleCard(
                    module: m,
                    lessonsInBand: m.chapters
                        .expand((c) => c.lessons)
                        .where((l) => gradeInBand(l.grade, gradeBand))
                        .length,
                    onTap: () => context.push('/module/${m.id}'),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.module,
    required this.lessonsInBand,
    required this.onTap,
  });
  final Module module;
  final int lessonsInBand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TapScale(
        onTap: onTap,
        child: Container(
          height: 128,
          decoration: BoxDecoration(
            gradient: AppColors.cardGradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.cardOrangeEnd.withValues(alpha: 0.32),
                blurRadius: 22,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: Icon(
                  iconForName(module.icon),
                  color: AppColors.lightTextPrimary,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      module.title,
                      style: const TextStyle(
                        color: AppColors.lightTextPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${module.chapters.length} chapters · '
                      '$lessonsInBand lessons'
                      '${module.gradeBand.isNotEmpty ? ' · Grades ${module.gradeBand}' : ''}',
                      style: TextStyle(
                        color: AppColors.lightTextPrimary
                            .withValues(alpha: 0.72),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.lightTextPrimary,
                size: 32,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyBand extends StatelessWidget {
  const _EmptyBand();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'No modules for your selected grade band yet.\n'
          'Try a different grade at sign-up.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.darkTextSecondary),
        ),
      ),
    );
  }
}
