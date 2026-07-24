import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/config/app_config.dart';
import '../../core/providers/providers.dart';

/// Animated splash screen shown on app start.
/// Video can be added later by replacing the center icon area.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut);
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();

    // Pre-load content then navigate based on auth.
    Future.delayed(const Duration(milliseconds: 1800), () async {
      final auth = ref.read(authServiceProvider);
      if (auth.isLoggedIn && auth.hasProfile) {
        try {
          await ref.read(catalogProvider.future);
        } catch (_) {
          // Catalog loads again on the Subjects tab.
        }
      } else if (!AppConfig.useRemoteApi) {
        try {
          await ref.read(catalogProvider.future);
        } catch (_) {}
      }
      if (!mounted || _navigated) return;
      _navigated = true;

      if (auth.isLoggedIn && auth.hasProfile) {
        await auth.syncGradeToProgress();
        await auth.syncServerProgress();
        if (AppConfig.useRemoteApi) {
          await ref.read(remoteProgressSyncProvider).flushPendingSteps();
        }
        ref.read(settingsProvider.notifier).refreshFromStorage();
        context.go('/home');
      } else if (auth.isLoggedIn) {
        context.go('/signup');
      } else {
        context.go('/login');
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.backgroundGradient,
        ),
        child: Stack(
          children: [
            // Pink glow.
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                height: h * 0.5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      AppColors.bgPinkOverlay.withValues(alpha: 0.2),
                    ],
                  ),
                ),
              ),
            ),

            // Logo & name.
            Center(
              child: ScaleTransition(
                scale: _scale,
                child: FadeTransition(
                  opacity: _fade,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // App icon.
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.buttonPurpleStart
                                  .withValues(alpha: 0.5),
                              blurRadius: 32,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.asset(
                            'assets/img/icon.png',
                            width: 88,
                            height: 88,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'EazyConcepts',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Learn smarter, not harder',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Loading indicator.
            const Positioned(
              bottom: 60,
              left: 0,
              right: 0,
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: Colors.white38,
                    strokeWidth: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

