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

  const sampleRecurringTemplate = ScheduleTemplateEntity(
    id: 'template-101',
    name: 'Weekly Architecture Study',
    taskId: 'task-101',
    startTime: '09:00',
    endTime: '11:00',
    recurrenceRules: [1, 3, 5], // Monday, Wednesday, Friday
    timezonePolicy: 'UTC',
  );

  const sampleOneTimeTemplate = ScheduleTemplateEntity(
    id: 'template-onetime',
    name: 'One-Time Cram Session',
    taskId: 'task-101',
    startTime: '14:00',
    endTime: '15:00',
    recurrenceRules: [], // One-time: no recurrence rules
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
    registerFallbackValue(sampleRecurringTemplate);
    registerFallbackValue(sampleOccurrence);
    registerFallbackValue(DateTime.now());
  });

  setUp(() {
    mockScheduleRepository = MockScheduleRepository();
    mockTaskRepository = MockTaskRepository();

    when(
      () => mockScheduleRepository.getAllTemplates(),
    ).thenAnswer((_) async => [sampleRecurringTemplate, sampleOneTimeTemplate]);
    when(() => mockScheduleRepository.getOccurrencesForDateRange(any(), any()))
        .thenAnswer((_) async => [sampleOccurrence]);
    when(() => mockScheduleRepository.getTemplateById('template-101'))
        .thenAnswer((_) async => sampleRecurringTemplate);
    when(() => mockScheduleRepository.getOccurrenceById('occ-101'))
        .thenAnswer((_) async => sampleOccurrence);
    when(() => mockScheduleRepository.getOccurrenceById('non-existent'))
        .thenThrow(Exception('Not found'));
    when(() => mockScheduleRepository.getTemplateById('non-existent'))
        .thenThrow(Exception('Not found'));

    when(() => mockTaskRepository.getTaskById('task-101'))
        .thenAnswer((_) async => sampleTask);
    when(() => mockTaskRepository.getAllTasks())
        .thenAnswer((_) async => [sampleTask]);
  });

  Widget buildAgendaScreen({ThemeData? theme, TextScaler? textScaler}) {
    return ProviderScope(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
      ],
      child: MaterialApp(
        theme: theme ?? ThemeData.dark(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: textScaler ?? TextScaler.noScaling),
          child: const AgendaScreen(),
        ),
      ),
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

  group('Agenda Presentation & Controller Tests (Recurring Only)', () {
    test('RecurringAgendaController fetches and filters ONLY recurring templates, excluding one-time templates', () async {
      final containerRef = ProviderContainer(
        overrides: [
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
          taskRepositoryProvider.overrideWithValue(mockTaskRepository),
        ],
      );

      final result = await containerRef.read(
        recurringAgendaControllerProvider.future,
      );

      // Verify only 1 item returned (the recurring one), and one-time is excluded
      expect(result.length, equals(1));
      expect(result.first.id, equals('template-101'));
      expect(result.first.title, equals('Computer Architecture Revision'));
      expect(result.first.recurrenceDays, equals([1, 3, 5]));
      expect(result.first.status, equals('ACTIVE'));
      verify(() => mockScheduleRepository.getAllTemplates()).called(1);
    });

    testWidgets('renders AppEmptyState when no recurring schedules exist', (
      tester,
    ) async {
      when(() => mockScheduleRepository.getAllTemplates()).thenAnswer(
        (_) async => [sampleOneTimeTemplate],
      ); // Only one-time template

      await tester.pumpWidget(buildAgendaScreen());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('agenda_empty_state')), findsOneWidget);
      expect(find.text('No recurring schedules yet'), findsOneWidget);
      expect(
        find.text(
          'Create a repeating schedule to organize your regular study and focus sessions.',
        ),
        findsOneWidget,
      );
      expect(find.text('Create Recurring Schedule'), findsOneWidget);
    });

    testWidgets(
      'renders recurring schedule card with task title, repeat day chips, and timing',
      (tester) async {
        await tester.pumpWidget(buildAgendaScreen());
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            Key('schedule_occurrence_card_${sampleRecurringTemplate.id}'),
          ),
          findsOneWidget,
        );
        expect(find.text('Computer Architecture Revision'), findsOneWidget);
        expect(find.text('09:00 – 11:00'), findsOneWidget);
        expect(find.text('ACTIVE'), findsOneWidget);

        // Verify recurrence day chips MON, WED, FRI
        expect(find.text('MON'), findsOneWidget);
        expect(find.text('WED'), findsOneWidget);
        expect(find.text('FRI'), findsOneWidget);

        // Verify summary card exists and shows count
        expect(find.byKey(const Key('agenda_summary_card')), findsOneWidget);
        expect(find.textContaining('Total'), findsOneWidget);

        // Verify the FAB is dedicated to adding recurring schedule
        expect(find.byKey(const Key('schedule_session_fab')), findsOneWidget);
        expect(find.text('Add Recurring Schedule'), findsOneWidget);
      },
    );

    testWidgets('refresh button triggers reload of recurring schedules', (
      tester,
    ) async {
      await tester.pumpWidget(buildAgendaScreen());
      await tester.pumpAndSettle();

      final refreshBtn = find.byKey(const Key('refresh_agenda_button'));
      expect(refreshBtn, findsOneWidget);

      await tester.tap(refreshBtn);
      await tester.pumpAndSettle();

      verify(() => mockScheduleRepository.getAllTemplates())
          .called(greaterThanOrEqualTo(2));
    });

    testWidgets('renders error view on repository failure and allows retry', (
      tester,
    ) async {
      when(() => mockScheduleRepository.getAllTemplates())
          .thenThrow(Exception('Database error'));

      await tester.pumpWidget(buildAgendaScreen());
      await tester.pumpAndSettle();

      expect(find.text('Unable to load recurring schedules.'), findsOneWidget);

      // Now fix mock and tap retry
      when(() => mockScheduleRepository.getAllTemplates())
          .thenAnswer((_) async => [sampleRecurringTemplate]);

      final retryBtn = find.text('Retry');
      expect(retryBtn, findsOneWidget);
      await tester.tap(retryBtn);
      await tester.pumpAndSettle();

      expect(find.text('Computer Architecture Revision'), findsOneWidget);
    });

    testWidgets('no overflow at narrow screen width (320px)', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildAgendaScreen());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Recurring Schedules'), findsWidgets);
    });

    testWidgets('no overflow at 1.4x text scale', (tester) async {
      await tester.pumpWidget(
        buildAgendaScreen(textScaler: const TextScaler.linear(1.4)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Computer Architecture Revision'), findsOneWidget);
    });

    testWidgets('dynamic accent/theme color adapts correctly', (tester) async {
      final customTheme = ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00FFCC), // Custom accent teal
        ),
      );

      await tester.pumpWidget(buildAgendaScreen(theme: customTheme));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Recurring Schedules'), findsWidgets);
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

    testWidgets('renders recurring schedule details directly from templateId', (
      tester,
    ) async {
      when(() => mockScheduleRepository.getOccurrenceById('template-101'))
          .thenThrow(Exception('Not an occurrence'));

      await tester.pumpWidget(buildScheduleDetailScreen('template-101'));
      await tester.pumpAndSettle();

      expect(find.text('Recurring Schedule Details'), findsOneWidget);
      expect(find.byKey(const Key('detail_task_card')), findsOneWidget);
      expect(find.text('Computer Architecture Revision'), findsOneWidget);
      expect(find.text('09:00 - 11:00'), findsOneWidget);
      expect(find.text('template-101'), findsOneWidget);
    });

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
      await scheduleRepo.createRecurringSchedule(sampleRecurringTemplate);

      // 3. Insert multiple occurrences with different times and statuses
      final occDay1 = ScheduleOccurrenceEntity(
        id: 'occ-1',
        templateId: sampleRecurringTemplate.id,
        scheduledDate: DateTime.utc(2026, 10, 22),
        actualStartTime: DateTime.utc(2026, 10, 22, 14, 0),
        actualEndTime: DateTime.utc(2026, 10, 22, 16, 0),
        status: 'pending',
      );

      final occDay2 = ScheduleOccurrenceEntity(
        id: 'occ-2',
        templateId: sampleRecurringTemplate.id,
        scheduledDate: DateTime.utc(2026, 10, 21),
        actualStartTime: DateTime.utc(2026, 10, 21, 9, 0),
        actualEndTime: DateTime.utc(2026, 10, 21, 11, 0),
        status: 'pending',
      );

      final occCancelled = ScheduleOccurrenceEntity(
        id: 'occ-3',
        templateId: sampleRecurringTemplate.id,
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
      expect(fetched.templateId, equals(sampleRecurringTemplate.id));
      expect(fetched.status, equals('pending'));
    });
  });
}
