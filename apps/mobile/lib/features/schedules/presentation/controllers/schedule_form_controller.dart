import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../domain/entities/schedule_occurrence_entity.dart';
import '../../domain/entities/schedule_template_entity.dart';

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
    required String timezonePolicy,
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
    required String timezonePolicy,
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

    final sortedDays = List<int>.from(recurrenceDays)..sort();

    final template = ScheduleTemplateEntity(
      id: const Uuid().v4(),
      taskId: taskId,
      startTime: startFormatted,
      endTime: endFormatted,
      recurrenceRules: sortedDays,
      timezonePolicy: timezonePolicy,
    );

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
  }
}

/// Provider exposing [ScheduleFormController].
final scheduleFormControllerProvider =
    AsyncNotifierProvider<ScheduleFormController, void>(
      ScheduleFormController.new,
    );
