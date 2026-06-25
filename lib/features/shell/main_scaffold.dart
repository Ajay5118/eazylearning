import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/models/content_source.dart';
import '../../core/providers/providers.dart';

/// Hosts primary tabs (Home / Subjects / Testing / Profile) with a bottom
/// navigation bar. Drill-down and lesson screens are pushed above this shell.
class MainScaffold extends ConsumerWidget {
  const MainScaffold({super.key, required this.child});

  final Widget child;

  static const _learnTabs = ['/home', '/subjects', '/profile'];

  List<String> get _tabs => AppConfig.useRemoteApi
      ? ['/home', '/subjects', '/testing', '/profile']
      : _learnTabs;

  int _indexFor(String location) {
    if (location.startsWith('/testing')) return 2;
    if (location.startsWith('/subjects')) return 1;
    if (location.startsWith('/profile')) return AppConfig.useRemoteApi ? 3 : 2;
    return 0;
  }

  bool _isShellRoute(String location) =>
      location == '/home' ||
      location == '/subjects' ||
      location == '/testing' ||
      location == '/profile';

  void _onTabSelected(WidgetRef ref, BuildContext context, int index) {
    final path = _tabs[index];
    if (AppConfig.useRemoteApi) {
      ref.read(contentSourceProvider.notifier).state =
          path == '/testing' ? ContentSource.local : ContentSource.api;
    }
    context.go(path);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.path;
    final index = _indexFor(location);

    if (AppConfig.useRemoteApi && _isShellRoute(location)) {
      final desired =
          location == '/testing' ? ContentSource.local : ContentSource.api;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ref.read(contentSourceProvider) != desired) {
          ref.read(contentSourceProvider.notifier).state = desired;
        }
      });
    }

    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      const NavigationDestination(
        icon: Icon(Icons.grid_view_outlined),
        selectedIcon: Icon(Icons.grid_view_rounded),
        label: 'Subjects',
      ),
      if (AppConfig.useRemoteApi)
        const NavigationDestination(
          icon: Icon(Icons.science_outlined),
          selectedIcon: Icon(Icons.science_rounded),
          label: 'Testing',
        ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded),
        label: 'Profile',
      ),
    ];

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => _onTabSelected(ref, context, i),
        destinations: destinations,
      ),
    );
  }
}
