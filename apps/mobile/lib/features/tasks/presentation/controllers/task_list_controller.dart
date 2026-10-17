import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/providers/repository_providers.dart';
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
  Future<void> addTask(String title, String description, TaskType type) async {
    final repository = ref.read(taskRepositoryProvider);
    final now = DateTime.now().toUtc();
    final newTask = TaskEntity(
      id: const Uuid().v4(),
      title: title,
      description: description,
      taskType: type,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await repository.createTask(newTask);
      return _fetchTasks();
    });
  }
}

/// Provider exposing [TaskListController] and the current [AsyncValue<List<TaskEntity>>].
final taskListControllerProvider =
    AsyncNotifierProvider<TaskListController, List<TaskEntity>>(
      TaskListController.new,
    );
