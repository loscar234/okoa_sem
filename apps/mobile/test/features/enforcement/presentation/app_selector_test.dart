import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/platform/platform_capability_service.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/enforcement/presentation/widgets/app_selector_widget.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/tasks/presentation/screens/task_form_screen.dart';

class MockPlatformCapabilityService extends Mock
    implements PlatformCapabilityService {}

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockPlatformCapabilityService mockCapabilityService;
  late MockTaskRepository mockTaskRepository;
  late MockScheduleRepository mockScheduleRepository;

  final sampleInstalledApps = [
    {'packageName': 'com.android.chrome', 'appName': 'Google Chrome'},
    {'packageName': 'com.instagram.android', 'appName': 'Instagram'},
    {'packageName': 'com.slack', 'appName': 'Slack'},
  ];

  setUpAll(() {
    registerFallbackValue(
      TaskEntity(
        id: 'fallback-id',
        title: 'fallback',
        description: 'fallback',
        taskType: TaskType.application,
        durationMinutes: 30,
        isArchived: false,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
  });

  setUp(() {
    mockCapabilityService = MockPlatformCapabilityService();
    mockTaskRepository = MockTaskRepository();
    mockScheduleRepository = MockScheduleRepository();

    when(() => mockCapabilityService.getInstalledApplications())
        .thenAnswer((_) async => sampleInstalledApps);
    when(() => mockScheduleRepository.getOrCreateDailyScheduleTemplate(any()))
        .thenAnswer(
          (_) async => const ScheduleTemplateEntity(
            id: 'test-folder-app',
            name: '1 2026-11-03',
            dateKey: '2026-11-03',
            startTime: '08:00',
            endTime: '17:00',
            recurrenceRules: [1, 2, 3, 4, 5],
            timezonePolicy: 'UTC',
          ),
        );
  });

  Widget buildSelectorHarness({
    required Set<String> initialSelectedPackages,
    required ValueChanged<Set<String>> onSelectionChanged,
    List<Map<String, String>>? customInstalledApps,
  }) {
    return ProviderScope(
      overrides: [
        platformCapabilityServiceProvider.overrideWithValue(
          mockCapabilityService,
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: AppSelectorWidget(
            initialSelectedPackages: initialSelectedPackages,
            onSelectionChanged: onSelectionChanged,
            customInstalledApps: customInstalledApps,
          ),
        ),
      ),
    );
  }

  group('AppSelectorWidget Unit & Presentation Tests', () {
    testWidgets(
      '1. Immutable package identifier storage: returns packageName rather than app display name',
      (tester) async {
        Set<String> emittedSelection = {};

        await tester.pumpWidget(
          buildSelectorHarness(
            initialSelectedPackages: {},
            onSelectionChanged: (updated) {
              emittedSelection = updated;
            },
          ),
        );
        await tester.pumpAndSettle();

        // Check display labels are visible
        expect(find.text('Instagram'), findsOneWidget);
        expect(find.text('Google Chrome'), findsOneWidget);
        expect(find.text('Slack'), findsOneWidget);

        // Tap Instagram checkbox
        final instaCheckbox = find.byKey(
          const Key('app_item_checkbox_com.instagram.android'),
        );
        expect(instaCheckbox, findsOneWidget);
        await tester.tap(instaCheckbox);
        await tester.pumpAndSettle();

        // Verify the emitted selection contains the immutable package name, NOT the display name
        expect(emittedSelection, contains('com.instagram.android'));
        expect(emittedSelection, isNot(contains('Instagram')));
      },
    );

    testWidgets(
      '2. Search filtering: filters applications by display name and package name',
      (tester) async {
        await tester.pumpWidget(
          buildSelectorHarness(
            initialSelectedPackages: {},
            onSelectionChanged: (_) {},
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Instagram'), findsOneWidget);
        expect(find.text('Google Chrome'), findsOneWidget);
        expect(find.text('Slack'), findsOneWidget);

        // Enter search text "chrome"
        final searchInput = find.byKey(const Key('app_selector_search_input'));
        await tester.enterText(searchInput, 'chrome');
        await tester.pumpAndSettle();

        // Only Chrome should be visible
        expect(find.text('Google Chrome'), findsOneWidget);
        expect(find.text('Instagram'), findsNothing);
        expect(find.text('Slack'), findsNothing);

        // Clear search text
        await tester.enterText(searchInput, '');
        await tester.pumpAndSettle();

        // All apps visible again
        expect(find.text('Instagram'), findsOneWidget);
        expect(find.text('Google Chrome'), findsOneWidget);
        expect(find.text('Slack'), findsOneWidget);
      },
    );

    testWidgets(
      '3. Missing / uninstalled app resilience: gracefully renders deleted package without crashing',
      (tester) async {
        Set<String> emittedSelection = {};
        const missingPkg = 'com.deleted.legacy.app';

        await tester.pumpWidget(
          buildSelectorHarness(
            initialSelectedPackages: {missingPkg},
            onSelectionChanged: (updated) => emittedSelection = updated,
          ),
        );
        await tester.pumpAndSettle();

        // Verify missing app title and subtitle
        expect(
          find.text('Missing / Uninstalled App ($missingPkg)'),
          findsOneWidget,
        );
        expect(find.text('Package not found on device'), findsOneWidget);

        // Verify checkbox is checked initially
        final missingCheckboxFinder = find.byKey(
          const Key('app_item_checkbox_$missingPkg'),
        );
        expect(missingCheckboxFinder, findsOneWidget);
        final checkbox = tester.widget<Checkbox>(missingCheckboxFinder);
        expect(checkbox.value, isTrue);

        // Uncheck the missing package
        await tester.tap(missingCheckboxFinder);
        await tester.pumpAndSettle();

        // Verify removed from selection
        expect(emittedSelection, isNot(contains(missingPkg)));
      },
    );

    testWidgets(
      '4. showAppSelectorModal: opens bottom sheet and confirms updated package selection upon Done',
      (tester) async {
        Set<String>? returnedSelection;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              platformCapabilityServiceProvider.overrideWithValue(
                mockCapabilityService,
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    return ElevatedButton(
                      key: const Key('open_modal_button'),
                      onPressed: () async {
                        final result = await showAppSelectorModal(
                          context: context,
                          initialSelectedPackages: {'com.slack'},
                        );
                        returnedSelection = result;
                      },
                      child: const Text('Open Modal'),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open modal
        await tester.tap(find.byKey(const Key('open_modal_button')));
        await tester.pumpAndSettle();

        // Modal should display apps and Done button
        expect(find.text('Select Applications'), findsOneWidget);
        expect(
          find.byKey(const Key('app_selector_done_button')),
          findsOneWidget,
        );

        // Select Chrome as well
        await tester.tap(
          find.byKey(const Key('app_item_checkbox_com.android.chrome')),
        );
        await tester.pumpAndSettle();

        // Tap Done
        await tester.tap(find.byKey(const Key('app_selector_done_button')));
        await tester.pumpAndSettle();

        // Modal dismissed and selection returned
        expect(returnedSelection, contains('com.slack'));
        expect(returnedSelection, contains('com.android.chrome'));
      },
    );

    testWidgets(
      '5. TaskFormScreen integrates app selection and persists restrictedApps when taskType is application',
      (tester) async {
        when(() => mockTaskRepository.getAllTasks())
            .thenAnswer((_) async => []);
        when(() => mockTaskRepository.createTask(any()))
            .thenAnswer((_) async {});
        when(() => mockScheduleRepository.batchInsertOccurrences(any()))
            .thenAnswer((_) async {});

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              taskRepositoryProvider.overrideWithValue(mockTaskRepository),
              scheduleRepositoryProvider.overrideWithValue(
                mockScheduleRepository,
              ),
              platformCapabilityServiceProvider.overrideWithValue(
                mockCapabilityService,
              ),
            ],
            child: const MaterialApp(home: TaskFormScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Enter title
        await tester.enterText(
          find.byKey(const Key('task_title_input')),
          'Deep Study Session',
        );

        // Switch to App enforcement type
        await tester.tap(find.text('App'));
        await tester.pumpAndSettle();

        // Enter duration
        await tester.enterText(
          find.byKey(const Key('task_duration_input')),
          '30',
        );
        await tester.pumpAndSettle();

        // Restricted Applications card should appear
        expect(find.text('Restricted Applications'), findsOneWidget);
        expect(find.text('No applications restricted yet.'), findsOneWidget);

        // Tap Select Restricted Apps button
        await tester.tap(
          find.byKey(const Key('select_restricted_apps_button')),
        );
        await tester.pumpAndSettle();

        // Modal opens; verify done button is present and select Instagram
        expect(
          find.byKey(const Key('app_selector_done_button')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('app_item_checkbox_com.instagram.android')),
        );
        await tester.pumpAndSettle();

        // Tap Done
        await tester.tap(find.byKey(const Key('app_selector_done_button')));
        await tester.pumpAndSettle();

        // Chip with package name should now be visible on form
        expect(
          find.byKey(const Key('restricted_app_chip_com.instagram.android')),
          findsOneWidget,
        );

        // Tap Create Task (ensure visible in scroll view)
        await tester.ensureVisible(find.byKey(const Key('save_task_button')));
        await tester.tap(find.byKey(const Key('save_task_button')));
        await tester.pumpAndSettle();

        // Verify repository received task with restrictedApps = ['com.instagram.android']
        verify(
          () => mockTaskRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.title, 'title', 'Deep Study Session')
                  .having((t) => t.taskType, 'taskType', TaskType.application)
                  .having((t) => t.restrictedApps, 'restrictedApps', [
                    'com.instagram.android',
                  ])
                  .having((t) => t.durationMinutes, 'durationMinutes', 30),
            ),
          ),
        ).called(1);
      },
    );
  });
}
