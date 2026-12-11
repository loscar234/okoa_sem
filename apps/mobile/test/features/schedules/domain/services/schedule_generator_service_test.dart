import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/services/schedule_generator_service.dart';

void main() {
  const service = ScheduleGeneratorService();

  const sampleTemplate = ScheduleTemplateEntity(
    id: 'test-template-1',
    taskId: 'test-task-1',
    startTime: '14:30',
    endTime: '16:00',
    recurrenceRules: [
      DateTime.monday,
      DateTime.wednesday,
      DateTime.friday,
    ], // 1, 3, 5
    timezonePolicy: 'Africa/Nairobi',
  );

  group('ScheduleGeneratorService Pure Logic Tests', () {
    test('a) Mon/Wed/Fri template generates the exact correct number of occurrences over a 14-day window, skipping Tue/Thu/Sat/Sun', () {
      // Monday Oct 19, 2026 to Sunday Nov 1, 2026 = exactly 14 calendar days (2 full weeks)
      final windowStart = DateTime(2026, 10, 19);
      final windowEnd = DateTime(2026, 11, 1);

      final occurrences = service.generateOccurrences(
        template: sampleTemplate,
        windowStart: windowStart,
        windowEnd: windowEnd,
      );

      // 3 days per week x 2 weeks = 6 occurrences
      expect(occurrences.length, equals(6));

      final expectedDates = [
        DateTime.utc(2026, 10, 19), // Mon
        DateTime.utc(2026, 10, 21), // Wed
        DateTime.utc(2026, 10, 23), // Fri
        DateTime.utc(2026, 10, 26), // Mon
        DateTime.utc(2026, 10, 28), // Wed
        DateTime.utc(2026, 10, 30), // Fri
      ];

      for (int i = 0; i < occurrences.length; i++) {
        final occ = occurrences[i];
        expect(occ.templateId, equals('test-template-1'));
        expect(occ.scheduledDate, equals(expectedDates[i]));
        expect([
          DateTime.monday,
          DateTime.wednesday,
          DateTime.friday,
        ], contains(occ.scheduledDate.weekday));
        // Confirm Tue, Thu, Sat, Sun are not present
        expect([
          DateTime.tuesday,
          DateTime.thursday,
          DateTime.saturday,
          DateTime.sunday,
        ], isNot(contains(occ.scheduledDate.weekday)));
      }
    });

    test('b) Re-running the generator with the same parameters produces the exact same deterministic IDs (Idempotency)', () {
      final windowStart = DateTime(2026, 10, 19);
      final windowEnd = DateTime(2026, 10, 25); // 1 week

      final run1 = service.generateOccurrences(
        template: sampleTemplate,
        windowStart: windowStart,
        windowEnd: windowEnd,
      );

      final run2 = service.generateOccurrences(
        template: sampleTemplate,
        windowStart: windowStart,
        windowEnd: windowEnd,
      );

      expect(run1.length, equals(3));
      expect(run2.length, equals(3));

      for (int i = 0; i < run1.length; i++) {
        expect(run1[i].id, equals(run2[i].id));
      }

      // Verify deterministic ID structure: "${template.id}_YYYYMMDD"
      expect(run1[0].id, equals('test-template-1_20261019'));
      expect(run1[1].id, equals('test-template-1_20261021'));
      expect(run1[2].id, equals('test-template-1_20261023'));
    });

    test('c) Time parsing correctly applies the time string to the specific date and converts to UTC', () {
      final windowStart = DateTime(2026, 10, 19);
      final windowEnd = DateTime(2026, 10, 19);

      final occurrences = service.generateOccurrences(
        template: sampleTemplate, // '14:30' to '16:00'
        windowStart: windowStart,
        windowEnd: windowEnd,
      );

      expect(occurrences.length, equals(1));
      final occ = occurrences.first;

      expect(occ.scheduledDate, equals(DateTime.utc(2026, 10, 19)));
      expect(occ.status, equals('pending'));

      // Africa/Nairobi local instants are UTC+3 on this date.
      expect(occ.actualStartTime, equals(DateTime.utc(2026, 10, 19, 11, 30)));
      expect(occ.actualEndTime, equals(DateTime.utc(2026, 10, 19, 13)));
      expect(occ.actualStartTime!.isUtc, isTrue);
      expect(occ.actualEndTime!.isUtc, isTrue);
    });

    test('returns empty list when template has no recurrence rules', () {
      final template = sampleTemplate.copyWith(recurrenceRules: const []);
      final occurrences = service.generateOccurrences(
        template: template,
        windowStart: DateTime(2026, 10, 19),
        windowEnd: DateTime(2026, 10, 25),
      );
      expect(occurrences, isEmpty);
    });

    test('returns empty list when windowEnd is before windowStart', () {
      final occurrences = service.generateOccurrences(
        template: sampleTemplate,
        windowStart: DateTime(2026, 10, 25),
        windowEnd: DateTime(2026, 10, 19),
      );
      expect(occurrences, isEmpty);
    });

    test(
      'retains the template timezone across a daylight-saving transition',
      () {
        const newYorkSundayTemplate = ScheduleTemplateEntity(
          id: 'new-york-template',
          taskId: 'test-task-1',
          startTime: '09:00',
          endTime: '10:00',
          recurrenceRules: [DateTime.sunday],
          timezonePolicy: 'America/New_York',
        );

        final occurrences = service.generateOccurrences(
          template: newYorkSundayTemplate,
          windowStart: DateTime.utc(2026, 3, 1, 12),
          windowEnd: DateTime.utc(2026, 3, 8, 20),
        );

        expect(occurrences, hasLength(2));
        expect(occurrences.map((occurrence) => occurrence.actualStartTime), [
          DateTime.utc(2026, 3, 1, 14),
          DateTime.utc(2026, 3, 8, 13),
        ]);
      },
    );
  });

  group('Drift SQLite Batch Insert & Idempotent insertOrIgnore Tests', () {
    test('batchInsertOccurrences with InsertMode.insertOrIgnore prevents duplicates and preserves existing modified records', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repository = LocalScheduleRepositoryImpl(db);

      final testDate = DateTime.utc(2026, 10, 19);

      // Insert prerequisite task and template
      await db
          .into(db.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: 'task-batch-1',
              title: 'Operating Systems Study',
              createdAt: testDate,
              updatedAt: testDate,
            ),
          );

      const template = ScheduleTemplateEntity(
        id: 'template-batch-1',
        taskId: 'task-batch-1',
        startTime: '09:00',
        endTime: '11:00',
        recurrenceRules: [DateTime.monday, DateTime.wednesday], // 1, 3
        timezonePolicy: 'UTC',
      );

      await repository.createRecurringSchedule(template);

      // Generate occurrences for a 1-week window: Mon Oct 19 and Wed Oct 21 (2 occurrences)
      final generatedOccurrences = service.generateOccurrences(
        template: template,
        windowStart: DateTime(2026, 10, 19),
        windowEnd: DateTime(2026, 10, 25),
      );

      expect(generatedOccurrences.length, equals(2));

      // Initial batch insert
      await repository.batchInsertOccurrences(generatedOccurrences);

      var persistedOccurrences = await db
          .select(db.localScheduleOccurrences)
          .get();
      expect(persistedOccurrences.length, equals(2));
      expect(persistedOccurrences.first.status, equals('pending'));

      // Simulate that user completed the Monday occurrence
      final mondayId = generatedOccurrences.first.id;
      await (db.update(
        db.localScheduleOccurrences,
      )..where((tbl) => tbl.id.equals(mondayId))).write(
        const LocalScheduleOccurrencesCompanion(
          status: drift.Value('completed'),
        ),
      );

      // Verify status changed to completed in DB
      var mondayRow = await (db.select(
        db.localScheduleOccurrences,
      )..where((tbl) => tbl.id.equals(mondayId))).getSingle();
      expect(mondayRow.status, equals('completed'));

      // Re-run batchInsertOccurrences with original occurrences (where Monday had status 'pending')
      // Must NOT throw collision error and must NOT overwrite the completed row
      await repository.batchInsertOccurrences(generatedOccurrences);

      persistedOccurrences = await db.select(db.localScheduleOccurrences).get();
      expect(persistedOccurrences.length, equals(2)); // No duplicates inserted

      mondayRow = await (db.select(
        db.localScheduleOccurrences,
      )..where((tbl) => tbl.id.equals(mondayId))).getSingle();
      // Crucial test: Existing status 'completed' was NOT overwritten back to 'pending'
      expect(mondayRow.status, equals('completed'));

      await db.close();
    });
  });
}
