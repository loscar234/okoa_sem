import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/repositories/override_repository.dart';
import 'package:mobile/features/enforcement/presentation/screens/restriction_screen.dart';
import 'package:mobile/features/movement/domain/entities/movement_task_configuration.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mocktail/mocktail.dart';

class MockOverrideRepository extends Mock implements OverrideRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockTimeService extends Mock implements TimeService {}

void main() {
  group('RestrictionScreen Widget Tests', () {
    late MockOverrideRepository mockOverrideRepo;
    late MockPreferencesRepository mockPrefs;
    late MockEnforcementPlatformService mockPlatformService;
    late MockTimeService mockTimeService;
    late AppDatabase testDatabase;

    setUp(() {
      testDatabase = AppDatabase(NativeDatabase.memory());
      mockOverrideRepo = MockOverrideRepository();
      mockPrefs = MockPreferencesRepository();
      mockPlatformService = MockEnforcementPlatformService();
      mockTimeService = MockTimeService();

      when(() => mockTimeService.now())
          .thenReturn(DateTime(2026, 10, 19, 14, 0));
      when(
        () => mockOverrideRepo.getActiveOverride(
          currentTime: any(named: 'currentTime'),
        ),
      ).thenAnswer((_) async => null);
      when(() => mockOverrideRepo.getOverridesForDay(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefs.getString(any())).thenAnswer((_) async => null);
      when(() => mockPrefs.setString(any(), any()))
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isEnforcementActive())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.appBlockedStream)
          .thenAnswer((_) => const Stream.empty());
    });

    tearDown(() async {
      await testDatabase.close();
    });

    Widget createTestWidget({
      required String blockedPackage,
      String? activeTaskTitle,
      TaskEntity? activeTask,
    }) {
      return ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDatabase),
          overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
          preferencesRepositoryProvider.overrideWithValue(mockPrefs),
          enforcementPlatformServiceProvider.overrideWithValue(
            mockPlatformService,
          ),
          timeServiceProvider.overrideWithValue(mockTimeService),
        ],
        child: MaterialApp(
          home: RestrictionScreen(
            blockedPackage: blockedPackage,
            activeTaskTitle: activeTaskTitle,
            activeTask: activeTask,
          ),
        ),
      );
    }

    testWidgets(
      'renders approved fields: task start banner, title, description, time window, restricted apps list, and override button',
      (tester) async {
        final task = TaskEntity(
          id: 'test-task-1',
          title: 'Deep Study Phase',
          description: 'Focus on algorithms and system design',
          taskType: TaskType.application,
          restrictedApps: const [
            'com.instagram.android',
            'com.facebook.katana',
            'com.tiktok',
          ],
          startTime: '14:00',
          durationMinutes: 45,
          createdAt: DateTime(2026, 10, 19, 13, 0),
          updatedAt: DateTime(2026, 10, 19, 13, 0),
        );

        await tester.pumpWidget(
          createTestWidget(
            blockedPackage: 'com.instagram.android',
            activeTask: task,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Task Start Banner
        expect(
          find.byKey(const Key('restriction_task_started_banner')),
          findsOneWidget,
        );
        expect(
          find.text('The scheduled task has officially started'),
          findsOneWidget,
        );

        // 2. Task Title
        expect(find.byKey(const Key('restriction_task_title')), findsOneWidget);
        expect(find.text('Deep Study Phase'), findsOneWidget);

        // 3. Task Description
        expect(
          find.byKey(const Key('restriction_task_description')),
          findsOneWidget,
        );
        expect(
          find.text('Focus on algorithms and system design'),
          findsOneWidget,
        );

        // 4. Start Time and Calculated End Time (14:00 + 45m = 14:45)
        expect(
          find.byKey(const Key('restriction_start_time_text')),
          findsOneWidget,
        );
        expect(find.text('Start: 14:00'), findsOneWidget);
        expect(
          find.byKey(const Key('restricted_scheduled_end_time_text')),
          findsOneWidget,
        );
        expect(find.text('Scheduled until 14:45'), findsOneWidget);

        // 5. List of Restricted Applications
        expect(
          find.byKey(const Key('restriction_apps_list_wrap')),
          findsOneWidget,
        );
        expect(find.text('com.instagram.android'), findsOneWidget);
        expect(find.text('com.facebook.katana'), findsOneWidget);
        expect(find.text('com.tiktok'), findsOneWidget);

        // 6. Override Button
        expect(
          find.byKey(const Key('request_override_button')),
          findsOneWidget,
        );
        expect(find.text('Override Session'), findsOneWidget);
      },
    );

    testWidgets(
      'renders movement task expected goal (steps & estimated km) when taskType is movement',
      (tester) async {
        final movementTask = TaskEntity(
          id: 'movement-task-1',
          title: 'Campus Cardio Walk',
          description: 'Afternoon brisk walking exercise',
          taskType: TaskType.movement,
          targetSteps: 4000,
          movementConfig: const MovementTaskConfiguration(targetSteps: 4000),
          restrictedApps: const ['com.youtube.android'],
          startTime: '15:00',
          durationMinutes: 30,
          createdAt: DateTime(2026, 10, 19, 13, 0),
          updatedAt: DateTime(2026, 10, 19, 13, 0),
        );

        await tester.pumpWidget(
          createTestWidget(
            blockedPackage: 'com.youtube.android',
            activeTask: movementTask,
          ),
        );
        await tester.pumpAndSettle();

        // Banner
        expect(
          find.byKey(const Key('restriction_task_started_banner')),
          findsOneWidget,
        );

        // Title and description
        expect(find.text('Campus Cardio Walk'), findsOneWidget);
        expect(find.text('Afternoon brisk walking exercise'), findsOneWidget);

        // Movement goal: 4000 steps (~3.0 km)
        expect(
          find.byKey(const Key('restriction_movement_goal_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('restriction_movement_goal_text')),
          findsOneWidget,
        );
        expect(find.text('4000 steps (~3.0 km)'), findsOneWidget);

        // Start and calculated end time: 15:00 - 15:30
        expect(find.text('Start: 15:00'), findsOneWidget);
        expect(find.text('Scheduled until 15:30'), findsOneWidget);

        // Restricted apps & Override button
        expect(find.text('com.youtube.android'), findsOneWidget);
        expect(
          find.byKey(const Key('request_override_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders fallback title when no active task title is passed', (
      tester,
    ) async {
      await tester.pumpWidget(createTestWidget(blockedPackage: 'com.tiktok'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('restriction_task_started_banner')),
        findsOneWidget,
      );
      expect(find.text('com.tiktok'), findsOneWidget);
      expect(find.text('Scheduled Focus Session'), findsOneWidget);
      expect(find.byKey(const Key('request_override_button')), findsOneWidget);
    });
  });
}
