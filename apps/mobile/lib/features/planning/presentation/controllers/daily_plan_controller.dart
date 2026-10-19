import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../domain/entities/daily_plan_entity.dart';
import '../../domain/entities/planning_status.dart';
import '../../domain/services/daily_plan_validator.dart';
import '../../domain/services/deadline_evaluator.dart';

/// Riverpod family controller managing the daily planning state machine,
/// deadline evaluation, and idempotent status reconciliation.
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

    final PlanningStatus status;
    if (deadlineConfig == null) {
      status = PlanningStatus.notConfigured;
    } else if (completedAt != null) {
      status = PlanningStatus.planComplete;
    } else if (missedAt != null) {
      status = PlanningStatus.locked;
    } else {
      final isPassed = DeadlineEvaluator.isDeadlinePassed(
        deadlineConfig: deadlineConfig,
        targetDate: normalizedDate,
        currentLocalTime: DateTime.now(),
      );
      if (isPassed) {
        await prefsRepo.setDailyPlanMissed(
          normalizedDate,
          DateTime.now().toUtc(),
        );
        status = PlanningStatus.locked;
      } else {
        status = PlanningStatus.planningOpen;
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
  /// Throws [ValidationFailure] if the planning cutoff has already elapsed
  /// or if the plan does not satisfy all 5 completeness rules.
  Future<void> markPlanComplete({DateTime? confirmedAt}) async {
    final current = state.value ?? await future;
    final now = confirmedAt ?? DateTime.now();
    final prefsRepo = ref.read(preferencesRepositoryProvider);
    final deadlineConfig = await prefsRepo.getDailyPlanningDeadline();

    // Check if the deadline has passed before running validation
    if (deadlineConfig != null &&
        DeadlineEvaluator.isDeadlinePassed(
          deadlineConfig: deadlineConfig,
          targetDate: current.targetDate,
          currentLocalTime: now,
        ) &&
        current.completionRecordedAt == null) {
      await prefsRepo.setDailyPlanMissed(current.targetDate, now.toUtc());
      state = AsyncValue<DailyPlanEntity>.data(
        current.copyWith(status: PlanningStatus.locked),
      );
      throw const ValidationFailure(
        'The planning deadline has passed. Planning is locked.',
      );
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

  /// Refreshes the daily plan state by re-querying the database, preferences,
  /// and re-evaluating deadline reconciliation.
  Future<void> refresh() async {
    state = const AsyncValue<DailyPlanEntity>.loading();
    state = await AsyncValue.guard(() => _loadDailyPlan(targetDate));
  }
}

/// Family provider exposing the [DailyPlanController] for a given target calendar [DateTime].
final dailyPlanControllerProvider =
    AsyncNotifierProvider.family<
      DailyPlanController,
      DailyPlanEntity,
      DateTime
    >(DailyPlanController.new);
