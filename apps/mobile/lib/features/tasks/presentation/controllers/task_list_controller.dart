import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../enforcement/presentation/controllers/lockdown_controller.dart';
import '../../../movement/domain/entities/movement_task_configuration.dart';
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

    // If templateId is not provided, ensure/get today's daily ScheduleTemplate folder
    String effectiveTemplateId;
    if (templateId != null && templateId.isNotEmpty) {
      effectiveTemplateId = templateId;
    } else {
      try {
        final dailyTemplate = await scheduleRepository
            .getOrCreateDailyScheduleTemplate(DateTime.now());
        effectiveTemplateId = dailyTemplate.id;
      } catch (_) {
        effectiveTemplateId = 'default-folder';
      }
    }

    final now = DateTime.now().toUtc();
    final newTask = TaskEntity(
      id: const Uuid().v4(),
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
      await repository.createTask(newTask);
      final refreshed = await _fetchTasks();
      if (refreshed.any((task) => task.id == newTask.id)) {
        return refreshed;
      }
      return [...refreshed, newTask];
    });

    // Unlock the app if the user was trapped in the 7:00 AM Lockdown Screen
    unawaited(ref.read(lockdownControllerProvider.notifier).reevaluate());
  }

  /// Validates and updates an existing task in [TaskRepository], then refreshes state.
  /// Throws [ValidationFailure] if the title is empty.
  Future<void> updateTask(TaskEntity updatedTask) async {
    if (updatedTask.title.trim().isEmpty) {
      throw const ValidationFailure('Task title cannot be empty.');
    }

    final repository = ref.read(taskRepositoryProvider);
    final taskToSave = updatedTask.copyWith(
      title: updatedTask.title.trim(),
      description: updatedTask.description.trim(),
      updatedAt: DateTime.now().toUtc(),
    );

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await repository.updateTask(taskToSave);
      return _fetchTasks();
    });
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
