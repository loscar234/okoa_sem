import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/tasks/data/repositories/local_task_repository_impl.dart';
import '../../features/tasks/domain/repositories/task_repository.dart';
import '../database/app_database.dart';

/// Provider for the application's Drift [AppDatabase] instance.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() => database.close());
  return database;
});

/// Provider for the abstract [TaskRepository] contract.
final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final database = ref.watch(appDatabaseProvider);
  return LocalTaskRepositoryImpl(database);
});
