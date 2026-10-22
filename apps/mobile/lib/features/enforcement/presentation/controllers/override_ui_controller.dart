import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../data/enforcement_audit_service.dart';
import '../../domain/entities/enforcement_audit_event.dart';
import '../../domain/entities/enforcement_health.dart';
import '../../domain/entities/override_session_entity.dart';
import '../../domain/entities/override_status.dart';
import '../../domain/services/override_policy_engine.dart';
import 'enforcement_controller.dart';
import 'enforcement_health_controller.dart';

/// Immutable presentation state representing daily override allowances, active override session,
/// and availability status.
class OverrideUiState {
  final int remainingDailyAllowance;
  final int maxDailyAllowance;
  final OverrideSessionEntity? activeOverride;
  final OverrideStatus status;
  final bool isLoading;
  final String? errorMessage;

  const OverrideUiState({
    required this.remainingDailyAllowance,
    this.maxDailyAllowance = OverridePolicyEngine.maxDailyOverrides,
    this.activeOverride,
    required this.status,
    this.isLoading = false,
    this.errorMessage,
  });

  bool get hasActiveOverride => activeOverride != null;
  bool get isAllowanceExhausted => remainingDailyAllowance <= 0;
  bool get canRequestOverride =>
      !hasActiveOverride && !isAllowanceExhausted && !isLoading;

  String get allowanceLabel {
    if (isAllowanceExhausted) {
      return 'Exhausted for today';
    }
    return '$remainingDailyAllowance of $maxDailyAllowance remaining';
  }

  OverrideUiState copyWith({
    int? remainingDailyAllowance,
    int? maxDailyAllowance,
    OverrideSessionEntity? Function()? activeOverride,
    OverrideStatus? status,
    bool? isLoading,
    String? Function()? errorMessage,
  }) {
    return OverrideUiState(
      remainingDailyAllowance:
          remainingDailyAllowance ?? this.remainingDailyAllowance,
      maxDailyAllowance: maxDailyAllowance ?? this.maxDailyAllowance,
      activeOverride: activeOverride != null
          ? activeOverride()
          : this.activeOverride,
      status: status ?? this.status,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }
}

/// Riverpod controller managing user-facing override interactions, allowance tracking,
/// request submissions, and cancellations.
class OverrideUiController extends AsyncNotifier<OverrideUiState> {
  @override
  Future<OverrideUiState> build() async {
    return _fetchCurrentState();
  }

  Future<OverrideUiState> _fetchCurrentState() async {
    final overrideRepository = ref.read(overrideRepositoryProvider);
    final timeService = ref.read(timeServiceProvider);
    final now = timeService.now();
    final dayKey = OverridePolicyEngine.formatCalendarDayKey(now);

    final records = await overrideRepository.getOverridesForDay(
      dayKey,
      currentTime: now,
    );
    final ordinaryUsed = records.where((r) => !r.isEmergency).length;
    final remaining = OverridePolicyEngine.calculateRemainingAllowance(
      ordinaryUsed,
    );
    final activeOverride = await overrideRepository.getActiveOverride(
      currentTime: now,
    );
    final status = OverridePolicyEngine.resolveStatus(
      usedOverridesToday: ordinaryUsed,
      activeOverride: activeOverride,
      currentTime: now,
    );

    return OverrideUiState(
      remainingDailyAllowance: remaining,
      activeOverride: activeOverride,
      status: status,
      isLoading: false,
    );
  }

