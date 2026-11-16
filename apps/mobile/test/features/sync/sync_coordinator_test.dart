import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/sync/data/datasources/sync_remote_data_source.dart';
import 'package:mobile/features/sync/data/models/sync_request_dto.dart';
import 'package:mobile/features/sync/data/models/sync_response_dto.dart';
import 'package:mobile/features/sync/data/services/sync_coordinator_service.dart';
import 'package:mobile/features/sync/domain/entities/sync_mutation.dart';
import 'package:mobile/features/tasks/data/mappers/task_mapper.dart';
import 'package:mobile/features/tasks/data/repositories/local_task_repository_impl.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/schedules/data/mappers/schedule_template_mapper.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';

class MockSyncRemoteDataSource extends Mock implements SyncRemoteDataSource {}

void main() {
  setUpAll(() {
    registerFallbackValue(const SyncRequestDto());
  });

  late AppDatabase db;
  late PreferencesRepository prefsRepo;
  late MockSyncRemoteDataSource mockRemoteDataSource;
  late SyncCoordinatorService coordinator;
  late List<Duration> recordedDelays;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    prefsRepo = PreferencesRepositoryImpl(db);
    mockRemoteDataSource = MockSyncRemoteDataSource();
    recordedDelays = [];

    coordinator = SyncCoordinatorService(
      database: db,
      preferencesRepository: prefsRepo,
      remoteDataSource: mockRemoteDataSource,
      delayFn: (d) async => recordedDelays.add(d),
      jitterFn: (_) => 0, // deterministic backoff for tests
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('SyncCoordinatorService Tests', () {
    test(
      '1. Queues mutations offline and persists them in LocalSyncQueue',
      () async {
        final mutationId = await coordinator.queueMutation(
          entityId: 'task-101',
          entityType: SyncEntityType.task,
          action: SyncAction.upsert,
          baseVersion: 0,
          payload: {'title': 'Offline Study Block', 'taskType': 'TIME'},
        );

        expect(mutationId, isNotEmpty);

        final pending = await coordinator.getPendingMutations();
        expect(pending.length, 1);
        expect(pending.first.id, mutationId);
        expect(pending.first.entityId, 'task-101');
        expect(pending.first.entityType, SyncEntityType.task);
        expect(pending.first.action, SyncAction.upsert);
        expect(pending.first.payload['title'], 'Offline Study Block');

        final count = await coordinator.getPendingCount();
        expect(count, 1);
      },
    );

    test('2. Successful sync: sends mutations, removes applied queue items, ingests deltas, updates cursor', () async {
      await coordinator.queueMutation(
        entityId: 'task-201',
        entityType: SyncEntityType.task,
        action: SyncAction.upsert,
        baseVersion: 0,
        payload: {'title': 'Math Review'},
      );

      final now = DateTime.now().toUtc();
      final responseDto = SyncResponseDto(
        serverTimestamp: now,
        applied: ['task-201'],
        conflicts: [],
        deltas: SyncDeltasDto(
          tasks: [
            {
              'id': 'task-201',
              'title': 'Math Review (Cloud Verified)',
              'taskType': 'TIME',
              'allowedPackages': ['com.math.app'],
              'createdAt': now.toIso8601String(),
              'updatedAt': now.toIso8601String(),
            },
          ],
        ),
      );

      when(() => mockRemoteDataSource.sync(any()))
          .thenAnswer((_) async => Result.success(responseDto));

      final result = await coordinator.synchronize();

      expect(result.isSuccess, isTrue);
      verify(() => mockRemoteDataSource.sync(any())).called(1);

      // Applied item deleted from queue
      final remaining = await coordinator.getPendingMutations();
      expect(remaining, isEmpty);

      // Delta ingested into LocalTasks
      final localTask = await (db.select(
        db.localTasks,
      )..where((t) => t.id.equals('task-201'))).getSingleOrNull();

      expect(localTask, isNotNull);
      expect(localTask!.title, 'Math Review (Cloud Verified)');
      expect(localTask.synced, isTrue);

      // Last sync timestamp updated in preferences
      final savedCursor = await prefsRepo.getLastSyncTimestamp();
      expect(savedCursor, isNotNull);
      expect(savedCursor!.isAtSameMomentAs(now), isTrue);
    });

    test(
      '3. Transient network failure triggers bounded exponential backoff',
      () async {
        when(() => mockRemoteDataSource.sync(any())).thenAnswer(
          (_) async =>
              const Result.failure(NetworkFailure('Connection timed out')),
        );

        final result = await coordinator.synchronize(maxRetries: 3);

        expect(result.isFailure, isTrue);
        // 1 initial + 3 retries = 4 attempts
        verify(() => mockRemoteDataSource.sync(any())).called(4);

        // Backoff delays: 500ms * 2^(attempt-1): 500ms, 1000ms, 2000ms
        expect(recordedDelays.length, 3);
        expect(recordedDelays[0].inMilliseconds, 500);
        expect(recordedDelays[1].inMilliseconds, 1000);
        expect(recordedDelays[2].inMilliseconds, 2000);
      },
    );

    test(
      '4. Permanent 401 Unauthorized terminates immediately with zero retries',
      () async {
        when(() => mockRemoteDataSource.sync(any())).thenAnswer(
          (_) async =>
              const Result.failure(AuthFailure('Invalid or expired JWT token')),
        );

        final result = await coordinator.synchronize(maxRetries: 3);

        expect(result.isFailure, isTrue);
        expect((result as FailureResult).failure, isA<AuthFailure>());

        // Called only once, no retries
        verify(() => mockRemoteDataSource.sync(any())).called(1);
        expect(recordedDelays, isEmpty);
      },
    );

    test(
      '5. Pending mutations persist across simulated app restarts in SQLite',
      () async {
        await coordinator.queueMutation(
          entityId: 'task-restart-1',
          entityType: SyncEntityType.task,
          action: SyncAction.upsert,
          baseVersion: 1,
          payload: {'title': 'Survives Restart'},
        );

        // Simulate app restart by creating a new coordinator on same database
        final restartedCoordinator = SyncCoordinatorService(
          database: db,
          preferencesRepository: prefsRepo,
          remoteDataSource: mockRemoteDataSource,
        );

        final restoredMutations = await restartedCoordinator
            .getPendingMutations();
        expect(restoredMutations.length, 1);
        expect(restoredMutations.first.entityId, 'task-restart-1');
        expect(restoredMutations.first.payload['title'], 'Survives Restart');
      },
    );

    test(
      '6. Temporary failure retains the mutation and records the attempt',
      () async {
        final mutationId = await coordinator.queueMutation(
          entityId: 'task-retain-1',
          entityType: SyncEntityType.task,
          action: SyncAction.upsert,
          payload: {'title': 'Retain while offline'},
        );
        when(() => mockRemoteDataSource.sync(any())).thenAnswer(
          (_) async => const Result.failure(NetworkFailure('offline')),
        );

        final result = await coordinator.synchronize(maxRetries: 0);

        expect(result.isFailure, isTrue);
        final row = await (db.select(
          db.localSyncQueue,
        )..where((t) => t.id.equals(mutationId))).getSingle();
        expect(row.status, 'PENDING');
        expect(row.retryCount, 1);
        expect(row.lastAttemptAt, isNotNull);
      },
    );

    test('7. Durable lease prevents foreground and background coordinators competing', () async {
      final activeLeaseExpiresAt = DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 5))
          .microsecondsSinceEpoch;
      await prefsRepo.setString(
        'sync_coordinator_lease',
        '$activeLeaseExpiresAt:foreground-owner',
      );

      final competing = SyncCoordinatorService(
        database: db,
        preferencesRepository: prefsRepo,
        remoteDataSource: mockRemoteDataSource,
      );
      final secondResult = await competing.synchronize(maxRetries: 0);

      expect(secondResult.isFailure, isTrue);
      expect((secondResult as FailureResult).failure, isA<SyncBusyFailure>());

      await prefsRepo.remove('sync_coordinator_lease');
      when(() => mockRemoteDataSource.sync(any())).thenAnswer(
        (_) async => Result.success(
          SyncResponseDto(
            serverTimestamp: DateTime.now().toUtc(),
            applied: const [],
            conflicts: const [],
            deltas: const SyncDeltasDto(),
          ),
        ),
      );

      expect((await coordinator.synchronize(maxRetries: 0)).isSuccess, isTrue);
      verify(() => mockRemoteDataSource.sync(any())).called(1);
    });

    test('8. Ingests nested deltas (task -> template -> occurrence -> completion -> override)', () async {
      final now = DateTime.now().toUtc();
      final responseDto = SyncResponseDto(
        serverTimestamp: now,
        applied: [],
        conflicts: [],
        deltas: SyncDeltasDto(
          tasks: [
            {
              'id': 'task-full',
              'title': 'Full Cycle Task',
              'createdAt': now.toIso8601String(),
              'updatedAt': now.toIso8601String(),
            },
          ],
          scheduleTemplates: [
            {
              'id': 'tmpl-1',
              'taskId': 'task-full',
              'name': 'Morning focus',
              'dateKey': '2026-11-16',
              'startTime': '09:00',
              'endTime': '10:00',
              'daysOfWeek': [1, 2, 3],
              'timezone': 'UTC',
            },
          ],
          scheduleOccurrences: [
            {
              'id': 'occ-1',
              'templateId': 'tmpl-1',
              'scheduledDate': now.toIso8601String(),
              'status': 'COMPLETED',
            },
          ],
          completionRecords: [
            {
              'id': 'comp-1',
              'occurrenceId': 'occ-1',
              'completedAt': now.toIso8601String(),
            },
          ],
          overrideRecords: [
            {
              'id': 'over-1',
              'occurrenceId': 'occ-1',
              'taskId': 'task-full',
              'status': 'ACTIVE',
              'isEmergency': true,
              'reason': 'Emergency override test',
              'createdAt': now.toIso8601String(),
              'expiresAt': now
                  .add(const Duration(minutes: 15))
                  .toIso8601String(),
            },
          ],
        ),
      );

      when(() => mockRemoteDataSource.sync(any()))
          .thenAnswer((_) async => Result.success(responseDto));

      final result = await coordinator.synchronize();
      expect(result.isSuccess, isTrue);

      final occ = await (db.select(
        db.localScheduleOccurrences,
      )..where((t) => t.id.equals('occ-1'))).getSingleOrNull();
      expect(occ, isNotNull);
      expect(occ!.status, 'completed');
      final template = await (db.select(
        db.localScheduleTemplates,
      )..where((t) => t.id.equals('tmpl-1'))).getSingle();
      expect(template.name, 'Morning focus');
      expect(template.dateKey, '2026-11-16');

      final comp = await (db.select(
        db.localCompletionRecords,
      )..where((t) => t.id.equals('comp-1'))).getSingleOrNull();
      expect(comp, isNotNull);

      final over = await (db.select(
        db.localOverrideRecords,
      )..where((t) => t.id.equals('over-1'))).getSingleOrNull();
      expect(over, isNotNull);
      expect(over!.isEmergency, isTrue);
    });

    test('9. Persists MOVEMENT task targetStepCount and restrictedApps together cleanly on sync delta', () async {
      final now = DateTime.now().toUtc();
      final responseDto = SyncResponseDto(
        serverTimestamp: now,
        applied: [],
        conflicts: [],
        deltas: SyncDeltasDto(
          tasks: [
            {
              'id': 'task-move-sync-1',
              'title': 'Walk to Unlock Socials',
              'description': 'Synced movement + app restriction task',
              'taskType': 'MOVEMENT',
              'targetStepCount': 3000,
              'targetDurationMinutes': 45,
              'enforceWithTime': true,
              'allowedPackages': [
                'com.instagram.android',
                'com.youtube.android',
              ],
              'createdAt': now.toIso8601String(),
              'updatedAt': now.toIso8601String(),
            },
          ],
        ),
      );

      when(() => mockRemoteDataSource.sync(any()))
          .thenAnswer((_) async => Result.success(responseDto));

      final result = await coordinator.synchronize();
      expect(result.isSuccess, isTrue);

      final localTask = await (db.select(
        db.localTasks,
      )..where((t) => t.id.equals('task-move-sync-1'))).getSingleOrNull();

      expect(localTask, isNotNull);
      expect(localTask!.taskType, 'movement');
      expect(localTask.targetSteps, 3000);
      expect(localTask.durationMinutes, 45);
      expect(localTask.enforceWithTime, isTrue);
      expect(localTask.movementConfig, contains('3000'));
      expect(localTask.restrictedApps, contains('com.instagram.android'));
      expect(localTask.restrictedApps, contains('com.youtube.android'));
    });

    test('10. Complete task mutation and partial delta preserve enforcement fields', () async {
      final now = DateTime.utc(2026, 11, 16, 8);
      final task = TaskEntity(
        id: 'task-round-trip-1',
        title: 'Focus session',
        description: 'Keep selected apps blocked',
        taskType: TaskType.application,
        restrictedApps: const ['com.instagram.android', 'com.youtube.android'],
        permittedApps: const ['com.khanacademy.android'],
        templateId: 'template-round-trip-1',
        dateKey: '2026-11-16',
        startTime: '09:30',
        durationMinutes: 45,
        enforceWithTime: true,
        createdAt: now,
        updatedAt: now,
      );

      await db
          .into(db.localScheduleTemplates)
          .insert(
            LocalScheduleTemplatesCompanion.insert(
              id: 'template-round-trip-1',
              taskId: const Value('task-round-trip-1'),
              dateKey: const Value('2026-11-16'),
              startTime: '09:30',
              endTime: '10:15',
              recurrenceRules: '[1]',
              timezonePolicy: 'UTC',
            ),
          );
      final repository = LocalTaskRepositoryImpl(db, coordinator);
      await repository.createTask(task);

      final queued = await coordinator.getPendingMutations();
      expect(queued.single.payload['restrictedApps'], task.restrictedApps);
      expect(queued.single.payload['permittedApps'], task.permittedApps);
      expect(queued.single.payload['allowedPackages'], task.restrictedApps);
      expect(queued.single.payload['startTime'], '09:30');
      expect(queued.single.payload['enforceWithTime'], isTrue);

      when(() => mockRemoteDataSource.sync(any())).thenAnswer(
        (_) async => Result.success(
          SyncResponseDto(
            serverTimestamp: now,
            applied: [queued.single.id],
            deltas: SyncDeltasDto(
              tasks: [
                {
                  'id': task.id,
                  'title': task.title,
                  'taskType': 'APPLICATION',
                  'updatedAt': now
                      .add(const Duration(minutes: 1))
                      .toIso8601String(),
                },
              ],
            ),
          ),
        ),
      );

      final result = await coordinator.synchronize();
      expect(result.isSuccess, isTrue);

      final reloaded = await repository.getTaskById(task.id);
      expect(reloaded.restrictedApps, task.restrictedApps);
      expect(reloaded.permittedApps, task.permittedApps);
      expect(reloaded.templateId, task.templateId);
      expect(reloaded.startTime, task.startTime);
      expect(reloaded.durationMinutes, task.durationMinutes);
      expect(reloaded.enforceWithTime, isTrue);
    });

    test(
      '11. Explicit empty restrictedApps clears only that collection',
      () async {
        final now = DateTime.utc(2026, 11, 16, 8);
        final task = TaskEntity(
          id: 'task-explicit-clear-1',
          title: 'Clear restriction',
          description: '',
          taskType: TaskType.application,
          restrictedApps: const ['com.instagram.android'],
          templateId: 'template-explicit-clear-1',
          startTime: '10:00',
          durationMinutes: 30,
          enforceWithTime: true,
          createdAt: now,
          updatedAt: now,
        );
        await db
            .into(db.localScheduleTemplates)
            .insert(
              LocalScheduleTemplatesCompanion.insert(
                id: 'template-explicit-clear-1',
                taskId: const Value('task-explicit-clear-1'),
                startTime: '10:00',
                endTime: '10:30',
                recurrenceRules: '[1]',
                timezonePolicy: 'UTC',
              ),
            );
        await db.into(db.localTasks).insert(task.toCompanion());

        when(() => mockRemoteDataSource.sync(any())).thenAnswer(
          (_) async => Result.success(
            SyncResponseDto(
              serverTimestamp: now,
              deltas: SyncDeltasDto(
                tasks: [
                  {
                    'id': task.id,
                    'restrictedApps': <String>[],
                    'updatedAt': now
                        .add(const Duration(minutes: 1))
                        .toIso8601String(),
                  },
                ],
              ),
            ),
          ),
        );

        final result = await coordinator.synchronize();
        expect(result.isSuccess, isTrue);

        final reloaded = await (db.select(
          db.localTasks,
        )..where((row) => row.id.equals(task.id))).getSingle();
        expect(reloaded.restrictedApps, '[]');
        expect(reloaded.templateId, task.templateId);
        expect(reloaded.startTime, task.startTime);
        expect(reloaded.enforceWithTime, isTrue);
      },
    );

    test(
      '12. Batch-generated occurrences are queued as durable mutations',
      () async {
        final now = DateTime.utc(2026, 11, 16, 8);
        await db
            .into(db.localTasks)
            .insert(
              TaskEntity(
                id: 'task-batch-occurrence-1',
                title: 'Generated schedule task',
                description: '',
                taskType: TaskType.time,
                createdAt: now,
                updatedAt: now,
              ).toCompanion(),
            );
        final template = const ScheduleTemplateEntity(
          id: 'template-batch-occurrence-1',
          taskId: 'task-batch-occurrence-1',
          startTime: '09:00',
          endTime: '10:00',
          recurrenceRules: const [1, 2, 3],
          timezonePolicy: 'UTC',
        );
        await db.into(db.localScheduleTemplates).insert(template.toCompanion());
        final occurrence = ScheduleOccurrenceEntity(
          id: 'occurrence-batch-1',
          templateId: template.id,
          scheduledDate: DateTime.utc(2026, 11, 17),
        );

        final repository = LocalScheduleRepositoryImpl(db, coordinator);
        await repository.batchInsertOccurrences([occurrence]);

        final pending = await coordinator.getPendingMutations();
        expect(pending.single.entityType, SyncEntityType.scheduleOccurrence);
        expect(pending.single.entityId, occurrence.id);
        expect(pending.single.payload['templateId'], template.id);
        expect(pending.single.payload['scheduledDate'], '2026-11-17');
      },
    );
  });
}
