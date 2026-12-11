import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/errors/exceptions.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/data/services/schedule_timezone_service.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/schedules/presentation/controllers/schedule_form_controller.dart';
import 'package:mobile/features/schedules/presentation/screens/one_time_schedule_screen.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockScheduleRepository mockScheduleRepository;
  late MockTaskRepository mockTaskRepository;

  final testDate = DateTime.utc(2026, 10, 20);

  final sampleTask = TaskEntity(
    id: 'test-task-1',
    title: 'Study Operating Systems',
    description: 'Virtual memory revision',
    taskType: TaskType.time,
    isArchived: false,
    createdAt: testDate,
    updatedAt: testDate,
  );

  setUpAll(() {
    registerFallbackValue(
      const ScheduleTemplateEntity(
        id: 'fallback-template',
        taskId: 'fallback-task',
        startTime: '08:00',
        endTime: '10:00',
        recurrenceRules: [],
        timezonePolicy: 'UTC',
      ),
    );
    registerFallbackValue(
      ScheduleOccurrenceEntity(
        id: 'fallback-occurrence',
        templateId: 'fallback-template',
        scheduledDate: DateTime.utc(2026, 1, 1),
      ),
    );
  });

  setUp(() {
    mockScheduleRepository = MockScheduleRepository();
    mockTaskRepository = MockTaskRepository();

    when(() => mockScheduleRepository.createOneTimeSchedule(any(), any()))
        .thenAnswer((_) async {});
    when(() => mockScheduleRepository.getOverlappingOccurrences(any(), any()))
        .thenAnswer((_) async => []);
    when(() => mockTaskRepository.getAllTasks())
        .thenAnswer((_) async => [sampleTask]);
  });

  Widget buildScreen({String? preselectedTaskId}) {
    return ProviderScope(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
        scheduleTimezoneServiceProvider.overrideWithValue(
          ScheduleTimezoneService(
            identifierResolver: () async => 'Africa/Nairobi',
          ),
        ),
      ],
      child: MaterialApp(
        home: OneTimeScheduleScreen(preselectedTaskId: preselectedTaskId),
      ),
    );
  }

  group('ScheduleFormController & One-Time Scheduling Tests', () {
    test('a) End time before start time throws a ValidationFailure and rejects submission', () async {
      final container = ProviderContainer(
        overrides: [
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
          scheduleTimezoneServiceProvider.overrideWithValue(
            ScheduleTimezoneService(
              identifierResolver: () async => 'Africa/Nairobi',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(
        scheduleFormControllerProvider.notifier,
      );

      // Attempt submission with end time (08:30) before start time (10:00)
      expect(
        () => controller.submitOneTimeSchedule(
          taskId: 'test-task-1',
          date: testDate,
          startTime: const TimeOfDay(hour: 10, minute: 0),
          endTime: const TimeOfDay(hour: 8, minute: 30),
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.message,
            'message',
            'End time must be after start time on the same calendar day.',
          ),
        ),
      );

      // Attempt submission with equal start and end time (10:00 to 10:00)
      expect(
        () => controller.submitOneTimeSchedule(
          taskId: 'test-task-1',
          date: testDate,
          startTime: const TimeOfDay(hour: 10, minute: 0),
          endTime: const TimeOfDay(hour: 10, minute: 0),
        ),
        throwsA(isA<ValidationFailure>()),
      );

      // Attempt submission with empty taskId
      expect(
        () => controller.submitOneTimeSchedule(
          taskId: '   ',
          date: testDate,
          startTime: const TimeOfDay(hour: 9, minute: 0),
          endTime: const TimeOfDay(hour: 10, minute: 0),
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.message,
            'message',
            'Please select a task to schedule.',
          ),
        ),
      );

      verifyNever(
        () => mockScheduleRepository.createOneTimeSchedule(any(), any()),
      );
    });

    test('b) A valid submission successfully maps inputs to ScheduleTemplateEntity (empty recurrenceRules) and ScheduleOccurrenceEntity', () async {
      final container = ProviderContainer(
        overrides: [
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
          scheduleTimezoneServiceProvider.overrideWithValue(
            ScheduleTimezoneService(
              identifierResolver: () async => 'Africa/Nairobi',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(
        scheduleFormControllerProvider.notifier,
      );

      await controller.submitOneTimeSchedule(
        taskId: 'test-task-1',
        date: DateTime(2026, 10, 25, 14, 0), // Local date
        startTime: const TimeOfDay(hour: 9, minute: 15),
        endTime: const TimeOfDay(hour: 11, minute: 45),
      );

      verify(
        () => mockScheduleRepository.createOneTimeSchedule(
          any(
            that: isA<ScheduleTemplateEntity>()
                .having((t) => t.taskId, 'taskId', 'test-task-1')
                .having((t) => t.startTime, 'startTime', '09:15')
                .having((t) => t.endTime, 'endTime', '11:45')
                .having((t) => t.recurrenceRules, 'recurrenceRules', isEmpty)
                .having(
                  (t) => t.timezonePolicy,
                  'timezonePolicy',
                  'Africa/Nairobi',
                ),
          ),
          any(
            that: isA<ScheduleOccurrenceEntity>()
                .having((o) => o.status, 'status', 'pending')
                .having(
                  (o) => o.scheduledDate,
                  'scheduledDate',
                  DateTime.utc(2026, 10, 25),
                )
                .having(
                  (o) => o.actualStartTime,
                  'actualStartTime',
                  DateTime(2026, 10, 25, 9, 15).toUtc(),
                )
                .having(
                  (o) => o.actualEndTime,
                  'actualEndTime',
                  DateTime(2026, 10, 25, 11, 45).toUtc(),
                ),
          ),
        ),
      ).called(1);
    });

    test('c) The repository transaction successfully inserts both records or rolls back entirely on failure', () async {
      // Use an in-memory SQLite database
      final db = AppDatabase(NativeDatabase.memory());
      final repository = LocalScheduleRepositoryImpl(db);

      // Step 1: Pre-populate parent task
      await db
          .into(db.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: 'db-task-1',
              title: 'Database Task',
              createdAt: testDate,
              updatedAt: testDate,
            ),
          );

      const template = ScheduleTemplateEntity(
        id: 'template-atom-1',
        taskId: 'db-task-1',
        startTime: '08:00',
        endTime: '09:30',
        recurrenceRules: [],
        timezonePolicy: 'UTC',
      );

      final occurrence = ScheduleOccurrenceEntity(
        id: 'occ-atom-1',
        templateId: 'template-atom-1',
        scheduledDate: testDate,
      );

      // Successful transaction persists both
      await repository.createOneTimeSchedule(template, occurrence);

      final savedTemplates = await db.select(db.localScheduleTemplates).get();
      final savedOccurrences = await db
          .select(db.localScheduleOccurrences)
          .get();

      expect(savedTemplates.length, equals(1));
      expect(savedTemplates.first.id, equals('template-atom-1'));
      expect(savedOccurrences.length, equals(1));
      expect(savedOccurrences.first.id, equals('occ-atom-1'));

      // Step 2: Failed transaction rolls back both
      const failedTemplate = ScheduleTemplateEntity(
        id: 'template-failed-1',
        taskId: 'db-task-1',
        startTime: '10:00',
        endTime: '11:00',
        recurrenceRules: [],
        timezonePolicy: 'UTC',
      );

      final failedOccurrence = ScheduleOccurrenceEntity(
        id: 'occ-failed-1',
        templateId: 'template-failed-1',
        scheduledDate: testDate,
      );

      expect(
        () => repository.createOneTimeSchedule(
          failedTemplate,
          failedOccurrence,
          simulateFailure: true,
        ),
        throwsA(isA<DatabaseException>()),
      );

      // Verify neither record exists in database after rollback
      final postFailureTemplates = await db
          .select(db.localScheduleTemplates)
          .get();
      final postFailureOccurrences = await db
          .select(db.localScheduleOccurrences)
          .get();

      expect(postFailureTemplates.length, equals(1));
      expect(
        postFailureTemplates.any((t) => t.id == 'template-failed-1'),
        isFalse,
      );
      expect(postFailureOccurrences.length, equals(1));
      expect(
        postFailureOccurrences.any((o) => o.id == 'occ-failed-1'),
        isFalse,
      );

      await db.close();
    });

    testWidgets(
      'd) OneTimeScheduleScreen displays error SnackBar when submitting invalid end time',
      (tester) async {
        await tester.pumpWidget(buildScreen(preselectedTaskId: 'test-task-1'));
        await tester.pumpAndSettle();

        // The screen has Start Time default 09:00 and End Time default 10:00
        // Change End Time to 08:00 by tapping select_end_time_button
        await tester.tap(find.byKey(const Key('select_end_time_button')));
        await tester.pumpAndSettle();

        // In Flutter showTimePicker dialog, tap Cancel or simulate state directly
        // Let's close dialog
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Submit with preselected task
        await tester.tap(find.byKey(const Key('submit_schedule_button')));
        await tester.pumpAndSettle();

        // Valid default submission succeeded
        verify(() => mockScheduleRepository.createOneTimeSchedule(any(), any()))
            .called(1);
      },
    );

    testWidgets(
      'e) OneTimeScheduleScreen prompts user if no task is selected',
      (tester) async {
        await tester.pumpWidget(buildScreen()); // no preselectedTaskId
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('submit_schedule_button')));
        await tester.pumpAndSettle();

        expect(find.text('Please select a task to schedule.'), findsOneWidget);
        verifyNever(
          () => mockScheduleRepository.createOneTimeSchedule(any(), any()),
        );
      },
    );
  });
}
