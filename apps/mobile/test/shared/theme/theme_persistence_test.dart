import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/errors/exceptions.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/main.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/shared/theme/app_colors.dart';
import 'package:mobile/shared/theme/theme_controller.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class _BeforeSevenAmTimeService implements TimeService {
  @override
  DateTime now() => DateTime(2026, 11, 12, 6, 30);

  @override
  String currentTimeZone() => 'UTC';
}

/// Simulates SQLite disk/I/O failure to verify error resiliency.
class FailingPreferencesRepository implements PreferencesRepository {
  @override
  Future<String?> getString(String key) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<void> setString(String key, String value) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<void> remove(String key) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<void> clear() async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<bool> hasCompletedOnboarding() async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<void> setOnboardingCompleted(bool isCompleted) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<PlanningDeadlineConfig?> getDailyPlanningDeadline() async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<void> setDailyPlanningDeadline(PlanningDeadlineConfig config) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<DateTime?> getDailyPlanCompletion(DateTime targetDate) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<void> setDailyPlanCompletion(
    DateTime targetDate,
    DateTime completedAt,
  ) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<DateTime?> getDailyPlanMissedAt(DateTime targetDate) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<void> setDailyPlanMissed(
    DateTime targetDate,
    DateTime missedAt,
  ) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<DateTime?> getLastSyncTimestamp() async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }

  @override
  Future<void> setLastSyncTimestamp(DateTime timestamp) async {
    throw const DatabaseException('Simulated SQLite disk I/O failure');
  }
}

/// Allows controlled delay of the initial preference resolution to verify anti-flash behavior.
class DelayedPreferencesRepository implements PreferencesRepository {
  final Future<String?> pendingFuture;

  DelayedPreferencesRepository(this.pendingFuture);

  @override
  Future<String?> getString(String key) => pendingFuture;

  @override
  Future<void> setString(String key, String value) async {}

  @override
  Future<void> remove(String key) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<bool> hasCompletedOnboarding() async => true;

  @override
  Future<void> setOnboardingCompleted(bool isCompleted) async {}

  @override
  Future<PlanningDeadlineConfig?> getDailyPlanningDeadline() async => null;

  @override
  Future<void> setDailyPlanningDeadline(PlanningDeadlineConfig config) async {}

  @override
  Future<DateTime?> getDailyPlanCompletion(DateTime targetDate) async => null;

  @override
  Future<void> setDailyPlanCompletion(
    DateTime targetDate,
    DateTime completedAt,
  ) async {}

  @override
  Future<DateTime?> getDailyPlanMissedAt(DateTime targetDate) async => null;

  @override
  Future<void> setDailyPlanMissed(
    DateTime targetDate,
    DateTime missedAt,
  ) async {}

  @override
  Future<DateTime?> getLastSyncTimestamp() async => null;

  @override
  Future<void> setLastSyncTimestamp(DateTime timestamp) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase sharedDb;

  setUp(() {
    sharedDb = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await sharedDb.close();
  });

  group('Phase 4 — Task 5: Theme Persistence & Anti-Flash Tests', () {
    test('simulates a full app restart: saves custom color, destroys container, boots new container, and restores color', () async {
      const electricCyan = Color(0xFF00E5FF);

      // a) Instantiate the PreferencesRepository and save a custom color (Electric Cyan).
      final firstRepo = PreferencesRepositoryImpl(sharedDb);
      await firstRepo.setString(
        ThemeController.accentColorKey,
        ThemeController.colorToHex(electricCyan),
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(sharedDb),
          preferencesRepositoryProvider.overrideWithValue(firstRepo),
        ],
      );

      final firstColor = await container.read(themeControllerProvider.future);
      expect(firstColor, equals(electricCyan));

      // b) Destroy the container (simulate app close).
      container.dispose();

      // c) Boot a brand new ProviderContainer.
      final secondRepo = PreferencesRepositoryImpl(sharedDb);
      final newContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(sharedDb),
          preferencesRepositoryProvider.overrideWithValue(secondRepo),
        ],
      );
      addTearDown(newContainer.dispose);

      // d) Verify that the new ThemeController automatically initializes with Electric Cyan instead of default Pink.
      final recoveredColor = await newContainer.read(
        themeControllerProvider.future,
      );
      expect(recoveredColor, equals(electricCyan));
      expect(
        newContainer.read(themeControllerProvider).value,
        equals(electricCyan),
      );
    });

    test('e) simulated database failure explicitly falls back to default Pink without crashing', () async {
      final failingContainer = ProviderContainer(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(
            FailingPreferencesRepository(),
          ),
        ],
      );
      addTearDown(failingContainer.dispose);

      final fallbackColor = await failingContainer.read(
        themeControllerProvider.future,
      );
      expect(fallbackColor, equals(AppColors.accent));
      expect(
        failingContainer.read(themeControllerProvider).value,
        equals(AppColors.accent),
      );
    });

    testWidgets(
      'OkoaSemApp renders blank #08080D canvas during initial load, preventing theme flash',
      (tester) async {
        final completer = Completer<String?>();
        final delayedRepo = DelayedPreferencesRepository(completer.future);

        final mockAuthRepo = MockAuthRepository();
        when(() => mockAuthRepo.getCurrentUser()).thenAnswer(
          (_) async => const Result.success(
            UserEntity(
              id: 'test-user',
              email: 'student@okoasem.org',
              displayName: 'Student',
            ),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(sharedDb),
              preferencesRepositoryProvider.overrideWithValue(delayedRepo),
              authRepositoryProvider.overrideWithValue(mockAuthRepo),
              timeServiceProvider.overrideWithValue(
                _BeforeSevenAmTimeService(),
              ),
            ],
            child: const OkoaSemApp(),
          ),
        );

        // Pump frame 0 while theme is still asynchronously loading from SQLite
        await tester.pump();

        // Verify the anti-flash blank canvas is displayed with background #08080D
        final canvasFinder = find.byKey(const Key('startup_anti_flash_canvas'));
        expect(canvasFinder, findsOneWidget);

        final scaffold = tester.widget<Scaffold>(canvasFinder);
        expect(scaffold.backgroundColor, equals(AppColors.background));

        // Verify that no UI content or default pink buttons flash prematurely
        expect(find.byType(HomeScreen), findsNothing);

        // Resolve the async preference fetch with Electric Cyan
        completer.complete('#00E5FF');
        await tester.pumpAndSettle();

        // Verify that the app transitions smoothly to the loaded screen
        expect(canvasFinder, findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('OKOA SEM'), findsOneWidget);
      },
    );
  });
}
