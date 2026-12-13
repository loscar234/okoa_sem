import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/services/enforcement_policy_engine.dart';
import 'package:mobile/features/movement/data/movement_session_repository_impl.dart';
import 'package:mobile/features/movement/domain/entities/movement_checkpoint.dart';
import 'package:mobile/features/movement/domain/entities/movement_session_status.dart';
import 'package:mobile/features/movement/domain/entities/movement_task_configuration.dart';
import 'package:mobile/features/schedules/data/mappers/schedule_occurrence_mapper.dart';
import 'package:mobile/features/schedules/data/mappers/schedule_template_mapper.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/services/schedule_edit_service.dart';
import 'package:mobile/features/tasks/data/mappers/task_mapper.dart';
import 'package:mobile/features/tasks/domain/entities/completion_record_entity.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late PreferencesRepository preferences;
  late LocalMovementSessionRepositoryImpl movementRepo;
  late LocalScheduleRepositoryImpl scheduleRepo;
  late ScheduleEditService scheduleEditService;

  final baseDate = DateTime.utc(2026, 10, 20);

  setUp(() {
    timezone_data.initializeTimeZones();
    database = AppDatabase(NativeDatabase.memory());
    preferences = PreferencesRepositoryImpl(database);
    movementRepo = LocalMovementSessionRepositoryImpl(
      database: database,
      preferences: preferences,
    );
    scheduleRepo = LocalScheduleRepositoryImpl(database);
    scheduleEditService = ScheduleEditService(scheduleRepository: scheduleRepo);
  });

  tearDown(() async {
    await database.close();
  });

  /// Helper to insert a TaskEntity into SQLite
  Future<void> seedTask(TaskEntity task) async {
    await database.into(database.localTasks).insert(task.toCompanion());
  }

  /// Helper to insert a ScheduleTemplateEntity into SQLite
  Future<void> seedTemplate(ScheduleTemplateEntity template) async {
    await database
        .into(database.localScheduleTemplates)
        .insert(template.toCompanion());
  }

  /// Helper to insert a ScheduleOccurrenceEntity into SQLite
  Future<void> seedOccurrence(ScheduleOccurrenceEntity occurrence) async {
    await database
        .into(database.localScheduleOccurrences)
        .insert(occurrence.toCompanion());
  }

  group('Phase 9 — Task 7: Movement History & Scheduling Integration Tests', () {
    test('a) Successfully finishing a movement session updates both LocalScheduleOccurrences and LocalCompletionRecords atomically', () async {
      // 1. Seed movement task and scheduled occurrence
      final movementTask = TaskEntity(
        id: 'task-movement-walk-1',
        title: 'Daily Campus Walking',
        description: 'Reach 2000 steps around campus',
        taskType: TaskType.movement,
        movementConfig: const MovementTaskConfiguration(targetSteps: 2000),
        createdAt: baseDate,
        updatedAt: baseDate,
      );
      await seedTask(movementTask);

      final template = ScheduleTemplateEntity(
        id: 'tpl-movement-1',
        taskId: movementTask.id,
        startTime: '08:00',
        endTime: '09:00',
        recurrenceRules: const [1, 2, 3, 4, 5],
        timezonePolicy: 'Africa/Nairobi',
      );
      await seedTemplate(template);

      final occurrence = ScheduleOccurrenceEntity(
        id: 'occ-movement-1',
        templateId: template.id,
        scheduledDate: baseDate,
        actualStartTime: baseDate.add(const Duration(hours: 8)),
        status: 'pending',
      );
      await seedOccurrence(occurrence);

      // 2. Save an in-flight checkpoint
      final checkpoint = MovementCheckpoint(
        occurrenceId: occurrence.id,
        accumulatedSteps: 2050,
        baselineRawSteps: 1000,
        lastRawSteps: 3050,
        status: MovementSessionStatus.completed,
        updatedAt: baseDate.add(const Duration(hours: 8, minutes: 45)),
      );
      await movementRepo.saveCheckpoint(checkpoint);

      // Verify checkpoint exists before finalization
      final savedCheckpoint = await movementRepo.getCheckpoint(occurrence.id);
      expect(savedCheckpoint, isNotNull);
      expect(savedCheckpoint!.accumulatedSteps, 2050);

      // 3. Atomically record completion
      await movementRepo.recordCompletion(
        occurrenceId: occurrence.id,
        isVerifiedBySystem: true,
      );

      // 4. Verify LocalScheduleOccurrences status was updated to 'completed'
      final updatedOccurrence = await (database.select(
        database.localScheduleOccurrences,
      )..where((t) => t.id.equals(occurrence.id))).getSingle();

      expect(updatedOccurrence.status, 'completed');
      expect(updatedOccurrence.actualEndTime, isNotNull);

      // 5. Verify LocalCompletionRecords contains verified completion entry
      final completionRecords = await (database.select(
        database.localCompletionRecords,
      )..where((t) => t.occurrenceId.equals(occurrence.id))).get();

      expect(completionRecords.length, 1);
      final completion = completionRecords.first;
      expect(completion.occurrenceId, occurrence.id);
      expect(completion.status, 'completed');
      expect(completion.isVerifiedBySystem, isTrue);
      expect(completion.recordedAt, isNotNull);

      // 6. Verify domain model mapping via repository
      final domainRecord = await movementRepo.getCompletionRecord(
        occurrence.id,
      );
      expect(domainRecord, isNotNull);
      expect(domainRecord!.occurrenceId, occurrence.id);
      expect(domainRecord.status, CompletionStatus.completed);
      expect(domainRecord.isVerifiedBySystem, isTrue);
    });

    test('b) Re-running completion or recovering an interrupted session is idempotent and does not duplicate completion records', () async {
      // 1. Seed movement task and scheduled occurrence
      final movementTask = TaskEntity(
        id: 'task-movement-idempotent',
        title: 'Evening Jogging',
        description: 'Reach 3000 steps',
        taskType: TaskType.movement,
        movementConfig: const MovementTaskConfiguration(targetSteps: 3000),
        createdAt: baseDate,
        updatedAt: baseDate,
      );
      await seedTask(movementTask);

      final template = ScheduleTemplateEntity(
        id: 'tpl-movement-idempotent',
        taskId: movementTask.id,
        startTime: '17:00',
        endTime: '18:00',
        recurrenceRules: const [1, 2, 3, 4, 5],
        timezonePolicy: 'Africa/Nairobi',
      );
      await seedTemplate(template);

      final occurrence = ScheduleOccurrenceEntity(
        id: 'occ-movement-idempotent-1',
        templateId: template.id,
        scheduledDate: baseDate,
        actualStartTime: baseDate.add(const Duration(hours: 17)),
        status: 'pending',
      );
      await seedOccurrence(occurrence);

      // 2. First completion call
      await movementRepo.recordCompletion(
        occurrenceId: occurrence.id,
        isVerifiedBySystem: true,
      );

      final firstOccurrence = await (database.select(
        database.localScheduleOccurrences,
      )..where((t) => t.id.equals(occurrence.id))).getSingle();
      final initialActualEndTime = firstOccurrence.actualEndTime;
      expect(firstOccurrence.status, 'completed');
      expect(initialActualEndTime, isNotNull);

      final firstRecords = await (database.select(
        database.localCompletionRecords,
      )..where((t) => t.occurrenceId.equals(occurrence.id))).get();
      expect(firstRecords.length, 1);
      final initialRecordedAt = firstRecords.first.recordedAt;

      // 3. Re-run completion (simulate recovery event replay, reboot recovery, or duplicate controller trigger)
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await movementRepo.recordCompletion(
        occurrenceId: occurrence.id,
        isVerifiedBySystem: true,
      );

      // 4. Third completion attempt
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await movementRepo.recordCompletion(
        occurrenceId: occurrence.id,
        isVerifiedBySystem: true,
      );

      // 5. Assert idempotency: exactly 1 completion record remains in SQLite
      final allRecords = await (database.select(
        database.localCompletionRecords,
      )..where((t) => t.occurrenceId.equals(occurrence.id))).get();
      expect(allRecords.length, 1);
      expect(allRecords.first.recordedAt, initialRecordedAt);

      // 6. Assert occurrence status remains completed with preserved actualEndTime
      final finalOccurrence = await (database.select(
        database.localScheduleOccurrences,
      )..where((t) => t.id.equals(occurrence.id))).getSingle();
      expect(finalOccurrence.status, 'completed');
      expect(finalOccurrence.actualEndTime, initialActualEndTime);
    });

    test('c) Past completed movement sessions are preserved and unaffected by future schedule edits', () async {
      // 1. Seed movement task and template
      final movementTask = TaskEntity(
        id: 'task-movement-preserve',
        title: 'Morning Walk Routine',
        description: 'Daily morning exercise',
        taskType: TaskType.movement,
        movementConfig: const MovementTaskConfiguration(targetSteps: 2000),
        createdAt: baseDate,
        updatedAt: baseDate,
      );
      await seedTask(movementTask);

      final originalTemplate = ScheduleTemplateEntity(
        id: 'tpl-movement-preserve',
        taskId: movementTask.id,
        startTime: '07:00',
        endTime: '08:00',
        recurrenceRules: const [1, 2, 3, 4, 5, 6, 7],
        timezonePolicy: 'Africa/Nairobi',
      );
      await seedTemplate(originalTemplate);

      // 2. Seed past completed occurrence
      final pastDate = baseDate.subtract(const Duration(days: 1));
      final pastOccurrence = ScheduleOccurrenceEntity(
        id: 'occ-movement-past-completed',
        templateId: originalTemplate.id,
        scheduledDate: pastDate,
        actualStartTime: pastDate.add(const Duration(hours: 7)),
        status: 'pending',
      );
      await seedOccurrence(pastOccurrence);

      // Mark past occurrence completed
      await movementRepo.recordCompletion(
        occurrenceId: pastOccurrence.id,
        isVerifiedBySystem: true,
      );

      // 3. Seed future pending occurrences
      final futureDate1 = baseDate.add(const Duration(days: 1));
      final futureDate2 = baseDate.add(const Duration(days: 2));

      final futureOcc1 = ScheduleOccurrenceEntity(
        id: 'occ-movement-future-1',
        templateId: originalTemplate.id,
        scheduledDate: futureDate1,
        actualStartTime: futureDate1.add(const Duration(hours: 7)),
        actualEndTime: futureDate1.add(const Duration(hours: 8)),
        status: 'pending',
      );
      final futureOcc2 = ScheduleOccurrenceEntity(
        id: 'occ-movement-future-2',
        templateId: originalTemplate.id,
        scheduledDate: futureDate2,
        actualStartTime: futureDate2.add(const Duration(hours: 7)),
        actualEndTime: futureDate2.add(const Duration(hours: 8)),
        status: 'pending',
      );
      await seedOccurrence(futureOcc1);
      await seedOccurrence(futureOcc2);

      // 4. User edits schedule template: shifts time from 07:00 to 09:00 effective from baseDate
      final updatedTemplate = originalTemplate.copyWith(
        startTime: '09:00',
        endTime: '10:00',
      );

      await scheduleEditService.updateRecurringSchedule(
        updatedTemplate: updatedTemplate,
        effectiveFrom: baseDate,
        windowEnd: baseDate.add(const Duration(days: 3)),
      );

      // 5. Verify past completed occurrence was NOT deleted or modified
      final retrievedPastOcc = await (database.select(
        database.localScheduleOccurrences,
      )..where((t) => t.id.equals(pastOccurrence.id))).getSingleOrNull();

      expect(retrievedPastOcc, isNotNull);
      expect(retrievedPastOcc!.status, 'completed');
      expect(retrievedPastOcc.actualEndTime, isNotNull);

      // Verify past completion record is intact
      final pastCompletion = await movementRepo.getCompletionRecord(
        pastOccurrence.id,
      );
      expect(pastCompletion, isNotNull);
      expect(pastCompletion!.isVerifiedBySystem, isTrue);

      // 6. Verify old future pending occurrences were purged and replaced by new schedule
      final retrievedOldFuture1 = await (database.select(
        database.localScheduleOccurrences,
      )..where((t) => t.id.equals(futureOcc1.id))).getSingleOrNull();
      expect(retrievedOldFuture1, isNull);

      final remainingOccurrences = await (database.select(
        database.localScheduleOccurrences,
      )..where((t) => t.templateId.equals(originalTemplate.id))).get();

      // One past completed occurrence + newly generated occurrences with 09:00 start time
      expect(
        remainingOccurrences.any((o) => o.id == pastOccurrence.id),
        isTrue,
      );
      final newOccurrences = remainingOccurrences
          .where((o) => o.id != pastOccurrence.id)
          .toList();
      expect(newOccurrences.isNotEmpty, isTrue);
      for (final occ in newOccurrences) {
        final localStart = timezone.TZDateTime.from(
          occ.actualStartTime!,
          timezone.getLocation('Africa/Nairobi'),
        );
        expect(localStart.hour, 9);
        expect(occ.status, 'pending');
      }
    });

    test('d) Movement tasks respect movement-gated restrictions and strict precedence alongside application tasks', () async {
      // 1. Plain movement task without restricted apps
      final plainMovementTask = TaskEntity(
        id: 'task-movement-plain',
        templateId: 'tpl-movement-isolated',
        title: 'Campus Movement Goal',
        description: 'Step counting session',
        taskType: TaskType.movement,
        restrictedApps: const [],
        movementConfig: const MovementTaskConfiguration(targetSteps: 1500),
        createdAt: baseDate,
        updatedAt: baseDate,
      );

      final movementOccurrence = ScheduleOccurrenceEntity(
        id: 'occ-movement-isolated',
        templateId: 'tpl-movement-isolated',
        scheduledDate: baseDate,
        actualStartTime: baseDate.add(const Duration(hours: 10)),
        actualEndTime: baseDate.add(const Duration(hours: 11)),
        status: 'pending',
      );

      // 2. Plain movement-only schedule -> idle (no restrictedApps configured)
      final plainResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [movementOccurrence],
        relatedTasks: [plainMovementTask],
      );
      expect(plainResult.status, EnforcementStatus.idle);
      expect(plainResult.restrictedApps, isEmpty);

      // 3. Movement task WITH restrictedApps blocks when stationary & unlocks when moving
      final movementTask = plainMovementTask.copyWith(
        id: 'task-movement-restricted',
        restrictedApps: const ['com.instagram.android'],
      );

      final stationaryResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [movementOccurrence],
        relatedTasks: [movementTask],
        isMovementUnlockActive: false,
      );
      expect(stationaryResult.status, EnforcementStatus.active);
      expect(stationaryResult.restrictedApps, {'com.instagram.android'});

      // Completed movement task drops restriction permanently
      final completedMovementOccurrence = movementOccurrence.copyWith(
        status: 'completed',
      );
      final completedResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [completedMovementOccurrence],
        relatedTasks: [movementTask],
      );
      expect(completedResult.status, EnforcementStatus.idle);
      expect(completedResult.restrictedApps, isEmpty);

      // 4. Simultaneous coexistence: 1 Application task + 1 Movement-restricted task
      final appTask = TaskEntity(
        id: 'task-app-study',
        templateId: 'tpl-app-study',
        title: 'Deep Study Block',
        description: 'Focus session without social media distraction',
        taskType: TaskType.application,
        restrictedApps: const ['com.twitter.android', 'com.tiktok.android'],
        permittedApps: const ['com.anki.android'],
        createdAt: baseDate,
        updatedAt: baseDate,
      );

      final appOccurrence = ScheduleOccurrenceEntity(
        id: 'occ-app-study',
        templateId: 'tpl-app-study',
        scheduledDate: baseDate,
        actualStartTime: baseDate.add(const Duration(hours: 10)),
        actualEndTime: baseDate.add(const Duration(hours: 11)),
        status: 'pending',
      );

      final combinedStationary = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [movementOccurrence, appOccurrence],
        relatedTasks: [movementTask, appTask],
        isMovementUnlockActive: false,
      );
      expect(combinedStationary.status, EnforcementStatus.active);
      expect(
        combinedStationary.restrictedApps,
        containsAll([
          'com.twitter.android',
          'com.tiktok.android',
          'com.instagram.android',
        ]),
      );

      // While actively moving, R_move (Instagram) unlocks while R_strict stays enforced!
      final combinedMoving = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [movementOccurrence, appOccurrence],
        relatedTasks: [movementTask, appTask],
        isMovementUnlockActive: true,
      );
      expect(combinedMoving.status, EnforcementStatus.active);
      expect(
        combinedMoving.restrictedApps,
        containsAll(['com.twitter.android', 'com.tiktok.android']),
      );
      expect(
        combinedMoving.restrictedApps.contains('com.instagram.android'),
        isFalse,
      );
      expect(combinedMoving.permittedApps, contains('com.anki.android'));
    });
  });
}
