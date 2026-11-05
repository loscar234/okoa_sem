import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../enforcement/presentation/controllers/enforcement_controller.dart';
import '../../../enforcement/presentation/controllers/lockdown_controller.dart';
import '../../../movement/domain/entities/movement_task_configuration.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../schedules/domain/entities/schedule_template_entity.dart';
import '../../domain/entities/task_entity.dart';

/// Riverpod state controller managing the asynchronous lifecycle and state
/// of the student's task list.
class TaskListController extends AsyncNotifier<List<TaskEntity>> {
  @override
  Future<List<TaskEntity>> build() async {
    return _fetchTasks();
  }

  Future<List<TaskEntity>> _fetchTasks() {
    final repository = ref.read(taskRepositoryProvider);
    return repository.getAllTasks();
  }

  /// Reloads tasks from the repository into state.
  Future<void> loadTasks() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchTasks());
  }

  /// Creates and saves a new task via [TaskRepository], then refreshes state.
  /// Automatically re-evaluates the 7:00 AM Lockdown rule upon success.
  /// Throws [ValidationFailure] if the title is empty.
  Future<void> addTask(
    String title,
    String description,
    TaskType type, {
    String? templateId,
    List<String> restrictedApps = const [],
    List<String> permittedApps = const [],
    MovementTaskConfiguration? movementConfig,
    String? startTime,
    int? durationMinutes,
    int? targetSteps,
    bool enforceWithTime = false,
  }) async {
    if (title.trim().isEmpty) {
      throw const ValidationFailure('Task title cannot be empty.');
    }

    final repository = ref.read(taskRepositoryProvider);
    final scheduleRepository = ref.read(scheduleRepositoryProvider);

    final taskId = const Uuid().v4();
    final localNow = DateTime.now();

    // If templateId is not provided, ensure/get today's daily ScheduleTemplate folder
    String? effectiveTemplateId;
    if (templateId != null && templateId.isNotEmpty) {
      effectiveTemplateId = templateId;
    } else {
      try {
        final dailyTemplate = await scheduleRepository
            .getOrCreateDailyScheduleTemplate(localNow);
        effectiveTemplateId = dailyTemplate.id;
      } catch (_) {
        effectiveTemplateId = null;
      }
    }

    final now = DateTime.now().toUtc();
    final newTask = TaskEntity(
      id: taskId,
      templateId: effectiveTemplateId,
      title: title.trim(),
      description: description.trim(),
      taskType: type,
      restrictedApps: restrictedApps,
      permittedApps: permittedApps,
      movementConfig: movementConfig,
      startTime: startTime,
      durationMinutes: durationMinutes,
      targetSteps: targetSteps,
      enforceWithTime: enforceWithTime,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      // 1. Insert task first so its primary key exists for foreign key constraints
      await repository.createTask(newTask);

      // 2. Automatically create schedule template and occurrence for today if time is specified
      if (startTime != null && durationMinutes != null && durationMinutes > 0) {
        final startParts = startTime.split(':');
        if (startParts.length == 2) {
          final startHour = int.tryParse(startParts[0]) ?? 0;
          final startMinute = int.tryParse(startParts[1]) ?? 0;
          final actualStartTime = DateTime(
            localNow.year,
            localNow.month,
            localNow.day,
            startHour,
            startMinute,
          ).toUtc();
          final actualEndTime = actualStartTime.add(
            Duration(minutes: durationMinutes),
          );
          final endMinutesTotal =
              startHour * 60 + startMinute + durationMinutes;
          final endHour = (endMinutesTotal ~/ 60) % 24;
          final endMin = endMinutesTotal % 60;
          final endFormatted =
              '${endHour.toString().padLeft(2, '0')}:${endMin.toString().padLeft(2, '0')}';
          final occurrenceDate = DateTime.utc(
            localNow.year,
            localNow.month,
            localNow.day,
          );

          final taskTemplateId = const Uuid().v4();
          final template = ScheduleTemplateEntity(
            id: taskTemplateId,
            taskId: taskId,
            name: '${title.trim()} Schedule',
            startTime: startTime,
            endTime: endFormatted,
            recurrenceRules: const [],
            timezonePolicy: localNow.timeZoneName.isNotEmpty
                ? localNow.timeZoneName
                : 'UTC',
          );

          final occurrence = ScheduleOccurrenceEntity(
            id: const Uuid().v4(),
            templateId: taskTemplateId,
            scheduledDate: occurrenceDate,
            actualStartTime: actualStartTime,
            actualEndTime: actualEndTime,
            status: 'pending',
          );

          try {
            await scheduleRepository.createOneTimeSchedule(
              template,
              occurrence,
            );
            await repository.updateTask(
              newTask.copyWith(templateId: taskTemplateId),
            );
          } catch (e, st) {
            AppLogger.instance.error(
              'Failed to create schedule for task: $e',
              e,
              st,
            );
          }
        }
      }

      return _fetchTasks();
    });

    // Immediately synchronize enforcement engine with the new task state
    if (ref.mounted) {
      try {
        unawaited(
          ref.read(enforcementControllerProvider.notifier).refreshEnforcement(),
        );
      } catch (_) {}

      // Unlock the app if the user was trapped in the 7:00 AM Lockdown Screen
      unawaited(ref.read(lockdownControllerProvider.notifier).reevaluate());
    }
  }

  /// Validates and updates an existing task in [TaskRepository], then refreshes state.
  /// Throws [ValidationFailure] if the title is empty.
  Future<void> updateTask(TaskEntity updatedTask) async {
    if (updatedTask.title.trim().isEmpty) {
      throw const ValidationFailure('Task title cannot be empty.');
    }

    final repository = ref.read(taskRepositoryProvider);
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final taskToSave = updatedTask.copyWith(
      title: updatedTask.title.trim(),
      description: updatedTask.description.trim(),
      updatedAt: DateTime.now().toUtc(),
    );

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await repository.updateTask(taskToSave);

      // Reconcile schedule occurrence for today if time is specified
      if (taskToSave.startTime != null &&
          taskToSave.durationMinutes != null &&
          taskToSave.durationMinutes! > 0) {
        final localNow = DateTime.now();
        final startParts = taskToSave.startTime!.split(':');
        if (startParts.length == 2) {
          final startHour = int.tryParse(startParts[0]) ?? 0;
          final startMinute = int.tryParse(startParts[1]) ?? 0;
          final actualStartTime = DateTime(
            localNow.year,
            localNow.month,
            localNow.day,
            startHour,
            startMinute,
          ).toUtc();
          final actualEndTime = actualStartTime.add(
            Duration(minutes: taskToSave.durationMinutes!),
          );
          final endMinutesTotal =
              startHour * 60 + startMinute + taskToSave.durationMinutes!;
          final endHour = (endMinutesTotal ~/ 60) % 24;
          final endMin = endMinutesTotal % 60;
          final endFormatted =
              '${endHour.toString().padLeft(2, '0')}:${endMin.toString().padLeft(2, '0')}';
          final occurrenceDate = DateTime.utc(
            localNow.year,
            localNow.month,
            localNow.day,
          );

          try {
            final templates = await scheduleRepository.getTemplatesForTask(
              taskToSave.id,
            );
            if (templates.isNotEmpty) {
              final tmpl = templates.first;
              await scheduleRepository.deletePendingFutureOccurrences(
                tmpl.id,
                occurrenceDate,
              );
              final occurrence = ScheduleOccurrenceEntity(
                id: const Uuid().v4(),
                templateId: tmpl.id,
                scheduledDate: occurrenceDate,
                actualStartTime: actualStartTime,
                actualEndTime: actualEndTime,
                status: 'pending',
              );
              await scheduleRepository.batchInsertOccurrences([occurrence]);
            } else {
              final taskTemplateId = const Uuid().v4();
              final template = ScheduleTemplateEntity(
                id: taskTemplateId,
                taskId: taskToSave.id,
                name: '${taskToSave.title} Schedule',
                startTime: taskToSave.startTime!,
                endTime: endFormatted,
                recurrenceRules: const [],
                timezonePolicy: localNow.timeZoneName.isNotEmpty
                    ? localNow.timeZoneName
                    : 'UTC',
              );
              final occurrence = ScheduleOccurrenceEntity(
                id: const Uuid().v4(),
                templateId: taskTemplateId,
                scheduledDate: occurrenceDate,
                actualStartTime: actualStartTime,
                actualEndTime: actualEndTime,
                status: 'pending',
              );
              await scheduleRepository.createOneTimeSchedule(
                template,
                occurrence,
              );
            }
          } catch (_) {}
        }
      }

      return _fetchTasks();
    });

    // Immediately synchronize enforcement engine with the updated task state
    try {
      unawaited(
        ref.read(enforcementControllerProvider.notifier).refreshEnforcement(),
      );
    } catch (_) {}
  }

  /// Archives a task by its [id], marking [isArchived] = true, and refreshes state.
  /// Also deletes pending future occurrences so an archived task stops spawning new calendar events.
  Future<void> archiveTask(String id) async {
    final repository = ref.read(taskRepositoryProvider);
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final task = await repository.getTaskById(id);
    final archivedTask = task.copyWith(
      isArchived: true,
      updatedAt: DateTime.now().toUtc(),
    );

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await repository.updateTask(archivedTask);
      await scheduleRepository.deletePendingFutureOccurrencesForTask(
        id,
        DateTime.now(),
      );
      return _fetchTasks();
    });
  }

  /// Removes a task from the database by its [id], then refreshes state.
  Future<void> deleteTask(String id) async {
    final repository = ref.read(taskRepositoryProvider);

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await repository.deleteTask(id);
      return _fetchTasks();
    });
  }
}

/// Provider exposing [TaskListController] and the current [AsyncValue<List<TaskEntity>>].
final taskListControllerProvider =
    AsyncNotifierProvider<TaskListController, List<TaskEntity>>(
      TaskListController.new,
    );
