import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';

/// Screen displaying active focus session status, enforcement health,
/// and quick access to movement tracking sessions.
class FocusDashboardScreen extends ConsumerWidget {
  const FocusDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      key: const Key('focus_dashboard_screen'),
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Focus & Protection')),
      body: const SafeArea(
        child: Center(
          child: Text(
            'Focus Dashboard',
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
