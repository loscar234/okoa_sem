import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../planning/domain/entities/planning_deadline_config.dart';

/// Riverpod state controller providing the fixed 7:00 AM daily planning deadline.
class DeadlineSettingsController
    extends AsyncNotifier<PlanningDeadlineConfig?> {
  @override
  Future<PlanningDeadlineConfig?> build() async {
    // 7:00 AM is the absolute default and only threshold.
    final localTz = _resolveLocalTimezone();
    return PlanningDeadlineConfig(
      time: const TimeOfDay(hour: 7, minute: 0),
      timezonePolicy: localTz,
    );
  }

  String _resolveLocalTimezone() {
    final now = DateTime.now();
    final name = now.timeZoneName.trim();
    return name.isNotEmpty ? name : 'local';
  }
}

/// Provider exposing the reactive [DeadlineSettingsController].
final deadlineSettingsControllerProvider =
    AsyncNotifierProvider<DeadlineSettingsController, PlanningDeadlineConfig?>(
      DeadlineSettingsController.new,
    );
