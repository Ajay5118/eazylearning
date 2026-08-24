import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/config/app_config.dart';
import 'core/providers/providers.dart';
import 'core/services/audio_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/haptic_service.dart';
import 'core/services/progress_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  if (AppConfig.useRemoteApi) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  final progress = ProgressService();
  await progress.init();

  final auth = AuthService(progress);
  await auth.init();

  final audio = AudioService();
  await audio.init();
  audio.setEnabled(progress.soundEnabled);

  final haptic = HapticService();
  await haptic.init();
  haptic.setEnabled(progress.hapticEnabled);

  runApp(
    ProviderScope(
      overrides: [
        progressServiceProvider.overrideWithValue(progress),
        authServiceProvider.overrideWithValue(auth),
        audioServiceProvider.overrideWithValue(audio),
        hapticServiceProvider.overrideWithValue(haptic),
      ],
      child: const EazyLearningApp(),
    ),
  );
}

class EazyLearningApp extends ConsumerWidget {
  const EazyLearningApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'EazyConcepts',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: router,
    );
  }
}
