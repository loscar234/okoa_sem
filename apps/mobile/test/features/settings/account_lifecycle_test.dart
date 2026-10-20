import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:mobile/features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'package:mobile/features/settings/presentation/account_lifecycle_section.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late PreferencesRepository prefsRepo;
  late MockAuthRepository mockAuthRepo;

  const testUser = UserEntity(
    id: 'user-delete-test-id',
    email: 'student.delete@university.edu',
    displayName: 'Student Deletable',
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    prefsRepo = PreferencesRepositoryImpl(db);
    mockAuthRepo = MockAuthRepository();

    when(() => mockAuthRepo.getCurrentUser())
        .thenAnswer((_) async => const Result.success(testUser));
    when(() => mockAuthRepo.deleteAccount())
        .thenAnswer((_) async => const Result.success(null));
  });

  tearDown(() async {
    await db.close();
  });

  group('AccountLifecycleSection Presentation & Lifecycle Tests', () {
    testWidgets('1. Renders Delete Account button with destructive styling', (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          preferencesRepositoryProvider.overrideWithValue(prefsRepo),
          authRepositoryProvider.overrideWithValue(mockAuthRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: AccountLifecycleSection()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delete_account_button')), findsOneWidget);
      expect(find.text('Delete Account'), findsOneWidget);
      expect(find.text('Account & Data Privacy'), findsOneWidget);
    });

    testWidgets(
      '2. Tapping Delete Account displays confirmation dialog with strict warning',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            preferencesRepositoryProvider.overrideWithValue(prefsRepo),
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(body: AccountLifecycleSection()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('delete_account_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.text(
            'This will permanently delete all your cloud data. This cannot be undone.',
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('cancel_delete_account_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('confirm_delete_account_button')),
          findsOneWidget,
        );

        // Cancel dismisses dialog without calling delete
        await tester.tap(find.byKey(const Key('cancel_delete_account_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        verifyNever(() => mockAuthRepo.deleteAccount());
      },
    );

    testWidgets(
      '3. Confirming deletion executes API call, clears storage, and wipes database',
      (tester) async {
        // Seed pre-existing task and preference records
        await prefsRepo.setOnboardingCompleted(true);
        await db
            .into(db.localTasks)
            .insert(
              LocalTasksCompanion.insert(
                id: 'local-task-to-delete',
                title: 'Study Architecture',
                createdAt: DateTime.now().toUtc(),
                updatedAt: DateTime.now().toUtc(),
              ),
            );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            preferencesRepositoryProvider.overrideWithValue(prefsRepo),
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(body: AccountLifecycleSection()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Delete Account and confirm
        await tester.tap(find.byKey(const Key('delete_account_button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('confirm_delete_account_button')),
        );
        await tester.pumpAndSettle();

        // Verify remote API call was made
        verify(() => mockAuthRepo.deleteAccount()).called(1);

        // Verify local database wiped
        final remainingTasks = await db.select(db.localTasks).get();
        expect(remainingTasks, isEmpty);

        // Verify onboarding reset
        final onboardingState = await container.read(
          onboardingControllerProvider.future,
        );
        expect(onboardingState, isFalse);

        // Verify auth session reset to null
        final authState = await container.read(authControllerProvider.future);
        expect(authState, isNull);
      },
    );
  });
}