  /// Refreshes the override state from storage.
  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchCurrentState());
  }

  /// Requests a temporary ordinary override (30 minutes by default).
  ///
  /// Throws [ValidationFailure] if daily allowance is exhausted or another override is active.
  Future<OverrideSessionEntity> requestOverride({
    String reason = 'Temporary Academic Override',
    Duration duration = const Duration(
      minutes: OverridePolicyEngine.maxOverrideDurationMinutes,
    ),
  }) async {
    final overrideRepository = ref.read(overrideRepositoryProvider);
    final timeService = ref.read(timeServiceProvider);
    final now = timeService.now();
    final dayKey = OverridePolicyEngine.formatCalendarDayKey(now);

    final health =
        ref.read(enforcementHealthControllerProvider).value ??
        EnforcementHealth.statusUnconfirmed;

    final activeOverride =
        state.value?.activeOverride ??
        await overrideRepository.getActiveOverride(currentTime: now);

    if (activeOverride != null) {
      await ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent.overrideDenied(
              id: 'audit_denied_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
              timestamp: now.toUtc(),
              reason: 'already_active',
              serviceOperational: health.isOperational,
            ),
          );

      throw const ValidationFailure(
        'An active override session is already in progress.',
      );
    }

    int remainingAllowance;
    if (state.value != null) {
      remainingAllowance = state.value!.remainingDailyAllowance;
    } else {
      final records = await overrideRepository.getOverridesForDay(
        dayKey,
        currentTime: now,
      );
      final ordinaryUsed = records.where((r) => !r.isEmergency).length;
      remainingAllowance = OverridePolicyEngine.calculateRemainingAllowance(
        ordinaryUsed,
      );
    }

    if (remainingAllowance <= 0) {
      await ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent.overrideDenied(
              id: 'audit_denied_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
              timestamp: now.toUtc(),
              reason: 'allowance_exhausted',
              serviceOperational: health.isOperational,
            ),
          );

      throw const ValidationFailure(
        'Daily override allowance exhausted (max 2 per day).',
      );
    }

    state = const AsyncValue.loading();

    try {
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

      final health =
          ref.read(enforcementHealthControllerProvider).value ??
          EnforcementHealth.statusUnconfirmed;

      // 1. Record override_requested audit event
      await ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent.overrideRequested(
              id: 'audit_requested_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
              timestamp: now.toUtc(),
              taskId: activeTask?.id,
              occurrenceId: activeOccurrence?.id,
              serviceOperational: health.isOperational,
            ),
          );

      final session = await overrideRepository.createOverride(
        id: 'override_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
        localDayKey: dayKey,
        reason: reason.trim().isNotEmpty
            ? reason.trim()
            : 'Temporary Academic Override',
        isEmergency: false,
        occurrenceId: activeOccurrence?.id,
        taskId: activeTask?.id,
        duration: duration,
        currentTime: now,
      );

      // 2. Record override_accepted audit event
      await ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent.overrideAccepted(
              id: 'audit_accepted_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
              timestamp: now.toUtc(),
              taskId: activeTask?.id,
              occurrenceId: activeOccurrence?.id,
              serviceOperational: health.isOperational,
            ),
          );

      try {
        await ref
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();
      } catch (_) {}

      final updatedState = await _fetchCurrentState();
      state = AsyncValue.data(updatedState);
      return session;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  /// Cancels or ends the currently active override session early.
  Future<void> cancelActiveOverride() async {
    final overrideRepository = ref.read(overrideRepositoryProvider);
    final timeService = ref.read(timeServiceProvider);
    final now = timeService.now();

    final activeOverride =
        state.value?.activeOverride ??
        await overrideRepository.getActiveOverride(currentTime: now);

    if (activeOverride == null) return;

    state = const AsyncValue.loading();

    try {
      await overrideRepository.cancelOverride(activeOverride.id);

      final health =
          ref.read(enforcementHealthControllerProvider).value ??
          EnforcementHealth.statusUnconfirmed;

      await ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent.overrideEndedEarly(
              id: 'audit_ended_early_${now.millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch}',
              timestamp: now.toUtc(),
              taskId: activeOverride.taskId,
              occurrenceId: activeOverride.occurrenceId,
              serviceOperational: health.isOperational,
            ),
          );

      try {
        await ref
            .read(enforcementControllerProvider.notifier)
            .refreshEnforcement();
      } catch (_) {}

      final updatedState = await _fetchCurrentState();
      state = AsyncValue.data(updatedState);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

/// Provider exposing the [OverrideUiController].
final overrideUiControllerProvider =
    AsyncNotifierProvider<OverrideUiController, OverrideUiState>(
      OverrideUiController.new,
    );
