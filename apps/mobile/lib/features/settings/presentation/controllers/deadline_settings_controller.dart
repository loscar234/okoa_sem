import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../../planning/domain/entities/planning_deadline_config.dart';

/// Riverpod state controller for managing and persisting the daily planning deadline.
class DeadlineSettingsController
    extends AsyncNotifier<PlanningDeadlineConfig?> {
  @override
  Future<PlanningDeadlineConfig?> build() async {
    final prefs = ref.watch(preferencesRepositoryProvider);
    final saved = await prefs.getDailyPlanningDeadline();
    if (saved != null) {
      return saved;
    }

    // Default sensible fallback: 21:00 (9:00 PM) in local device timezone
    final localTz = _resolveLocalTimezone();
    return PlanningDeadlineConfig(
      time: const TimeOfDay(hour: 21, minute: 0),
      timezonePolicy: localTz,
    );
  }

  String _resolveLocalTimezone() {
    final now = DateTime.now();
    final name = now.timeZoneName.trim();
    return name.isNotEmpty ? name : 'local';
  }

  /// Updates the daily planning deadline to [time], preserving or updating the local timezone.
  Future<void> updateDeadline(TimeOfDay time) async {
    final currentTz = state.value?.timezonePolicy ?? _resolveLocalTimezone();
    final newConfig = PlanningDeadlineConfig(
      time: time,
      timezonePolicy: currentTz,
    );

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final prefs = ref.read(preferencesRepositoryProvider);
      await prefs.setDailyPlanningDeadline(newConfig);
      return newConfig;
    });
  }
}

/// Provider exposing the reactive [DeadlineSettingsController].
final deadlineSettingsControllerProvider =
    AsyncNotifierProvider<DeadlineSettingsController, PlanningDeadlineConfig?>(
      DeadlineSettingsController.new,
    );
