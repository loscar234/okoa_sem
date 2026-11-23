import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/platform_providers.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../enforcement/presentation/controllers/enforcement_controller.dart';
import '../../../enforcement/presentation/controllers/lockdown_controller.dart';
import '../../../movement/domain/entities/movement_task_configuration.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../schedules/presentation/controllers/agenda_controller.dart';
import '../../../sync/presentation/controllers/sync_state_controller.dart';
import '../../data/services/task_notification_service.dart';
import '../../domain/entities/task_entity.dart';

/// Identifies the task operation currently being persisted.
enum TaskMutationOperation {
  creating,
  updating,
  archiving,
  deleting,
  completing,
}

/// UI-only progress state for task mutations.
///
/// This state is separate from [taskListControllerProvider] so an already
/// loaded task list remains visible while a mutation is in flight.
class TaskMutationStatus {
  final TaskMutationOperation? operation;
  final String? taskId;
  final String? errorMessage;

  const TaskMutationStatus({this.operation, this.taskId, this.errorMessage});

  bool get isInProgress => operation != null;
  bool get hasError => errorMessage != null;
}

class TaskMutationStatusController extends Notifier<TaskMutationStatus> {
  @override
  TaskMutationStatus build() => const TaskMutationStatus();

  bool begin(TaskMutationOperation operation, {String? taskId}) {
    if (state.isInProgress) return false;
    state = TaskMutationStatus(operation: operation, taskId: taskId);
    return true;
  }

  void complete() => state = const TaskMutationStatus();

  void fail(Object error) {
    state = TaskMutationStatus(errorMessage: error.toString());
  }
}

