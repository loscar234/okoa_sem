import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late LocalScheduleRepositoryImpl repository;

  final targetDate = DateTime.utc(2026, 10, 20);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = LocalScheduleRepositoryImpl(database);
  });

  tearDown(() async {
    await database.close();
  });

  group('LocalScheduleRepositoryImpl.getOccurrencesForDate & getValidDailyPlan', () {
    test(
      'successfully returns active occurrences, ignores cancelled occurrences, '
      'ignores archived tasks, and orders chronologically by start time',
      () async {
        // 1. Insert an active task
        final activeTask = TaskEntity(
          id: 'task-active',
          title: 'Algorithms Revision',
          description: 'Dynamic programming study',
          taskType: TaskType.time,
          isArchived: false,
          createdAt: targetDate,
          updatedAt: targetDate,
        );
        await database
            .into(database.localTasks)
            .insert(
              LocalTasksCompanion.insert(
                id: activeTask.id,
                title: activeTask.title,
                description: Value(activeTask.description),
                isArchived: const Value(false),
                createdAt: activeTask.createdAt,
                updatedAt: activeTask.updatedAt,
              ),
            );

        // 2. Insert an archived task
        final archivedTask = TaskEntity(
          id: 'task-archived',
          title: 'Archived Coursework',
          description: 'Old course assignment',
          taskType: TaskType.time,
          isArchived: true,
          createdAt: targetDate,
          updatedAt: targetDate,
        );
        await database
            .into(database.localTasks)
            .insert(
              LocalTasksCompanion.insert(
                id: archivedTask.id,
                title: archivedTask.title,
                description: Value(archivedTask.description),
                isArchived: const Value(true),
                createdAt: archivedTask.createdAt,
                updatedAt: archivedTask.updatedAt,
              ),
            );

        // 3. Insert templates for both tasks
        const activeTemplate = ScheduleTemplateEntity(
          id: 'template-active',
          taskId: 'task-active',
          startTime: '09:00',
          endTime: '11:00',
          recurrenceRules: [2],
          timezonePolicy: 'UTC',
        );
        await repository.createRecurringSchedule(activeTemplate);

        const archivedTemplate = ScheduleTemplateEntity(
          id: 'template-archived',
          taskId: 'task-archived',
          startTime: '11:00',
          endTime: '12:00',
          recurrenceRules: [2],
          timezonePolicy: 'UTC',
        );
        await repository.createRecurringSchedule(archivedTemplate);

        // 4. Insert occurrences for targetDate:
        // a) Valid occurrence later in day (14:00 - 16:00) on active task
        final occLater = ScheduleOccurrenceEntity(
          id: 'occ-active-later',
          templateId: activeTemplate.id,
          scheduledDate: targetDate,
          actualStartTime: DateTime.utc(2026, 10, 20, 14, 0),
          actualEndTime: DateTime.utc(2026, 10, 20, 16, 0),
          status: 'pending',
        );

        // b) Valid occurrence earlier in day (09:00 - 11:00) on active task
        final occEarlier = ScheduleOccurrenceEntity(
          id: 'occ-active-earlier',
          templateId: activeTemplate.id,
          scheduledDate: targetDate,
          actualStartTime: DateTime.utc(2026, 10, 20, 9, 0),
          actualEndTime: DateTime.utc(2026, 10, 20, 11, 0),
          status: 'pending',
        );

        // c) Cancelled occurrence on active task (should be filtered out)
        final occCancelled = ScheduleOccurrenceEntity(
          id: 'occ-cancelled',
          templateId: activeTemplate.id,
          scheduledDate: targetDate,
          actualStartTime: DateTime.utc(2026, 10, 20, 12, 0),
          actualEndTime: DateTime.utc(2026, 10, 20, 13, 0),
          status: 'cancelled',
        );

        // d) Occurrence on archived task (should be filtered out)
        final occOnArchivedTask = ScheduleOccurrenceEntity(
          id: 'occ-archived-task',
          templateId: archivedTemplate.id,
          scheduledDate: targetDate,
          actualStartTime: DateTime.utc(2026, 10, 20, 11, 0),
          actualEndTime: DateTime.utc(2026, 10, 20, 12, 0),
          status: 'pending',
        );

        // e) Occurrence on a different date (should not match query)
        final occDifferentDate = ScheduleOccurrenceEntity(
          id: 'occ-different-date',
          templateId: activeTemplate.id,
          scheduledDate: DateTime.utc(2026, 10, 21),
          actualStartTime: DateTime.utc(2026, 10, 21, 9, 0),
          actualEndTime: DateTime.utc(2026, 10, 21, 11, 0),
          status: 'pending',
        );

        for (final occ in [
          occLater,
          occEarlier,
          occCancelled,
          occOnArchivedTask,
          occDifferentDate,
        ]) {
          await database
              .into(database.localScheduleOccurrences)
              .insert(
                LocalScheduleOccurrencesCompanion.insert(
                  id: occ.id,
                  templateId: occ.templateId,
                  scheduledDate: occ.scheduledDate,
                  actualStartTime: Value(occ.actualStartTime),
                  actualEndTime: Value(occ.actualEndTime),
                  status: Value(occ.status),
                ),
              );
        }

        // 5. Query for targetDate
        final results = await repository.getOccurrencesForDate(targetDate);

        // Assertions:
        // - Only 2 occurrences returned (occEarlier and occLater)
        // - Cancelled occurrence omitted
        // - Archived task occurrence omitted
        // - Different date occurrence omitted
        // - Sorted chronologically: occEarlier (09:00) before occLater (14:00)
        expect(results.length, equals(2));
        expect(results[0].id, equals('occ-active-earlier'));
        expect(results[1].id, equals('occ-active-later'));

        // Verify getValidDailyPlan returns matching results
        final dailyPlanResults = await repository.getValidDailyPlan(targetDate);
        expect(dailyPlanResults.length, equals(2));
        expect(dailyPlanResults[0].id, equals('occ-active-earlier'));
        expect(dailyPlanResults[1].id, equals('occ-active-later'));
      },
    );

    test('returns empty list when date has no scheduled occurrences', () async {
      final results = await repository.getOccurrencesForDate(
        DateTime.utc(2026, 12, 31),
      );
      expect(results, isEmpty);
    });
  });

  group('LocalScheduleRepositoryImpl timezone preservation', () {
    test(
      'keeps the original timezone when a recurring template is edited',
      () async {
        await database
            .into(database.localTasks)
            .insert(
              LocalTasksCompanion.insert(
                id: 'timezone-task',
                title: 'Timezone task',
                createdAt: targetDate,
                updatedAt: targetDate,
              ),
            );
        const originalTemplate = ScheduleTemplateEntity(
          id: 'timezone-template',
          taskId: 'timezone-task',
          startTime: '09:00',
          endTime: '10:00',
          recurrenceRules: [DateTime.monday],
          timezonePolicy: 'Africa/Nairobi',
        );
        await repository.createRecurringSchedule(originalTemplate);

        await repository.updateRecurringSchedule(
          originalTemplate.copyWith(
            startTime: '10:00',
            endTime: '11:00',
            timezonePolicy: 'America/New_York',
          ),
        );

        final savedTemplate = await repository.getTemplateById(
          originalTemplate.id,
        );
        expect(savedTemplate.startTime, '10:00');
        expect(savedTemplate.timezonePolicy, 'Africa/Nairobi');
      },
    );

    test(
      'keeps an unknown timezone unknown when a legacy template is edited',
      () async {
        await database
            .into(database.localTasks)
            .insert(
              LocalTasksCompanion.insert(
                id: 'legacy-timezone-task',
                title: 'Legacy timezone task',
                createdAt: targetDate,
                updatedAt: targetDate,
              ),
            );
        const legacyTemplate = ScheduleTemplateEntity(
          id: 'legacy-timezone-template',
          taskId: 'legacy-timezone-task',
          startTime: '09:00',
          endTime: '10:00',
          recurrenceRules: [DateTime.monday],
          timezonePolicy: '',
        );
        await repository.createRecurringSchedule(legacyTemplate);

        await repository.updateRecurringSchedule(
          legacyTemplate.copyWith(timezonePolicy: 'America/New_York'),
        );

        final savedTemplate = await repository.getTemplateById(
          legacyTemplate.id,
        );
        expect(savedTemplate.timezonePolicy, isEmpty);
      },
    );
  });
}
