import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/providers.dart';
import 'chapters_screen.dart';
import 'modules_screen.dart';

/// Routes to [ModulesScreen] (local JSON) or [ChaptersScreen] (API).
class SubjectDetailScreen extends ConsumerWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});

  final String subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isLocalContentProvider)) {
      return ModulesScreen(subjectId: subjectId);
    }
    return ChaptersScreen(subjectId: subjectId);
  }
}