final taskMutationStatusProvider =
    NotifierProvider<TaskMutationStatusController, TaskMutationStatus>(
      TaskMutationStatusController.new,
    );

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

  /// Reloads tasks from the repository into state without flashing a loading state.
  Future<void> refreshSilently() async {
    final nextTasks = await AsyncValue.guard(() => _fetchTasks());
    if (nextTasks.hasValue) {
      state = nextTasks;
    }
  }

  bool _beginMutation(TaskMutationOperation operation, {String? taskId}) {
    return ref
        .read(taskMutationStatusProvider.notifier)
        .begin(operation, taskId: taskId);
  }

  void _completeMutation() {
    if (ref.mounted) {
      ref.read(taskMutationStatusProvider.notifier).complete();
    }
  }

  void _failMutation(Object error) {
    if (ref.mounted) {
      ref.read(taskMutationStatusProvider.notifier).fail(error);
    }
  }

  void _replaceTaskInState(TaskEntity task) {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data([
      for (final existing in current)
        if (existing.id == task.id) task else existing,
    ]);
  }

  void _prependTaskInState(TaskEntity task) {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data([
      task,
      for (final existing in current)
        if (existing.id != task.id) existing,
    ]);
  }

  void _removeTaskFromState(String taskId) {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(
      current.where((task) => task.id != taskId).toList(),
    );
  }

  /// Creates and saves a new task via [TaskRepository], then refreshes state.
  /// Automatically places the task under the daily schedule folder for [date] (defaulting to today).
  /// Re-evaluates the 7:00 AM Lockdown rule upon success.
  /// Throws [ValidationFailure] if the title is empty.
  Future<void> addTask(
    String title,
    String description,
    TaskType type, {
    String? templateId,
    DateTime? date,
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
    if (!TaskEntity.hasValidRequirements(
      restrictedApps: restrictedApps,
      targetSteps: targetSteps,
      movementConfig: movementConfig,
    )) {
      throw const ValidationFailure(TaskEntity.missingRequirementMessage);
    }

    if (!_beginMutation(TaskMutationOperation.creating)) return;

    final repository = ref.read(taskRepositoryProvider);
    final scheduleRepository = ref.read(scheduleRepositoryProvider);

    final taskId = const Uuid().v4();
    final localNow = DateTime.now();
    final taskDate = date ?? localNow;

    // 1. Resolve or auto-create the daily Schedule folder for taskDate
    String? effectiveTemplateId;
    String? effectiveDateKey;
    if (templateId != null && templateId.isNotEmpty) {
      effectiveTemplateId = templateId;
      try {
        final existingTemplate = await scheduleRepository.getTemplateById(
          templateId,
        );
        effectiveDateKey = existingTemplate.dateKey;
      } catch (_) {}
    } else {
      try {
        final dailyTemplate = await scheduleRepository
            .getOrCreateDailyScheduleTemplate(taskDate);
        effectiveTemplateId = dailyTemplate.id;
        effectiveDateKey = dailyTemplate.dateKey;
      } catch (_) {
        effectiveTemplateId = null;
      }
    }

    final y = taskDate.year.toString().padLeft(4, '0');
    final m = taskDate.month.toString().padLeft(2, '0');
    final d = taskDate.day.toString().padLeft(2, '0');
    effectiveDateKey ??= '$y-$m-$d';

    final now = DateTime.now().toUtc();
    final newTask = TaskEntity(
      id: taskId,
      templateId: effectiveTemplateId,
      dateKey: effectiveDateKey,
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

    final mutationResult = await AsyncValue.guard(() async {
      // 1. Insert task first so its primary key exists for foreign key constraints
      await repository.createTask(newTask);

      // 2. Automatically create schedule occurrence for taskDate if time is specified
      if (startTime != null &&
          durationMinutes != null &&
          durationMinutes > 0 &&
          effectiveTemplateId != null) {
        final startParts = startTime.split(':');
        if (startParts.length == 2) {
          final startHour = int.tryParse(startParts[0]) ?? 0;
          final startMinute = int.tryParse(startParts[1]) ?? 0;
          final actualStartTime = DateTime(
            taskDate.year,
            taskDate.month,
            taskDate.day,
            startHour,
            startMinute,
          ).toUtc();
          final actualEndTime = actualStartTime.add(
            Duration(minutes: durationMinutes),
          );
          final occurrenceDate = DateTime.utc(
            taskDate.year,
            taskDate.month,
            taskDate.day,
          );

          final occurrence = ScheduleOccurrenceEntity(
            id: const Uuid().v4(),
            templateId: effectiveTemplateId,
            scheduledDate: occurrenceDate,
            actualStartTime: actualStartTime,
            actualEndTime: actualEndTime,
            status: 'pending',
          );
          try {
            await scheduleRepository.batchInsertOccurrences([occurrence]);
          } catch (e, st) {
            AppLogger.instance.error(
              'Failed to insert occurrence for task: $e',
              e,
              st,
            );
          }
        }
      }

      // Schedule 1-minute warning notification and exact start trigger if task has a start time
      if (newTask.startTime != null && newTask.startTime!.trim().isNotEmpty) {
        try {
          final platformService = ref.read(enforcementPlatformServiceProvider);
          await ref
              .read(taskNotificationServiceProvider)
              .scheduleTaskWarningNotification(newTask, platformService);
        } catch (_) {}
      }

      return newTask;
    });

    if (mutationResult.hasError) {
      _failMutation(mutationResult.error!);
      throw mutationResult.error!;
    }
    _prependTaskInState(mutationResult.value!);
    _completeMutation();
    await _syncPostTaskMutation();
  }

  /// Validates and updates an existing task in [TaskRepository], enforcing strict lifecycle states.
  /// Throws [ValidationFailure] if task is running, completed, or in the 30-min pre-lockdown window.
  Future<void> updateTask(TaskEntity updatedTask) async {
    if (updatedTask.title.trim().isEmpty) {
      throw const ValidationFailure('Task title cannot be empty.');
    }
    if (!updatedTask.hasActionableRequirement) {
      throw const ValidationFailure(TaskEntity.missingRequirementMessage);
    }

    final repository = ref.read(taskRepositoryProvider);
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final notificationService = ref.read(taskNotificationServiceProvider);
    final platformService = ref.read(enforcementPlatformServiceProvider);

    // Validate Task State & Lifecycle rules
    final existingTask = await repository.getTaskById(updatedTask.id);
    if (!existingTask.canEdit) {
      if (existingTask.isRunning) {
        throw const ValidationFailure(
          'Cannot edit a task while it is actively running.',
        );
      } else if (existingTask.isCompleted) {
        throw const ValidationFailure('Completed tasks cannot be edited.');
      } else if (existingTask.isLockedForEditing) {
        throw const ValidationFailure(
          'Tasks within 30 minutes of starting are locked for editing.',
        );
      }
    }

    final taskToSave = updatedTask.copyWith(
      title: updatedTask.title.trim(),
      description: updatedTask.description.trim(),
      updatedAt: DateTime.now().toUtc(),
    );

    if (!_beginMutation(TaskMutationOperation.updating, taskId: taskToSave.id)) {
      return;
    }

    final mutationResult = await AsyncValue.guard(() async {
      await repository.updateTask(taskToSave);

      // Reconcile schedule occurrence for target date if time is specified
      if (taskToSave.startTime != null &&
          taskToSave.durationMinutes != null &&
          taskToSave.durationMinutes! > 0) {
        final localNow = DateTime.now();
        DateTime targetDate = localNow;
        if (taskToSave.dateKey != null && taskToSave.dateKey!.isNotEmpty) {
          final parts = taskToSave.dateKey!.split('-');
          if (parts.length == 3) {
            final y = int.tryParse(parts[0]);
            final m = int.tryParse(parts[1]);
            final d = int.tryParse(parts[2]);
            if (y != null && m != null && d != null) {
              targetDate = DateTime(y, m, d);
            }
          }
        }

        final startParts = taskToSave.startTime!.split(':');
        if (startParts.length == 2) {
          final startHour = int.tryParse(startParts[0]) ?? 0;
          final startMinute = int.tryParse(startParts[1]) ?? 0;
          final actualStartTime = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            startHour,
            startMinute,
          ).toUtc();
          final actualEndTime = actualStartTime.add(
            Duration(minutes: taskToSave.durationMinutes!),
          );
          final occurrenceDate = DateTime.utc(
            targetDate.year,
            targetDate.month,
            targetDate.day,
          );

          try {
            final targetTemplateId = taskToSave.templateId;
            if (targetTemplateId != null) {
              await scheduleRepository.deletePendingFutureOccurrences(
                targetTemplateId,
                occurrenceDate,
              );
              final occurrence = ScheduleOccurrenceEntity(
                id: const Uuid().v4(),
                templateId: targetTemplateId,
                scheduledDate: occurrenceDate,
                actualStartTime: actualStartTime,
                actualEndTime: actualEndTime,
                status: 'pending',
              );
              await scheduleRepository.batchInsertOccurrences([occurrence]);
            } else {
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
              }
            }
          } catch (_) {}
        }
      }

      // Re-schedule 1-minute warning notification and exact start trigger
      try {
        await notificationService.cancelTaskNotification(
          taskToSave.id,
          platformService,
        );
        if (!taskToSave.isArchived &&
            taskToSave.startTime != null &&
            taskToSave.startTime!.trim().isNotEmpty) {
          await notificationService.scheduleTaskWarningNotification(
            taskToSave,
            platformService,
          );
        }
      } catch (_) {}

      return taskToSave;
    });

    if (mutationResult.hasError) {
      _failMutation(mutationResult.error!);
      throw mutationResult.error!;
    }
    _replaceTaskInState(mutationResult.value!);
    _completeMutation();
    await _syncPostTaskMutation();
  }

  /// Synchronizes enforcement, 7:00 AM lockdown, and agenda state after any task mutation.
  Future<void> _syncPostTaskMutation() async {
    if (!ref.mounted) return;
    try {
      final lifecycle = ref.read(syncLifecycleCoordinatorProvider);
      if (lifecycle.isInitialized) {
        unawaited(lifecycle.triggerSync(reason: 'task_mutation'));
      }
    } catch (_) {}
    try {
      await ref
          .read(enforcementControllerProvider.notifier)
          .refreshEnforcement();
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

  /// Archives a task by its [id], enforcing lifecycle state guards.
  /// Throws [ValidationFailure] if task is actively running or within 30 min of starting.
  Future<void> archiveTask(String id) async {
    final repository = ref.read(taskRepositoryProvider);
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final notificationService = ref.read(taskNotificationServiceProvider);
    final platformService = ref.read(enforcementPlatformServiceProvider);
    final task = await repository.getTaskById(id);

    // Validate Task State & Lifecycle rules
    if (!task.canDelete) {
      if (task.isRunning) {
        throw const ValidationFailure(
          'Cannot archive a task while it is actively running.',
        );
      } else if (task.isLockedForEditing) {
        throw const ValidationFailure(
          'Tasks within 30 minutes of starting are locked against removal.',
        );
      }
    }

    final archivedTask = task.copyWith(
      isArchived: true,
      updatedAt: DateTime.now().toUtc(),
    );

    if (!_beginMutation(TaskMutationOperation.archiving, taskId: id)) return;
    final mutationResult = await AsyncValue.guard(() async {
      await repository.updateTask(archivedTask);
      await scheduleRepository.deletePendingFutureOccurrencesForTask(
        id,
        DateTime.now(),
      );
      try {
        await notificationService.cancelTaskNotification(id, platformService);
      } catch (_) {}
      return archivedTask;
    });

    if (mutationResult.hasError) {
      _failMutation(mutationResult.error!);
      throw mutationResult.error!;
    }
    _removeTaskFromState(id);
    _completeMutation();
    await _syncPostTaskMutation();
  }

  /// Removes a task from the database by its [id], enforcing lifecycle state guards.
  /// Throws [ValidationFailure] if task is actively running or within 30 min of starting.
  Future<void> deleteTask(String id) async {
    final repository = ref.read(taskRepositoryProvider);
    final notificationService = ref.read(taskNotificationServiceProvider);
    final platformService = ref.read(enforcementPlatformServiceProvider);
    final task = await repository.getTaskById(id);

    // Validate Task State & Lifecycle rules
    if (!task.canDelete) {
      if (task.isRunning) {
        throw const ValidationFailure(
          'Cannot delete a task while it is actively running.',
        );
      } else if (task.isLockedForEditing) {
        throw const ValidationFailure(
          'Tasks within 30 minutes of starting are locked against deletion.',
        );
      }
    }

    if (!_beginMutation(TaskMutationOperation.deleting, taskId: id)) return;
    final mutationResult = await AsyncValue.guard(() async {
      await repository.deleteTask(id);
      try {
        await notificationService.cancelTaskNotification(id, platformService);
      } catch (_) {}
      return id;
    });

    if (mutationResult.hasError) {
      _failMutation(mutationResult.error!);
      throw mutationResult.error!;
    }
    _removeTaskFromState(id);
    _completeMutation();
    await _syncPostTaskMutation();
  }

  /// Toggles completion status of a task between 'COMPLETED' and 'PENDING'.
  Future<void> toggleTaskCompletion(String id) async {
    final repository = ref.read(taskRepositoryProvider);
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final notificationService = ref.read(taskNotificationServiceProvider);
    final platformService = ref.read(enforcementPlatformServiceProvider);

    final task = await repository.getTaskById(id);
    final isAlreadyCompleted =
        task.isCompleted || task.status.toUpperCase() == 'COMPLETED';
    final newStatus = isAlreadyCompleted ? 'PENDING' : 'COMPLETED';
    final updated = task.copyWith(
      status: newStatus,
      updatedAt: DateTime.now().toUtc(),
    );

    if (!_beginMutation(TaskMutationOperation.completing, taskId: id)) return;
    final mutationResult = await AsyncValue.guard(() async {
      await repository.updateTask(updated);

      // Synchronize associated occurrences so enforcement & agenda remain consistent
      try {
        final occStatus = newStatus == 'COMPLETED' ? 'completed' : 'pending';
        final targetStart = task.scheduledStartDateTime?.toUtc();
        final searchDate = targetStart ?? task.createdAt.toUtc();
        final dayOccurrences = await scheduleRepository.getOccurrencesForDate(
          searchDate,
        );
        final templates = await scheduleRepository.getTemplatesForTask(id);
        final ownedTemplateIds = templates.map((t) => t.id).toSet();

        for (final occ in dayOccurrences) {
          final belongsToTaskTemplate = ownedTemplateIds.contains(
            occ.templateId,
          );
          final matchesDailyFolderTask =
              task.templateId != null &&
              occ.templateId == task.templateId &&
              targetStart != null &&
              occ.actualStartTime?.toUtc() == targetStart;

          if (belongsToTaskTemplate || matchesDailyFolderTask) {
            await scheduleRepository.updateOccurrenceStatus(occ.id, occStatus);
          }
        }
      } catch (_) {}

      if (newStatus == 'COMPLETED') {
        try {
          await notificationService.cancelTaskNotification(id, platformService);
        } catch (_) {}
      }

      return updated;
    });

    if (mutationResult.hasError) {
      _failMutation(mutationResult.error!);
      throw mutationResult.error!;
    }
    _replaceTaskInState(mutationResult.value!);
    _completeMutation();
    await _syncPostTaskMutation();
  }
}

/// Provider exposing [TaskListController] and the current [AsyncValue<List<TaskEntity>>].
final taskListControllerProvider =
    AsyncNotifierProvider<TaskListController, List<TaskEntity>>(
      TaskListController.new,
    );
