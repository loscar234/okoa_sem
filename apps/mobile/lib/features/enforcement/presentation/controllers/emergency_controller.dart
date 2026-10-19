import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../data/enforcement_audit_service.dart';
import '../../domain/entities/enforcement_audit_event.dart';
import '../../domain/entities/enforcement_health.dart';
import '../../domain/entities/override_session_entity.dart';
import '../../domain/services/override_policy_engine.dart';
import 'enforcement_controller.dart';
import 'enforcement_health_controller.dart';

/// Riverpod state controller for managing break-glass emergency access sessions.
///
/// Emergency access bypasses ordinary daily override quotas to ensure critical
/// communications (calls, emergency services, urgent transport, medical apps)
/// remain unconditionally reachable while logging zero-knowledge diagnostic events.
class EmergencyController extends AsyncNotifier<OverrideSessionEntity?> {
  @override
  Future<OverrideSessionEntity?> build() async {
    final overrideRepository = ref.read(overrideRepositoryProvider);
    final timeService = ref.read(timeServiceProvider);
    final now = timeService.now();

    final activeOverride = await overrideRepository.getActiveOverride(
      currentTime: now,
    );
    if (activeOverride != null && activeOverride.isEmergency) {
      return activeOverride;
    }
    return null;
  }

  /// Activates emergency access for the given duration (default 30 minutes).
  ///
  /// Bypasses the daily override quota (max 2/day), persists an emergency override record,
  /// logs an auditable diagnostic event without sensitive personal data, and refreshes
  /// the active enforcement policy to suspend native app blocking immediately.
  Future<OverrideSessionEntity> activateEmergencyAccess({
    String reason = 'Emergency Access',
    Duration duration = const Duration(
      minutes: OverridePolicyEngine.maxOverrideDurationMinutes,
    ),
  }) async {
    state = const AsyncValue.loading();

    try {
      final overrideRepository = ref.read(overrideRepositoryProvider);
      final timeService = ref.read(timeServiceProvider);
      final now = timeService.now();
      final dayKey = OverridePolicyEngine.formatCalendarDayKey(now);

      final enforcementNotifier = ref.read(
        enforcementControllerProvider.notifier,
      );
      var activeOccurrence = enforcementNotifier.currentActiveOccurrence;
      var activeTask = enforcementNotifier.currentActiveTask;

      if (activeOccurrence == null) {
        try {
          await ref.read(enforcementControllerProvider.future);
          activeOccurrence = enforcementNotifier.currentActiveOccurrence;
          activeTask = enforcementNotifier.currentActiveTask;
        } catch (_) {}
      }

      final session = await overrideRepository.createOverride(
        id: 'emergency_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
        localDayKey: dayKey,
        reason: reason,
        isEmergency: true,
        occurrenceId: activeOccurrence?.id,
        taskId: activeTask?.id,
        duration: duration,
        currentTime: now,
      );

      // Record zero-knowledge audit telemetry
      final health =
          ref.read(enforcementHealthControllerProvider).value ??
          EnforcementHealth.statusUnconfirmed;

      await ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent.emergencyActivated(
              id: 'audit_emergency_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
              timestamp: now.toUtc(),
              taskId: activeTask?.id,
              occurrenceId: activeOccurrence?.id,
              serviceOperational: health.isOperational,
            ),
          );

      // Re-evaluate enforcement to suspend native blocking
      await ref
          .read(enforcementControllerProvider.notifier)
          .refreshEnforcement();

      state = AsyncValue.data(session);
      return session;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  /// Manually ends the active emergency access session early.
  Future<void> endEmergencyAccess() async {
    final current = state.value;
    if (current == null) return;

    state = const AsyncValue.loading();
    try {
      final overrideRepository = ref.read(overrideRepositoryProvider);
      final timeService = ref.read(timeServiceProvider);
      final now = timeService.now();
      final health =
          ref.read(enforcementHealthControllerProvider).value ??
          EnforcementHealth.statusUnconfirmed;

      await overrideRepository.expireOverride(current.id);

      await ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent.emergencyEnded(
              id: 'audit_emergency_ended_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
              timestamp: now.toUtc(),
              taskId: current.taskId,
              occurrenceId: current.occurrenceId,
              serviceOperational: health.isOperational,
            ),
          );

      await ref
          .read(enforcementControllerProvider.notifier)
          .refreshEnforcement();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

/// Provider exposing the [EmergencyController].
final emergencyControllerProvider =
    AsyncNotifierProvider<EmergencyController, OverrideSessionEntity?>(
      EmergencyController.new,
    );
