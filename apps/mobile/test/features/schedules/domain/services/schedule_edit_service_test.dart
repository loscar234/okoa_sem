import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/schedules/domain/services/schedule_edit_service.dart';
import 'package:mobile/features/schedules/domain/services/schedule_generator_service.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockScheduleGeneratorService extends Mock
    implements ScheduleGeneratorService {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const ScheduleTemplateEntity(
        id: 'fallback-template',
        taskId: 'fallback-task',
        startTime: '08:00',
        endTime: '10:00',
        recurrenceRules: [1],
        timezonePolicy: 'UTC',
      ),
    );
  });

  group('ScheduleEditService Unit Tests', () {
    late MockScheduleRepository mockRepo;
    late MockScheduleGeneratorService mockGenerator;
    late ScheduleEditService service;

    const initialTemplate = ScheduleTemplateEntity(
      id: 'template-edit-1',
      taskId: 'task-edit-1',
      startTime: '09:00',
      endTime: '11:00',
      recurrenceRules: [DateTime.monday],
      timezonePolicy: 'UTC',
    );

    setUp(() {
      mockRepo = MockScheduleRepository();
      mockGenerator = MockScheduleGeneratorService();
      service = ScheduleEditService(
        scheduleRepository: mockRepo,
        generatorService: mockGenerator,
      );

      when(() => mockRepo.updateRecurringSchedule(any()))
          .thenAnswer((_) async {});
      when(() => mockRepo.getTemplateById(any()))
          .thenAnswer((_) async => initialTemplate);
      when(() => mockRepo.deletePendingFutureOccurrences(any(), any()))
          .thenAnswer((_) async {});
      when(() => mockRepo.batchInsertOccurrences(any()))
          .thenAnswer((_) async {});
    });

    test('orchestrates template update, future occurrence deletion, and regeneration', () async {
      final effectiveDate = DateTime.utc(2026, 10, 19);
      final windowEnd = DateTime.utc(2026, 10, 26);

      final regeneratedOcc = ScheduleOccurrenceEntity(
        id: 'template-edit-1_20261023',
        templateId: initialTemplate.id,
        scheduledDate: DateTime.utc(2026, 10, 23),
        status: 'pending',
      );

      when(
        () => mockGenerator.generateOccurrences(
          template: any(named: 'template'),
          windowStart: any(named: 'windowStart'),
          windowEnd: any(named: 'windowEnd'),
        ),
      ).thenReturn([regeneratedOcc]);

      final updatedTemplate = initialTemplate.copyWith(
        recurrenceRules: [DateTime.friday],
      );

      await service.updateRecurringSchedule(
        updatedTemplate: updatedTemplate,
        effectiveFrom: effectiveDate,
        windowEnd: windowEnd,
      );

      verify(() => mockRepo.updateRecurringSchedule(updatedTemplate)).called(1);
      verify(
        () => mockRepo.deletePendingFutureOccurrences(
          updatedTemplate.id,
          effectiveDate,
        ),
      ).called(1);
      verify(
        () => mockGenerator.generateOccurrences(
          template: updatedTemplate,
          windowStart: effectiveDate,
          windowEnd: windowEnd,
        ),
      ).called(1);
      verify(() => mockRepo.batchInsertOccurrences([regeneratedOcc])).called(1);
    });

    test('preserves the original timezone when editing a template', () async {
      when(
        () => mockGenerator.generateOccurrences(
          template: any(named: 'template'),
          windowStart: any(named: 'windowStart'),
          windowEnd: any(named: 'windowEnd'),
        ),
      ).thenReturn([]);
      final editedTemplate = initialTemplate.copyWith(
        startTime: '10:00',
        endTime: '12:00',
        timezonePolicy: 'America/New_York',
      );

      await service.updateRecurringSchedule(
        updatedTemplate: editedTemplate,
        effectiveFrom: DateTime.utc(2026, 10, 19),
        windowEnd: DateTime.utc(2026, 10, 26),
      );

      final capturedTemplate =
          verify(() => mockRepo.updateRecurringSchedule(captureAny()))
                  .captured
                  .single
              as ScheduleTemplateEntity;
      expect(capturedTemplate.timezonePolicy, 'UTC');
      verify(
        () => mockGenerator.generateOccurrences(
          template: capturedTemplate,
          windowStart: any(named: 'windowStart'),
          windowEnd: any(named: 'windowEnd'),
        ),
      ).called(1);
    });
  });

  group('Drift SQLite Schedule Edits & History Immutability Tests', () {
    test('b) Updating a template deletes future pending occurrences but ignores past and completed ones', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repository = LocalScheduleRepositoryImpl(db);
      final editService = ScheduleEditService(scheduleRepository: repository);

      final testDate = DateTime.utc(2026, 10, 10);

      // Pre-populate task and initial template
      await db
          .into(db.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: 'task-hist-1',
              title: 'Data Structures',
              createdAt: testDate,
              updatedAt: testDate,
            ),
          );

      const template = ScheduleTemplateEntity(
        id: 'template-hist-1',
        taskId: 'task-hist-1',
        startTime: '08:00',
        endTime: '10:00',
        recurrenceRules: [DateTime.monday, DateTime.wednesday], // Mon, Wed
        timezonePolicy: 'UTC',
      );

      await repository.createRecurringSchedule(template);

      // Define historical and future dates relative to cutoff: Oct 19, 2026 (Monday)
      final pastDate = DateTime.utc(2026, 10, 14); // Past Wednesday
      final futureDate = DateTime.utc(2026, 10, 21); // Future Wednesday

      // 1. Past completed occurrence
      final pastCompletedOcc = ScheduleOccurrenceEntity(
        id: 'occ-past-completed',
        templateId: 'template-hist-1',
        scheduledDate: pastDate,
        status: 'completed',
      );

      // 2. Past pending occurrence (student missed it, but past log is retained)
      final pastPendingOcc = ScheduleOccurrenceEntity(
        id: 'occ-past-pending',
        templateId: 'template-hist-1',
        scheduledDate: pastDate,
        status: 'pending',
      );

      // 3. Future completed occurrence (completed in advance)
      final futureCompletedOcc = ScheduleOccurrenceEntity(
        id: 'occ-future-completed',
        templateId: 'template-hist-1',
        scheduledDate: futureDate,
        status: 'completed',
      );

      // 4. Future pending occurrence (eligible for replacement on schedule edit)
      final futurePendingOcc = ScheduleOccurrenceEntity(
        id: 'occ-future-pending',
        templateId: 'template-hist-1',
        scheduledDate: futureDate,
        status: 'pending',
      );

      await repository.batchInsertOccurrences([
        pastCompletedOcc,
        pastPendingOcc,
        futureCompletedOcc,
        futurePendingOcc,
      ]);

      var allOccs = await db.select(db.localScheduleOccurrences).get();
      expect(allOccs.length, equals(4));

      // Edit schedule: Change recurrence from Mon/Wed to Friday ONLY
      // Effective from Oct 19, 2026 forward for a 1-week window
      final updatedTemplate = template.copyWith(
        recurrenceRules: [DateTime.friday], // Oct 23 is Friday
      );

      await editService.updateRecurringSchedule(
        updatedTemplate: updatedTemplate,
        effectiveFrom: DateTime.utc(2026, 10, 19),
        windowEnd: DateTime.utc(2026, 10, 25),
      );

      allOccs = await db.select(db.localScheduleOccurrences).get();

      // 1. Past completed occurrence is PRESERVED
      expect(allOccs.any((o) => o.id == 'occ-past-completed'), isTrue);

      // 2. Past pending occurrence is PRESERVED (past occurrences are immutable)
      expect(allOccs.any((o) => o.id == 'occ-past-pending'), isTrue);

      // 3. Future completed occurrence is PRESERVED (completed sessions are immutable)
      expect(allOccs.any((o) => o.id == 'occ-future-completed'), isTrue);

      // 4. Future pending occurrence was DELETED
      expect(allOccs.any((o) => o.id == 'occ-future-pending'), isFalse);

      // 5. Newly generated Friday occurrence was INSERTED
      const fridayOccId = 'template-hist-1_20261023';
      expect(allOccs.any((o) => o.id == fridayOccId), isTrue);

      await db.close();
    });

    test('c) Archiving a task halts future generation and deletes future pending occurrences', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repository = LocalScheduleRepositoryImpl(db);

      final testDate = DateTime.utc(2026, 10, 10);

      await db
          .into(db.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: 'task-archive-test',
              title: 'Architecture Lab',
              createdAt: testDate,
              updatedAt: testDate,
            ),
          );

      const template = ScheduleTemplateEntity(
        id: 'template-archive-test',
        taskId: 'task-archive-test',
        startTime: '08:00',
        endTime: '10:00',
        recurrenceRules: [DateTime.monday],
        timezonePolicy: 'UTC',
      );

      await repository.createRecurringSchedule(template);

      // Add 1 past occurrence and 1 future pending occurrence
      final pastOcc = ScheduleOccurrenceEntity(
        id: 'archive-past',
        templateId: 'template-archive-test',
        scheduledDate: DateTime.utc(2026, 10, 12),
        status: 'completed',
      );

      final futureOcc = ScheduleOccurrenceEntity(
        id: 'archive-future',
        templateId: 'template-archive-test',
        scheduledDate: DateTime.utc(2026, 10, 26),
        status: 'pending',
      );

      await repository.batchInsertOccurrences([pastOcc, futureOcc]);

      var occurrences = await db.select(db.localScheduleOccurrences).get();
      expect(occurrences.length, equals(2));

      // Purge future occurrences when archiving task on Oct 19, 2026
      await repository.deletePendingFutureOccurrencesForTask(
        'task-archive-test',
        DateTime.utc(2026, 10, 19),
      );

      occurrences = await db.select(db.localScheduleOccurrences).get();

      // Past record survived
      expect(occurrences.length, equals(1));
      expect(occurrences.first.id, equals('archive-past'));
      // Future pending was purged
      expect(occurrences.any((o) => o.id == 'archive-future'), isFalse);

      await db.close();
    });
  });
}
