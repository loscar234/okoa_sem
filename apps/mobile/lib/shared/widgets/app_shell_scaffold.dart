import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';

/// Primary bottom navigation shell scaffold for OKOA SEM, wrapping the
/// 5 primary top-level branches: Home, Tasks, Agenda, Focus, and Settings.
class AppShellScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const AppShellScaffold({super.key, required this.navigationShell});

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = theme.colorScheme.primary;

    return Scaffold(
      key: const Key('app_shell_scaffold'),
      backgroundColor: AppColors.background,
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AppColors.surface,
            indicatorColor: accentColor.withValues(alpha: 0.2),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return IconThemeData(color: accentColor, size: 24);
              }
              return const IconThemeData(
                color: AppColors.textSecondary,
                size: 24,
              );
            }),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return TextStyle(
                  color: accentColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                );
              }
              return const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.normal,
              );
            }),
          ),
          child: NavigationBar(
            key: const Key('bottom_nav_bar'),
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onDestinationSelected,
            backgroundColor: AppColors.surface,
            elevation: 0,
            height: 72,
            destinations: const [
              NavigationDestination(
                key: Key('nav_home'),
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home',
                tooltip: 'Home Dashboard',
              ),
              NavigationDestination(
                key: Key('nav_tasks'),
                icon: Icon(Icons.task_alt_outlined),
                selectedIcon: Icon(Icons.task_alt),
                label: 'Tasks',
                tooltip: 'Manage Tasks',
              ),
              NavigationDestination(
                key: Key('nav_agenda'),
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: 'Agenda',
                tooltip: 'Upcoming Agenda',
              ),
              NavigationDestination(
                key: Key('nav_focus'),
                icon: Icon(Icons.center_focus_strong_outlined),
                selectedIcon: Icon(Icons.center_focus_strong),
                label: 'Focus',
                tooltip: 'Focus & Protection',
              ),
              NavigationDestination(
                key: Key('nav_settings'),
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
                tooltip: 'Settings & Preferences',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
