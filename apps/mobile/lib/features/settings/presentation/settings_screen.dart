import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';

/// Centralized settings and preferences screen for appearance, daily planning,
/// permissions, account management, and developer diagnostics.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      key: const Key('settings_screen'),
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Settings')),
      body: const SafeArea(
        child: Center(
          child: Text(
            'Settings',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
