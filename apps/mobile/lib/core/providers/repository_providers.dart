import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/remote_auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/schedules/data/repositories/local_schedule_repository_impl.dart';
import '../../features/schedules/domain/repositories/schedule_repository.dart';
import '../../features/schedules/domain/services/conflict_detector_service.dart';
import '../../features/schedules/domain/services/schedule_edit_service.dart';
import '../../features/schedules/domain/services/schedule_generator_service.dart';
import '../../features/enforcement/data/repositories/local_override_repository_impl.dart';
import '../../features/enforcement/domain/repositories/override_repository.dart';
import '../../features/tasks/data/repositories/local_task_repository_impl.dart';
import '../../features/tasks/domain/repositories/task_repository.dart';
import '../database/app_database.dart';
import '../database/preferences_repository.dart';

import 'network_providers.dart';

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

/// Provider for the abstract [ScheduleRepository] contract.
final scheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  final database = ref.watch(appDatabaseProvider);
  return LocalScheduleRepositoryImpl(database);
});

/// Provider for the abstract [PreferencesRepository] contract.
final preferencesRepositoryProvider = Provider<PreferencesRepository>((ref) {
  final database = ref.watch(appDatabaseProvider);
  return PreferencesRepositoryImpl(database);
});

/// Provider for the abstract [AuthRepository] contract.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final dio = ref.watch(dioProvider);
  final secureStorage = ref.watch(secureStorageProvider);
  return RemoteAuthRepositoryImpl(dio: dio, secureStorage: secureStorage);
});

/// Provider for the domain [ScheduleGeneratorService].
final scheduleGeneratorServiceProvider = Provider<ScheduleGeneratorService>((
  ref,
) {
  return const ScheduleGeneratorService();
});

/// Provider for the domain [ConflictDetectorService].
final conflictDetectorServiceProvider = Provider<ConflictDetectorService>((
  ref,
) {
  final scheduleRepository = ref.watch(scheduleRepositoryProvider);
  final taskRepository = ref.watch(taskRepositoryProvider);
  return ConflictDetectorService(
    scheduleRepository: scheduleRepository,
    taskRepository: taskRepository,
  );
});

/// Provider for the domain [ScheduleEditService].
final scheduleEditServiceProvider = Provider<ScheduleEditService>((ref) {
  final scheduleRepository = ref.watch(scheduleRepositoryProvider);
  final generatorService = ref.watch(scheduleGeneratorServiceProvider);
  return ScheduleEditService(
    scheduleRepository: scheduleRepository,
    generatorService: generatorService,
  );
});

/// Provider for the abstract [OverrideRepository] contract.
final overrideRepositoryProvider = Provider<OverrideRepository>((ref) {
  final database = ref.watch(appDatabaseProvider);
  return LocalOverrideRepositoryImpl(database);
});
