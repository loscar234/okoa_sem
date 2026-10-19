import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/schedules/data/repositories/local_schedule_repository_impl.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/schedules/presentation/controllers/agenda_controller.dart';
import 'package:mobile/features/schedules/presentation/screens/agenda_screen.dart';
import 'package:mobile/features/schedules/presentation/screens/schedule_detail_screen.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockScheduleRepository mockScheduleRepository;
  late MockTaskRepository mockTaskRepository;

  final testNow = DateTime.utc(2026, 10, 20, 10, 0);

  final sampleTask = TaskEntity(
    id: 'task-101',
    title: 'Computer Architecture Revision',
    description: 'Pipelining & Caching',
    taskType: TaskType.time,
    isArchived: false,
    createdAt: testNow,
    updatedAt: testNow,
  );

  const sampleTemplate = ScheduleTemplateEntity(
    id: 'template-101',
    taskId: 'task-101',
    startTime: '09:00',
    endTime: '11:00',
    recurrenceRules: [1, 3, 5],
    timezonePolicy: 'UTC',
  );

  final sampleOccurrence = ScheduleOccurrenceEntity(
    id: 'occ-101',
    templateId: 'template-101',
    scheduledDate: DateTime.utc(2026, 10, 21),
    actualStartTime: DateTime.utc(2026, 10, 21, 9, 0),
    actualEndTime: DateTime.utc(2026, 10, 21, 11, 0),
    status: 'pending',
  );

  setUpAll(() {
    registerFallbackValue(sampleTemplate);
    registerFallbackValue(sampleOccurrence);
    registerFallbackValue(DateTime.now());
  });

  setUp(() {
    mockScheduleRepository = MockScheduleRepository();
    mockTaskRepository = MockTaskRepository();

    when(() => mockScheduleRepository.getOccurrencesForDateRange(any(), any()))
        .thenAnswer((_) async => [sampleOccurrence]);
    when(() => mockScheduleRepository.getTemplateById('template-101'))
        .thenAnswer((_) async => sampleTemplate);
    when(() => mockScheduleRepository.getOccurrenceById('occ-101'))
        .thenAnswer((_) async => sampleOccurrence);
    when(() => mockScheduleRepository.getOccurrenceById('non-existent'))
        .thenThrow(Exception('Not found'));

    when(() => mockTaskRepository.getTaskById('task-101'))
        .thenAnswer((_) async => sampleTask);
    when(() => mockTaskRepository.getAllTasks())
        .thenAnswer((_) async => [sampleTask]);
  });

  Widget buildAgendaScreen() {
    return ProviderScope(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
      ],
      child: const MaterialApp(home: AgendaScreen()),
    );
  }

  Widget buildScheduleDetailScreen(String id) {
    return ProviderScope(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
      ],
      child: MaterialApp(home: ScheduleDetailScreen(occurrenceId: id)),
    );
  }

  group('Agenda Presentation & Controller Tests', () {
    test(
      'AgendaController fetches occurrences in upcoming 7-day window',
      () async {
        final containerRef = ProviderContainer(
          overrides: [
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
            taskRepositoryProvider.overrideWithValue(mockTaskRepository),
          ],
        );

        final result = await containerRef.read(agendaControllerProvider.future);
        expect(result, equals([sampleOccurrence]));
        verify(
          () => mockScheduleRepository.getOccurrencesForDateRange(any(), any()),
        ).called(1);
      },
    );

    testWidgets(
      'renders AppEmptyState when no upcoming schedule occurrences exist',
      (tester) async {
        when(
          () => mockScheduleRepository.getOccurrencesForDateRange(any(), any()),
        ).thenAnswer((_) async => []);

        await tester.pumpWidget(buildAgendaScreen());
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agenda_empty_state')), findsOneWidget);
        expect(find.text('No Upcoming Sessions'), findsOneWidget);
        expect(
          find.text('You have no scheduled focus sessions in the next 7 days.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders occurrences list with task title and status without direct SQLite access',
      (tester) async {
        await tester.pumpWidget(buildAgendaScreen());
        await tester.pumpAndSettle();

        expect(
          find.byKey(Key('schedule_occurrence_card_${sampleOccurrence.id}')),
          findsOneWidget,
        );
        expect(find.text('Computer Architecture Revision'), findsOneWidget);
        expect(find.text('PENDING'), findsOneWidget);
      },
    );

    testWidgets('refresh button triggers reload of occurrences list', (
      tester,
    ) async {
      await tester.pumpWidget(buildAgendaScreen());
      await tester.pumpAndSettle();

      final refreshBtn = find.byKey(const Key('refresh_agenda_button'));
      expect(refreshBtn, findsOneWidget);

      await tester.tap(refreshBtn);
      await tester.pumpAndSettle();

      verify(
        () => mockScheduleRepository.getOccurrencesForDateRange(any(), any()),
      ).called(greaterThanOrEqualTo(2));
    });
  });

  group('ScheduleDetailScreen Presentation Tests', () {
    testWidgets(
      'renders complete occurrence, timing, and task metadata correctly',
      (tester) async {
        await tester.pumpWidget(buildScheduleDetailScreen('occ-101'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('detail_task_card')), findsOneWidget);
        expect(find.byKey(const Key('detail_timing_card')), findsOneWidget);
        expect(
          find.byKey(const Key('detail_identifiers_card')),
          findsOneWidget,
        );

        expect(find.text('Computer Architecture Revision'), findsOneWidget);
        expect(find.text('Pipelining & Caching'), findsOneWidget);
        expect(find.text('TYPE: TIME'), findsOneWidget);

        expect(
          find.textContaining('Monday, Wednesday, Friday'),
          findsOneWidget,
        );
        expect(find.text('occ-101'), findsOneWidget);
        expect(find.text('template-101'), findsOneWidget);
      },
    );

    testWidgets('renders error view when occurrence cannot be found', (
      tester,
    ) async {
      await tester.pumpWidget(buildScheduleDetailScreen('non-existent'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Schedule occurrence not found'),
        findsOneWidget,
      );
    });
  });

  group('Drift Database & LocalScheduleRepositoryImpl Integration', () {
    late AppDatabase db;
    late LocalScheduleRepositoryImpl scheduleRepo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      scheduleRepo = LocalScheduleRepositoryImpl(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('chronologically sorts occurrences and excludes cancelled items in range query', () async {
      // 1. Insert task
      await db
          .into(db.localTasks)
          .insert(
            LocalTasksCompanion.insert(
              id: sampleTask.id,
              title: sampleTask.title,
              description: Value(sampleTask.description),
              createdAt: sampleTask.createdAt,
              updatedAt: sampleTask.updatedAt,
            ),
          );

      // 2. Insert template
      await scheduleRepo.createRecurringSchedule(sampleTemplate);

      // 3. Insert multiple occurrences with different times and statuses
      final occDay1 = ScheduleOccurrenceEntity(
        id: 'occ-1',
        templateId: sampleTemplate.id,
        scheduledDate: DateTime.utc(2026, 10, 22),
        actualStartTime: DateTime.utc(2026, 10, 22, 14, 0),
        actualEndTime: DateTime.utc(2026, 10, 22, 16, 0),
        status: 'pending',
      );

      final occDay2 = ScheduleOccurrenceEntity(
        id: 'occ-2',
        templateId: sampleTemplate.id,
        scheduledDate: DateTime.utc(2026, 10, 21),
        actualStartTime: DateTime.utc(2026, 10, 21, 9, 0),
        actualEndTime: DateTime.utc(2026, 10, 21, 11, 0),
        status: 'pending',
      );

      final occCancelled = ScheduleOccurrenceEntity(
        id: 'occ-3',
        templateId: sampleTemplate.id,
        scheduledDate: DateTime.utc(2026, 10, 21),
        actualStartTime: DateTime.utc(2026, 10, 21, 8, 0),
        actualEndTime: DateTime.utc(2026, 10, 21, 9, 0),
        status: 'cancelled',
      );

      await db
          .into(db.localScheduleOccurrences)
          .insert(
            LocalScheduleOccurrencesCompanion.insert(
              id: occDay1.id,
              templateId: occDay1.templateId,
              scheduledDate: occDay1.scheduledDate,
              actualStartTime: Value(occDay1.actualStartTime),
              actualEndTime: Value(occDay1.actualEndTime),
              status: Value(occDay1.status),
            ),
          );

      await db
          .into(db.localScheduleOccurrences)
          .insert(
            LocalScheduleOccurrencesCompanion.insert(
              id: occDay2.id,
              templateId: occDay2.templateId,
              scheduledDate: occDay2.scheduledDate,
              actualStartTime: Value(occDay2.actualStartTime),
              actualEndTime: Value(occDay2.actualEndTime),
              status: Value(occDay2.status),
            ),
          );

      await db
          .into(db.localScheduleOccurrences)
          .insert(
            LocalScheduleOccurrencesCompanion.insert(
              id: occCancelled.id,
              templateId: occCancelled.templateId,
              scheduledDate: occCancelled.scheduledDate,
              actualStartTime: Value(occCancelled.actualStartTime),
              actualEndTime: Value(occCancelled.actualEndTime),
              status: Value(occCancelled.status),
            ),
          );

      // Query date range spanning 2026-10-20 to 2026-10-25
      final results = await scheduleRepo.getOccurrencesForDateRange(
        DateTime.utc(2026, 10, 20),
        DateTime.utc(2026, 10, 25),
      );

      // Verify:
      // - Cancelled occurrence is omitted
      // - Results are ordered chronologically: occ-2 (Oct 21) then occ-1 (Oct 22)
      expect(results.length, equals(2));
      expect(results[0].id, equals('occ-2'));
      expect(results[1].id, equals('occ-1'));

      // Test getOccurrenceById
      final fetched = await scheduleRepo.getOccurrenceById('occ-1');
      expect(fetched.id, equals('occ-1'));
      expect(fetched.templateId, equals(sampleTemplate.id));
      expect(fetched.status, equals('pending'));
    });
  });
}
