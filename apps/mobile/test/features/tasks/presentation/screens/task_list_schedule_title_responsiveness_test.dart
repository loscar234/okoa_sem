import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/tasks/presentation/controllers/schedule_folder_controller.dart';
import 'package:mobile/features/tasks/presentation/screens/task_list_screen.dart';

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockTaskRepository mockTaskRepository;
  late MockScheduleRepository mockScheduleRepository;

  setUp(() {
    mockTaskRepository = MockTaskRepository();
    mockScheduleRepository = MockScheduleRepository();

    when(() => mockTaskRepository.getAllTasks()).thenAnswer((_) async => []);
    when(() => mockScheduleRepository.getAllTemplates())
        .thenAnswer((_) async => []);
  });

  ScheduleFolderEntity createFolder({
    required String title,
    bool isToday = false,
    bool isRunning = false,
  }) {
    final now = DateTime.now();
    final todayStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final dateKey = isToday ? todayStr : '2026-11-20';

    final task = TaskEntity(
      id: 'task-test-1',
      title: 'Revision Task',
      description: 'Study chemistry',
      taskType: TaskType.time,
      dateKey: dateKey,
      startTime: isRunning ? '00:00' : '10:00',
      durationMinutes: 120,
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );

    return ScheduleFolderEntity(
      template: ScheduleTemplateEntity(
        id: 'folder-template-1',
        name: title,
        dateKey: dateKey,
        startTime: '08:00',
        endTime: '17:00',
        recurrenceRules: const [1, 2, 3, 4, 5],
        timezonePolicy: 'UTC',
      ),
      tasks: [task],
      isToday: isToday,
    );
  }

  Widget buildTestWidget({
    required ScheduleFolderEntity folder,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    return ProviderScope(
      overrides: [
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
        scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        scheduleFoldersWithTasksProvider.overrideWith((ref) async => [folder]),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: textScaler),
          child: const TaskListScreen(),
        ),
      ),
    );
  }

  group('Schedule Folder Title Responsiveness & No-Truncation Tests', () {
    testWidgets(
      '1. A short schedule title renders completely without truncation or ellipsis',
      (tester) async {
        const shortTitle = 'Math';
        final folder = createFolder(title: shortTitle);

        await tester.pumpWidget(buildTestWidget(folder: folder));
        await tester.pumpAndSettle();

        final titleFinder = find.text(shortTitle);
        expect(titleFinder, findsOneWidget);

        final Text textWidget = tester.widget(titleFinder);
        expect(textWidget.overflow, isNull);
        expect(textWidget.maxLines, isNull);
        expect(textWidget.softWrap, isTrue);
        expect(find.byType(ExpansionTile), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '2. A medium schedule title renders completely and remains readable',
      (tester) async {
        const mediumTitle = 'Schedule #1 - Chemistry Revision';
        final folder = createFolder(title: mediumTitle, isToday: true);

        await tester.pumpWidget(buildTestWidget(folder: folder));
        await tester.pumpAndSettle();

        final titleFinder = find.text(mediumTitle);
        expect(titleFinder, findsOneWidget);

        final Text textWidget = tester.widget(titleFinder);
        expect(textWidget.overflow, isNull);
        expect(textWidget.maxLines, isNull);
        expect(textWidget.softWrap, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '3. A very long schedule title renders fully without ellipsis or text cut-off',
      (tester) async {
        const veryLongTitle =
            'Schedule #1 - Comprehensive Final Semester Revision and End of Term Examination Preparation Strategy';
        final folder = createFolder(title: veryLongTitle);

        await tester.pumpWidget(buildTestWidget(folder: folder));
        await tester.pumpAndSettle();

        final titleFinder = find.text(veryLongTitle);
        expect(titleFinder, findsOneWidget);

        final Text textWidget = tester.widget(titleFinder);
        expect(textWidget.overflow, isNull);
        expect(textWidget.maxLines, isNull);
        expect(textWidget.softWrap, isTrue);

        // Verify no ellipsis string exists in the rendered text
        expect(textWidget.data, equals(veryLongTitle));
        expect(textWidget.data!.contains('...'), isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '4. A title longer than one line wraps onto multiple lines and expands card height',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const multiLineTitle =
            'Schedule #1 - Advanced Distributed Computing Architecture & Systems Engineering Module';
        final folder = createFolder(title: multiLineTitle, isToday: true);

        await tester.pumpWidget(buildTestWidget(folder: folder));
        await tester.pumpAndSettle();

        final titleFinder = find.text(multiLineTitle);
        expect(titleFinder, findsOneWidget);

        final Text textWidget = tester.widget(titleFinder);
        expect(textWidget.maxLines, isNull);
        expect(textWidget.softWrap, isTrue);
        expect(textWidget.overflow, isNull);

        final cardFinder = find.byType(Card);
        expect(cardFinder, findsWidgets);

        final cardSize = tester.getSize(cardFinder.first);
        // Card height must have naturally expanded to fit multi-line content
        expect(cardSize.height, greaterThan(60.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '5. A small-width device (320px) reflows content with zero RenderFlex overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const titleForSmallDevice = 'Schedule #1 - Chemistry Revision';
        final folder = createFolder(title: titleForSmallDevice, isToday: true);

        await tester.pumpWidget(buildTestWidget(folder: folder));
        await tester.pumpAndSettle();

        final titleFinder = find.text(titleForSmallDevice);
        expect(titleFinder, findsOneWidget);

        final Text textWidget = tester.widget(titleFinder);
        expect(textWidget.overflow, isNull);
        expect(textWidget.maxLines, isNull);

        // Verify no RenderFlex overflow was thrown
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '6. Large accessibility text scaling (2.0x) reflows cleanly without truncation',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const titleForA11y = 'Schedule #1 - Biology Lab';
        final folder = createFolder(title: titleForA11y, isToday: true);

        await tester.pumpWidget(
          buildTestWidget(
            folder: folder,
            textScaler: const TextScaler.linear(2.0),
          ),
        );
        await tester.pumpAndSettle();

        final titleFinder = find.text(titleForA11y);
        expect(titleFinder, findsOneWidget);

        final Text textWidget = tester.widget(titleFinder);
        expect(textWidget.overflow, isNull);
        expect(textWidget.maxLines, isNull);

        // Verify secondary elements (status & TODAY badges) remain present and visible
        expect(find.text('TODAY'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );
  });
}
