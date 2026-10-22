import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/main.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

void main() {
  late MockAuthRepository mockAuthRepository;
  late MockPreferencesRepository mockPreferencesRepository;
  late MockTaskRepository mockTaskRepository;

  const testUser = UserEntity(
    id: 'user-recovery-123',
    email: 'student@university.edu',
    displayName: 'Alex Morgan',
  );

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    mockPreferencesRepository = MockPreferencesRepository();
    mockTaskRepository = MockTaskRepository();

    when(() => mockPreferencesRepository.getString(any()))
        .thenAnswer((_) async => null);
    when(() => mockPreferencesRepository.hasCompletedOnboarding())
        .thenAnswer((_) async => true);
    when(() => mockPreferencesRepository.setOnboardingCompleted(any()))
        .thenAnswer((_) async {});
    when(() => mockTaskRepository.getAllTasks()).thenAnswer((_) async => []);
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockAuthRepository),
        preferencesRepositoryProvider.overrideWithValue(
          mockPreferencesRepository,
        ),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
      ],
      child: const OkoaSemApp(),
    );
  }

  group('Application Startup Recovery Tests (Phase 5 Task 4)', () {
    testWidgets('shows anti-flash canvas while auth session is recovering', (
      tester,
    ) async {
      final completer = Completer<Result<UserEntity?>>();
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) => completer.future);

      await tester.pumpWidget(buildApp());
      await tester.pump();

      // Verify the anti-flash blank canvas is displayed
      expect(
        find.byKey(const Key('startup_anti_flash_canvas')),
        findsOneWidget,
      );
      expect(find.text('Sign In to OKOA SEM'), findsNothing);
      expect(find.byType(HomeScreen), findsNothing);

      // Resolve with null (no user logged in)
      completer.complete(const Result.success(null));
      await tester.pumpAndSettle();

      // Verify transitions to LoginScreen
      expect(find.byKey(const Key('startup_anti_flash_canvas')), findsNothing);
      expect(find.text('Sign In to OKOA SEM'), findsOneWidget);
    });

    testWidgets('routes to HomeScreen when active session is recovered', (
      tester,
    ) async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(testUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('OKOA SEM'), findsOneWidget);
      expect(find.text('Sign In to OKOA SEM'), findsNothing);
    });

    testWidgets('routes to LoginScreen when session is null or expired', (
      tester,
    ) async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(null));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.text('Sign In to OKOA SEM'), findsOneWidget);
      expect(find.byKey(const Key('login_email_input')), findsOneWidget);
      expect(find.byKey(const Key('login_password_input')), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
    });
  });
}
