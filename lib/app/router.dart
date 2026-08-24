import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config.dart';
import '../core/providers/providers.dart';
import '../core/utils/browse_navigation.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/browse/chapters_screen.dart';
import '../features/browse/lessons_screen.dart';
import '../features/browse/subject_detail_screen.dart';
import '../features/browse/subjects_screen.dart';
import '../features/home/home_screen.dart';
import '../features/lesson_feed/lesson_feed_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/shell/main_scaffold.dart';
import '../features/splash/splash_screen.dart';
import '../features/streak/streak_screen.dart';

final _rootKey = GlobalKey<NavigatorState>();
final _shellKey = GlobalKey<NavigatorState>();

/// Rebuilds [GoRouter] when auth session changes.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(this._ref) {
    _ref.listen(authControllerProvider, (_, __) => notifyListeners());
  }

  final Ref _ref;
}

String? _authRedirect(GoRouterState state, AuthControllerState auth) {
  final path = state.matchedLocation;

  if (path == '/splash') return null;

  final isAuthRoute = path == '/login' || path == '/signup';

  if (!auth.isLoggedIn) {
    if (path == '/login' || path == '/signup') return null;
    return '/login';
  }

  if (!auth.hasProfile && !AppConfig.useRemoteApi) {
    return path == '/signup' ? null : '/signup';
  }

  if (isAuthRoute) return '/home';

  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      return _authRedirect(state, auth);
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignupScreen(),
      ),

      // Bottom-tab shell: Home / Subjects / Profile.
      ShellRoute(
        navigatorKey: _shellKey,
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/subjects',
            builder: (context, state) => const SubjectsScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),

      // Drill-down browse screens (full screen, pushed above the shell).
      GoRoute(
        path: '/subject/:subjectId',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => SubjectDetailScreen(
          subjectId: state.pathParameters['subjectId']!,
        ),
      ),
      GoRoute(
        path: '/module/:moduleId',
        parentNavigatorKey: _rootKey,
        builder: (context, state) =>
            ChaptersScreen(moduleId: state.pathParameters['moduleId']!),
      ),
      GoRoute(
        path: '/chapter/:chapterId',
        parentNavigatorKey: _rootKey,
        builder: (context, state) =>
            LessonsScreen(chapterId: state.pathParameters['chapterId']!),
      ),

      GoRoute(
        path: '/streak',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const StreakScreen(),
      ),

      // The immersive lesson player.
      GoRoute(
        path: '/lesson/:lessonId',
        parentNavigatorKey: _rootKey,
        builder: (context, state) {
          final q = state.uri.queryParameters;
          return LessonFeedScreen(
            lessonId: state.pathParameters['lessonId']!,
            browseContext: LessonBrowseContext.fromQuery(q),
          );
        },
      ),
    ],
  );
});
