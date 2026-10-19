import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../domain/entities/daily_plan_entity.dart';
import '../../domain/entities/planning_status.dart';
import '../../domain/services/daily_plan_validator.dart';
import '../../domain/services/deadline_evaluator.dart';

/// Riverpod family controller managing the daily planning state machine,
/// deadline evaluation, timezone anomaly detection, and idempotent status reconciliation.
class DailyPlanController extends AsyncNotifier<DailyPlanEntity> {
  final DateTime targetDate;

  DailyPlanController(this.targetDate);

  @override
  Future<DailyPlanEntity> build() async {
    return _loadDailyPlan(targetDate);
  }

  Future<DailyPlanEntity> _loadDailyPlan(DateTime date) async {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final scheduleRepo = ref.read(scheduleRepositoryProvider);
    final prefsRepo = ref.read(preferencesRepositoryProvider);
    final timeService = ref.read(timeServiceProvider);

    final occurrences = await scheduleRepo.getValidDailyPlan(normalizedDate);
    final deadlineConfig = await prefsRepo.getDailyPlanningDeadline();
    final completedAt = await prefsRepo.getDailyPlanCompletion(normalizedDate);
    final missedAt = await prefsRepo.getDailyPlanMissedAt(normalizedDate);

    final DateTime deadlineDateTime;
    if (deadlineConfig != null) {
      deadlineDateTime = DeadlineEvaluator.calculateDeadline(
        deadlineConfig: deadlineConfig,
        targetDate: normalizedDate,
      );
    } else {
      final dayBefore = normalizedDate.subtract(const Duration(days: 1));
      deadlineDateTime = DateTime(
        dayBefore.year,
        dayBefore.month,
        dayBefore.day,
        21,
        0,
      );
    }

    PlanningStatus status;
    if (deadlineConfig == null) {
      status = PlanningStatus.notConfigured;
    } else if (completedAt != null) {
      status = PlanningStatus.planComplete;
    } else if (missedAt != null) {
      status = PlanningStatus.locked;
    } else {
      try {
        final isPassed = DeadlineEvaluator.isDeadlinePassed(
          deadlineConfig: deadlineConfig,
          targetDate: normalizedDate,
          currentLocalTime: timeService.now(),
          currentTimeZone: timeService.currentTimeZone(),
        );
        if (isPassed) {
          await prefsRepo.setDailyPlanMissed(
            normalizedDate,
            timeService.now().toUtc(),
          );
          status = PlanningStatus.locked;
        } else {
          status = PlanningStatus.planningOpen;
        }
      } on TimezoneAnomalyException {
        status = PlanningStatus.recoveryRequired;
      }
    }

    return DailyPlanEntity(
      targetDate: normalizedDate,
      occurrences: occurrences,
      status: status,
      deadline: deadlineDateTime,
      completionRecordedAt: completedAt,
    );
  }

  /// Explicitly confirms, validates, and locks the plan for this target date.
  ///
  /// Throws [ValidationFailure] if the planning cutoff has already elapsed,
  /// if a timezone anomaly is active, or if the plan does not satisfy all 5 completeness rules.
  Future<void> markPlanComplete({DateTime? confirmedAt}) async {
    final current = state.value ?? await future;
    final timeService = ref.read(timeServiceProvider);
    final now = confirmedAt ?? timeService.now();
    final prefsRepo = ref.read(preferencesRepositoryProvider);
    final deadlineConfig = await prefsRepo.getDailyPlanningDeadline();

    // Check if the deadline has passed or timezone mismatch exists before running validation
    if (deadlineConfig != null && current.completionRecordedAt == null) {
      try {
        final isPassed = DeadlineEvaluator.isDeadlinePassed(
          deadlineConfig: deadlineConfig,
          targetDate: current.targetDate,
          currentLocalTime: now,
          currentTimeZone: timeService.currentTimeZone(),
        );
        if (isPassed) {
          await prefsRepo.setDailyPlanMissed(current.targetDate, now.toUtc());
          state = AsyncValue<DailyPlanEntity>.data(
            current.copyWith(status: PlanningStatus.locked),
          );
          throw const ValidationFailure(
            'The planning deadline has passed. Planning is locked.',
          );
        }
      } on TimezoneAnomalyException catch (e) {
        state = AsyncValue<DailyPlanEntity>.data(
          current.copyWith(status: PlanningStatus.recoveryRequired),
        );
        throw ValidationFailure(e.message);
      }
    }

    final validation = DailyPlanValidator.validatePlan(
      occurrences: current.occurrences,
      targetDate: current.targetDate,
    );

    if (!validation.isValid) {
      throw ValidationFailure(
        validation.errorMessage ?? 'Plan validation failed.',
      );
    }

    final completedAtUtc = now.toUtc();
    await prefsRepo.setDailyPlanCompletion(current.targetDate, completedAtUtc);

    state = AsyncValue<DailyPlanEntity>.data(
      current.copyWith(
        status: PlanningStatus.planComplete,
        completionRecordedAt: completedAtUtc,
      ),
    );
  }

  /// Manually re-runs the reconciliation logic and reloads daily plan state.
  ///
  /// Allows the UI to trigger a manual refresh (e.g. after the user fixes their timezone).
  Future<void> reconcileState() async {
    state = const AsyncValue<DailyPlanEntity>.loading();
    state = await AsyncValue.guard(() => _loadDailyPlan(targetDate));
  }

  /// Refreshes the daily plan state by re-querying the database, preferences,
  /// and re-evaluating deadline reconciliation.
  Future<void> refresh() => reconcileState();
}

/// Family provider exposing the [DailyPlanController] for a given target calendar [DateTime].
final dailyPlanControllerProvider =
    AsyncNotifierProvider.family<
      DailyPlanController,
      DailyPlanEntity,
      DateTime
    >(DailyPlanController.new);
