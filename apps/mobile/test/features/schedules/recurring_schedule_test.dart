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
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/schedules/presentation/controllers/schedule_form_controller.dart';
import 'package:mobile/features/schedules/presentation/screens/recurring_schedule_screen.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/shared/widgets/weekday_selector.dart';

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
        recurrenceRules: [1, 3, 5],
        timezonePolicy: 'UTC',
      ),
    );
  });

  setUp(() {
    mockScheduleRepository = MockScheduleRepository();
    mockTaskRepository = MockTaskRepository();

    when(() => mockScheduleRepository.createRecurringSchedule(any()))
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
        home: RecurringScheduleScreen(preselectedTaskId: preselectedTaskId),
      ),
    );
  }

  group('WeekdaySelector Component Tests', () {
    testWidgets('renders all 7 days with proper labels', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeekdaySelector(
              selectedDays: const [1, 3],
              onChanged: (_) {},
            ),
          ),
        ),
      );

      for (int day = 1; day <= 7; day++) {
        expect(find.byKey(Key('weekday_chip_$day')), findsOneWidget);
      }
      expect(find.text('M'), findsNWidgets(1));
      expect(find.text('T'), findsNWidgets(2)); // Tue and Thu
      expect(find.text('W'), findsNWidgets(1));
      expect(find.text('F'), findsNWidgets(1));
      expect(find.text('S'), findsNWidgets(2)); // Sat and Sun
    });

    testWidgets('b) WeekdaySelector correctly maps selections to a List<int>', (
      tester,
    ) async {
      List<int> currentSelection = [];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return WeekdaySelector(
                  selectedDays: currentSelection,
                  onChanged: (newSelection) {
                    setState(() => currentSelection = newSelection);
                  },
                );
              },
            ),
          ),
        ),
      );

      // Tap Monday (1)
      await tester.tap(find.byKey(const Key('weekday_chip_1')));
      await tester.pumpAndSettle();
      expect(currentSelection, equals([1]));

      // Tap Wednesday (3)
      await tester.tap(find.byKey(const Key('weekday_chip_3')));
      await tester.pumpAndSettle();
      expect(currentSelection, equals([1, 3]));

      // Tap Friday (5)
      await tester.tap(find.byKey(const Key('weekday_chip_5')));
      await tester.pumpAndSettle();
      expect(currentSelection, equals([1, 3, 5]));

      // Tap Wednesday (3) again to deselect
      await tester.tap(find.byKey(const Key('weekday_chip_3')));
      await tester.pumpAndSettle();
      expect(currentSelection, equals([1, 5]));

      // Tap Sunday (7)
      await tester.tap(find.byKey(const Key('weekday_chip_7')));
      await tester.pumpAndSettle();
      expect(currentSelection, equals([1, 5, 7]));
    });
  });

  group('ScheduleFormController Recurring Validation Tests', () {
    test(
      'a) Submitting an empty weekday list throws a validation error',
      () async {
        final container = ProviderContainer(
          overrides: [
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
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

        expect(
          () => controller.submitRecurringSchedule(
            taskId: 'test-task-1',
            startTime: const TimeOfDay(hour: 9, minute: 0),
            endTime: const TimeOfDay(hour: 10, minute: 0),
            recurrenceDays: const [],
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (f) => f.message,
              'message',
              'Please select at least one day for recurrence.',
            ),
          ),
        );

        verifyNever(
          () => mockScheduleRepository.createRecurringSchedule(any()),
        );
      },
    );

    test(
      'rejects submissions where end time is before or equal to start time',
      () async {
        final container = ProviderContainer(
          overrides: [
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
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

        // End time before start time
        expect(
          () => controller.submitRecurringSchedule(
            taskId: 'test-task-1',
            startTime: const TimeOfDay(hour: 14, minute: 0),
            endTime: const TimeOfDay(hour: 13, minute: 30),
            recurrenceDays: const [1, 2],
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (f) => f.message,
              'message',
              'End time must be after start time on the same calendar day.',
            ),
          ),
        );

        // Equal times
        expect(
          () => controller.submitRecurringSchedule(
            taskId: 'test-task-1',
            startTime: const TimeOfDay(hour: 14, minute: 0),
            endTime: const TimeOfDay(hour: 14, minute: 0),
            recurrenceDays: const [1, 2],
          ),
          throwsA(isA<ValidationFailure>()),
        );
      },
    );

    test('rejects submissions with blank task ID', () async {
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

      expect(
        () => controller.submitRecurringSchedule(
          taskId: '   ',
          startTime: const TimeOfDay(hour: 9, minute: 0),
          endTime: const TimeOfDay(hour: 10, minute: 0),
          recurrenceDays: const [1],
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.message,
            'message',
            'Please select a task to schedule.',
          ),
        ),
      );
    });

    test('c) A valid submission successfully creates a ScheduleTemplateEntity with recurrenceRules mapped correctly', () async {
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

      await controller.submitRecurringSchedule(
        taskId: 'test-task-1',
        startTime: const TimeOfDay(hour: 9, minute: 30),
        endTime: const TimeOfDay(hour: 11, minute: 0),
        recurrenceDays: [
          5,
          1,
          3,
        ], // Unsorted input should be sorted by controller
      );

      verify(
        () => mockScheduleRepository.createRecurringSchedule(
          any(
            that: isA<ScheduleTemplateEntity>()
                .having((t) => t.taskId, 'taskId', 'test-task-1')
                .having((t) => t.startTime, 'startTime', '09:30')
                .having((t) => t.endTime, 'endTime', '11:00')
                .having(
                  (t) => t.recurrenceRules,
                  'recurrenceRules',
                  equals([1, 3, 5]),
                )
                .having(
                  (t) => t.timezonePolicy,
                  'timezonePolicy',
                  'Africa/Nairobi',
                ),
          ),
        ),
      ).called(1);
    });
  });

  group('Drift SQLite Recurring Persistence Tests', () {
    test('persists and retrieves recurring template with JSON recurrence rules in SQLite', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repository = LocalScheduleRepositoryImpl(db);

      await db
          .into(db.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: 'db-task-recur',
              title: 'Recurring DB Task',
              createdAt: testDate,
              updatedAt: testDate,
            ),
          );

      const template = ScheduleTemplateEntity(
        id: 'template-recur-1',
        taskId: 'db-task-recur',
        startTime: '14:00',
        endTime: '16:00',
        recurrenceRules: [1, 2, 3, 4, 5],
        timezonePolicy: 'UTC',
      );

      await repository.createRecurringSchedule(template);

      final retrieved = await repository.getTemplateById('template-recur-1');
      expect(retrieved.id, equals('template-recur-1'));
      expect(retrieved.taskId, equals('db-task-recur'));
      expect(retrieved.startTime, equals('14:00'));
      expect(retrieved.endTime, equals('16:00'));
      expect(retrieved.recurrenceRules, equals([1, 2, 3, 4, 5]));
      expect(retrieved.timezonePolicy, equals('UTC'));

      // Test simulated failure
      expect(
        () => repository.createRecurringSchedule(
          template.copyWith(id: 'template-recur-fail'),
          simulateFailure: true,
        ),
        throwsA(isA<DatabaseException>()),
      );

      await db.close();
    });
  });

  group('RecurringScheduleScreen Widget Tests', () {
    testWidgets(
      'shows validation SnackBar when submitting without days selected',
      (tester) async {
        await tester.pumpWidget(buildScreen(preselectedTaskId: 'test-task-1'));
        await tester.pumpAndSettle();

        // Submit without selecting any days
        final submitButton = find.byKey(
          const Key('submit_recurring_schedule_button'),
        );
        await tester.ensureVisible(submitButton);
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        expect(
          find.text('Please select at least one day for recurrence.'),
          findsOneWidget,
        );
        verifyNever(
          () => mockScheduleRepository.createRecurringSchedule(any()),
        );
      },
    );

    testWidgets('successfully submits when task and days are selected', (
      tester,
    ) async {
      await tester.pumpWidget(buildScreen(preselectedTaskId: 'test-task-1'));
      await tester.pumpAndSettle();

      // Select Tuesday (2) and Thursday (4)
      await tester.tap(find.byKey(const Key('weekday_chip_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('weekday_chip_4')));
      await tester.pumpAndSettle();

      // Submit
      final submitButton = find.byKey(
        const Key('submit_recurring_schedule_button'),
      );
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      verify(
        () => mockScheduleRepository.createRecurringSchedule(
          any(
            that: isA<ScheduleTemplateEntity>()
                .having((t) => t.taskId, 'taskId', 'test-task-1')
                .having(
                  (t) => t.recurrenceRules,
                  'recurrenceRules',
                  equals([2, 4]),
                ),
          ),
        ),
      ).called(1);
    });

    testWidgets(
      'long task titles in dropdown do not overflow on narrow phone widths',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final longTask = TaskEntity(
          id: 'task-long-title',
          title: 'Complete Distributed Systems Assignment and Operating Systems Kernel Revision Notes',
          description: 'Long title test',
          taskType: TaskType.time,
          isArchived: false,
          createdAt: testDate,
          updatedAt: testDate,
        );
        when(() => mockTaskRepository.getAllTasks())
            .thenAnswer((_) async => [longTask]);

        await tester.pumpWidget(buildScreen());
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        await tester.tap(
          find.byKey(const Key('recurring_schedule_task_dropdown')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text(longTask.title).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
