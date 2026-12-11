import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/utilities/task_duration_validator.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../enforcement/presentation/controllers/enforcement_controller.dart';
import '../../../enforcement/presentation/controllers/lockdown_controller.dart';
import '../../data/services/schedule_timezone_service.dart';
import '../../domain/entities/schedule_occurrence_entity.dart';
import '../../domain/entities/schedule_template_entity.dart';
import 'agenda_controller.dart';

/// Riverpod state controller handling submission and validation of task schedules.
class ScheduleFormController extends AsyncNotifier<void> {
  @override
  void build() {
    // Initial state is idle (AsyncData(null))
  }

  /// Validates and submits a new one-time schedule session for a task.
  ///
  /// Throws [ValidationFailure] if:
  /// - [taskId] is empty
  /// - [endTime] is before or equal to [startTime] on the same calendar day
  /// - The schedule crosses midnight
  Future<void> submitOneTimeSchedule({
    required String taskId,
    required DateTime date,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
  }) async {
    // Prevent duplicate submissions while an active submission is executing
    if (state.isLoading) return;

    if (taskId.trim().isEmpty) {
      throw const ValidationFailure('Please select a task to schedule.');
    }

    final startMinutes = startTime.hour * 60 + startTime.minute;
    final endMinutes = endTime.hour * 60 + endTime.minute;

    if (endMinutes <= startMinutes) {
      throw const ValidationFailure(
        'End time must be after start time on the same calendar day.',
      );
    }

    final startFormatted =
        '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';
    final endFormatted =
        '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';

    final durationError = TaskDurationValidator.validateScheduleDuration(
      startFormatted,
      endFormatted,
    );
    if (durationError != null) throw ValidationFailure(durationError);

    final timezonePolicy = await ref
        .read(scheduleTimezoneServiceProvider)
        .getDeviceIanaTimezone();
    final actualStartTime = DateTime(
      date.year,
      date.month,
      date.day,
      startTime.hour,
      startTime.minute,
    ).toUtc();
    final actualEndTime = DateTime(
      date.year,
      date.month,
      date.day,
      endTime.hour,
      endTime.minute,
    ).toUtc();

    // Detect overlapping scheduled sessions before persisting
    final conflictDetector = ref.read(conflictDetectorServiceProvider);
    final conflictWarning = await conflictDetector.checkConflict(
      start: actualStartTime,
      end: actualEndTime,
    );
    if (conflictWarning != null) {
      throw ValidationFailure(conflictWarning);
    }

    final templateId = const Uuid().v4();
    final template = ScheduleTemplateEntity(
      id: templateId,
      taskId: taskId,
      startTime: startFormatted,
      endTime: endFormatted,
      recurrenceRules: const [],
      timezonePolicy: timezonePolicy,
    );

    final occurrenceDate = DateTime.utc(date.year, date.month, date.day);
    final occurrence = ScheduleOccurrenceEntity(
      id: const Uuid().v4(),
      templateId: templateId,
      scheduledDate: occurrenceDate,
      actualStartTime: actualStartTime,
      actualEndTime: actualEndTime,
      status: 'pending',
    );

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repository = ref.read(scheduleRepositoryProvider);
      await repository.createOneTimeSchedule(template, occurrence);
    });

    if (state.hasError) {
      final error = state.error;
      if (error is Failure) throw error;
      throw UnexpectedFailure(
        'Failed to save schedule: ${state.error}',
        state.error,
      );
    }

    await _syncPostScheduleMutation();
  }

  /// Validates and submits a new recurring schedule template for a task.
  ///
  /// Throws [ValidationFailure] if:
  /// - [taskId] is empty
  /// - [recurrenceDays] is empty
  /// - [endTime] is before or equal to [startTime] on the same calendar day (no crossing midnight)
  Future<void> submitRecurringSchedule({
    required String taskId,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
    required List<int> recurrenceDays,
  }) async {
    // Prevent duplicate submissions while an active submission is executing
    if (state.isLoading) return;

    if (taskId.trim().isEmpty) {
      throw const ValidationFailure('Please select a task to schedule.');
    }

    if (recurrenceDays.isEmpty) {
      throw const ValidationFailure(
        'Please select at least one day for recurrence.',
      );
    }

    final startMinutes = startTime.hour * 60 + startTime.minute;
    final endMinutes = endTime.hour * 60 + endTime.minute;

    if (endMinutes <= startMinutes) {
      throw const ValidationFailure(
        'End time must be after start time on the same calendar day.',
      );
    }

    final startFormatted =
        '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';
    final endFormatted =
        '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';

    final durationError = TaskDurationValidator.validateScheduleDuration(
      startFormatted,
      endFormatted,
    );
    if (durationError != null) throw ValidationFailure(durationError);

    final timezonePolicy = await ref
        .read(scheduleTimezoneServiceProvider)
        .getDeviceIanaTimezone();
    final sortedDays = List<int>.from(recurrenceDays)..sort();

    final template = ScheduleTemplateEntity(
      id: const Uuid().v4(),
      taskId: taskId,
      startTime: startFormatted,
      endTime: endFormatted,
      recurrenceRules: sortedDays,
      timezonePolicy: timezonePolicy,
    );

    // Detect overlapping scheduled sessions across the upcoming recurrence window
    final conflictDetector = ref.read(conflictDetectorServiceProvider);
    final now = DateTime.now();
    final conflictWarning = await conflictDetector.checkTemplateConflicts(
      template: template,
      windowStart: now,
      windowEnd: now.add(const Duration(days: 14)),
    );
    if (conflictWarning != null) {
      throw ValidationFailure(conflictWarning);
    }

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repository = ref.read(scheduleRepositoryProvider);
      await repository.createRecurringSchedule(template);
    });

    if (state.hasError) {
      final error = state.error;
      if (error is Failure) throw error;
      throw UnexpectedFailure(
        'Failed to save recurring schedule: ${state.error}',
        state.error,
      );
    }

    await _syncPostScheduleMutation();
  }

  Future<void> _syncPostScheduleMutation() async {
    if (!ref.mounted) return;
    try {
      unawaited(
        ref.read(enforcementControllerProvider.notifier).refreshEnforcement(),
      );
    } catch (_) {}
    try {
      if (ref.exists(authControllerProvider) &&
          ref.read(authControllerProvider).hasValue) {
        await ref.read(lockdownControllerProvider.notifier).reevaluate();
      } else {
        unawaited(ref.read(lockdownControllerProvider.notifier).reevaluate());
      }
    } catch (_) {}
    if (ref.mounted) {
      try {
        unawaited(ref.read(agendaControllerProvider.notifier).refresh());
      } catch (_) {}
    }
  }
}

/// Provider exposing [ScheduleFormController].
final scheduleFormControllerProvider =
    AsyncNotifierProvider<ScheduleFormController, void>(
      ScheduleFormController.new,
    );
