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
  static const _adminTabs = [
    '/dashboard',
    '/members',
    '/donors',
    '/projects',
    '/news',
  ];

  static const _memberTabs = [
    '/dashboard',
    '/members',
    '/projects',
    '/news',
  ];

  List<String> _tabsFor(bool isAdmin) => isAdmin ? _adminTabs : _memberTabs;

  int _selectedIndexFor(String location, List<String> tabs) {
    final index = tabs.indexWhere((tab) => location.startsWith(tab));
    return index != -1 ? index : 0;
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
    final tabs = _tabsFor(isAdmin);
    final location = GoRouterState.of(context).matchedLocation;
    final selectedIndex = _selectedIndexFor(location, tabs);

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
      if (isAdmin)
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
      selectedIndex: selectedIndex,
      onDestinationSelected: (index) {
        if (index != selectedIndex) {
          context.go(tabs[index]);
        }
      },
      destinations: destinations,
    );
  }
}
