import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/theme.dart';
import '../services/auth_service.dart';

/// App shell with Material 3 NavigationBar.
/// Wraps the main tab screens (Dashboard, Members, Donors, Projects, News).
/// Upgraded from BottomNavigationBar to NavigationBar with active indicator pill,
/// filled/outlined icon states, and top border.
class AppShell extends ConsumerStatefulWidget {
  final Widget child;

  const AppShell({super.key, required this.child});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _currentIndex = 0;

  static const _tabs = [
    '/dashboard',
    '/members',
    '/donors',
    '/projects',
    '/news',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateIndex();
  }

  void _updateIndex() {
    final location = GoRouterState.of(context).matchedLocation;
    final index = _tabs.indexWhere((tab) => location.startsWith(tab));
    if (index != -1 && index != _currentIndex) {
      setState(() => _currentIndex = index);
    }
  }

  void _onTabTapped(int index) {
    if (index != _currentIndex) {
      setState(() => _currentIndex = index);
      context.go(_tabs[index]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdminAsync = ref.watch(isAdminProvider);

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppTheme.dynamicCardColor(context),
          border: Border(
            top: BorderSide(
              color: AppTheme.dynamicBorder(context),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          child: isAdminAsync.when(
            data: (isAdmin) => _buildNavigationBar(isAdmin),
            loading: () => _buildNavigationBar(false),
            error: (_, __) => _buildNavigationBar(false),
          ),
        ),
      ),
    );
  }

  /// Material 3 NavigationBar with indicator pill, filled/outlined icon toggle.
  Widget _buildNavigationBar(bool isAdmin) {
    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard),
        label: 'Dashboard',
      ),
      const NavigationDestination(
        icon: Icon(Icons.people_outline),
        selectedIcon: Icon(Icons.people),
        label: 'Members',
      ),
      const NavigationDestination(
        icon: Icon(Icons.volunteer_activism_outlined),
        selectedIcon: Icon(Icons.volunteer_activism),
        label: 'Donors',
      ),
      const NavigationDestination(
        icon: Icon(Icons.folder_outlined),
        selectedIcon: Icon(Icons.folder),
        label: 'Projects',
      ),
      const NavigationDestination(
        icon: Icon(Icons.newspaper_outlined),
        selectedIcon: Icon(Icons.newspaper),
        label: 'News',
      ),
    ];

    return NavigationBar(
      selectedIndex: _currentIndex.clamp(0, destinations.length - 1),
      onDestinationSelected: _onTabTapped,
      destinations: destinations,
    );
  }
}
