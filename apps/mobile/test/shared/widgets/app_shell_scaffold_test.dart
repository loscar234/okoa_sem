import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/features/enforcement/presentation/screens/focus_dashboard_screen.dart';
import 'package:mobile/features/schedules/presentation/screens/agenda_screen.dart';
import 'package:mobile/features/settings/presentation/settings_screen.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/tasks/presentation/screens/task_list_screen.dart';
import 'package:mobile/main.dart';
import 'package:mocktail/mocktail.dart';

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

class _BeforeSevenAmTimeService implements TimeService {
  @override
  DateTime now() => DateTime(2026, 11, 12, 6, 30);

  @override
  String currentTimeZone() => 'UTC';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late MockPreferencesRepository mockPreferencesRepository;
  late MockAuthRepository mockAuthRepository;
  late MockTaskRepository mockTaskRepository;

  const testUser = UserEntity(
    id: 'test-student-tab-user',
    email: 'student@okoasem.org',
    displayName: 'Student User',
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    mockPreferencesRepository = MockPreferencesRepository();
    mockAuthRepository = MockAuthRepository();
    mockTaskRepository = MockTaskRepository();

    when(() => mockPreferencesRepository.getString(any()))
        .thenAnswer((_) async => null);
    when(() => mockPreferencesRepository.hasCompletedOnboarding())
        .thenAnswer((_) async => true);
    when(() => mockPreferencesRepository.setOnboardingCompleted(any()))
        .thenAnswer((_) async {});
    when(() => mockAuthRepository.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockTaskRepository.getAllTasks()).thenAnswer((_) async => []);
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        preferencesRepositoryProvider.overrideWithValue(
          mockPreferencesRepository,
        ),
        authRepositoryProvider.overrideWithValue(mockAuthRepository),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
        timeServiceProvider.overrideWithValue(_BeforeSevenAmTimeService()),
      ],
      child: const OkoaSemApp(),
    );
  }

  group('AppShellScaffold & StatefulShellRoute Tab Navigation Tests', () {
    testWidgets(
      '1. Renders bottom navigation bar with 5 primary destinations',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        // Shell scaffold & navigation bar are present
        expect(find.byKey(const Key('app_shell_scaffold')), findsOneWidget);
        expect(find.byKey(const Key('bottom_nav_bar')), findsOneWidget);

        // Verify all 5 destinations exist with labels
        expect(find.byKey(const Key('nav_home')), findsOneWidget);
        expect(find.byKey(const Key('nav_tasks')), findsOneWidget);
        expect(find.byKey(const Key('nav_agenda')), findsOneWidget);
        expect(find.byKey(const Key('nav_focus')), findsOneWidget);
        expect(find.byKey(const Key('nav_settings')), findsOneWidget);

        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Tasks'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('bottom_nav_bar')),
            matching: find.text('Agenda'),
          ),
          findsOneWidget,
        );
        expect(find.text('Focus'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);
      },
    );

    testWidgets('2. Tapping each tab switches branch seamlessly', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Initial tab is Home
      expect(find.byType(HomeScreen), findsOneWidget);

      // Switch to Tasks
      await tester.tap(find.byKey(const Key('nav_tasks')));
      await tester.pumpAndSettle();
      expect(find.byType(TaskListScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);

      // Switch to Agenda
      await tester.tap(find.byKey(const Key('nav_agenda')));
      await tester.pumpAndSettle();
      expect(find.byType(AgendaScreen), findsOneWidget);
      expect(find.byType(TaskListScreen), findsNothing);

      // Switch to Focus
      await tester.tap(find.byKey(const Key('nav_focus')));
      await tester.pumpAndSettle();
      expect(find.byType(FocusDashboardScreen), findsOneWidget);
      expect(find.byType(AgendaScreen), findsNothing);

      // Switch to Settings
      await tester.tap(find.byKey(const Key('nav_settings')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(FocusDashboardScreen), findsNothing);

      // Switch back to Home
      await tester.tap(find.byKey(const Key('nav_home')));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets(
      '3. Navigation destinations meet >= 48dp touch target standard',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        final navBar = tester.widget<NavigationBar>(
          find.byKey(const Key('bottom_nav_bar')),
        );
        expect(navBar.height ?? 80, greaterThanOrEqualTo(48.0));

        final navBarBox = tester.getRect(
          find.byKey(const Key('bottom_nav_bar')),
        );
        expect(navBarBox.height, greaterThanOrEqualTo(48.0));
      },
    );
  });
}
