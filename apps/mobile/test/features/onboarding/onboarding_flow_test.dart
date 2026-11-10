import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/dashboard/presentation/screens/home_screen.dart';
import 'package:mobile/main.dart';
import 'package:mobile/shared/widgets/spatial_theme_gradient_slider.dart';
import 'package:mocktail/mocktail.dart';

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

void main() {
  late MockPreferencesRepository mockPreferencesRepository;
  late MockAuthRepository mockAuthRepository;
  late MockTaskRepository mockTaskRepository;

  const testUser = UserEntity(
    id: 'student-onboarding-123',
    email: 'onboarding@university.edu',
    displayName: 'Jordan Lee',
  );

  setUp(() {
    mockPreferencesRepository = MockPreferencesRepository();
    mockAuthRepository = MockAuthRepository();
    mockTaskRepository = MockTaskRepository();

    when(() => mockPreferencesRepository.getString(any()))
        .thenAnswer((_) async => null);
    when(() => mockPreferencesRepository.setOnboardingCompleted(any()))
        .thenAnswer((_) async {});
    when(() => mockAuthRepository.getCurrentUser())
        .thenAnswer((_) async => const Result.success(null));
    when(() => mockTaskRepository.getAllTasks()).thenAnswer((_) async => []);
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(
          mockPreferencesRepository,
        ),
        authRepositoryProvider.overrideWithValue(mockAuthRepository),
        taskRepositoryProvider.overrideWithValue(mockTaskRepository),
      ],
      child: const OkoaSemApp(),
    );
  }

  group('Phase 5 — Task 5: Onboarding Flow Widget & Routing Tests', () {
    testWidgets('a) fresh app boots into OnboardingScreen when not completed', (
      tester,
    ) async {
      when(() => mockPreferencesRepository.hasCompletedOnboarding())
          .thenAnswer((_) async => false);

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('Welcome to OKOA SEM'), findsOneWidget);
      expect(find.byKey(const Key('onboarding_skip_button')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_next_button')), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets(
      'navigates through all 4 onboarding pages and embeds appearance section',
      (tester) async {
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => false);

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        // Page 1: Welcome
        expect(find.text('Welcome to OKOA SEM'), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);

        // Tap Next -> Page 2: Commitments
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();

        expect(find.text('Strict Commitments & Overrides'), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);

        // Tap Next -> Page 3: Appearance
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();

        expect(find.text('Personalize Your Theme'), findsOneWidget);
        expect(find.text('Spatial Theme Color'), findsOneWidget);
        expect(find.byType(SpatialThemeGradientSlider), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);

        // Tap Next -> Page 4: Permissions
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();

        expect(find.text('Enforcement Permissions'), findsOneWidget);
        expect(find.text('Privacy-First Architecture'), findsOneWidget);
        expect(find.text('Get Started'), findsOneWidget);
      },
    );

    testWidgets(
      'b) completing onboarding successfully saves preference and routes out to LoginScreen',
      (tester) async {
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => false);

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        // Advance to page 4
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();

        // Tap "Get Started"
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();

        // Verify preference saved
        verify(() => mockPreferencesRepository.setOnboardingCompleted(true))
            .called(1);

        // Verify transitioned to LoginScreen
        expect(find.byType(OnboardingScreen), findsNothing);
        expect(find.text('Sign In to OKOA SEM'), findsOneWidget);
      },
    );

    testWidgets(
      'skipping onboarding saves preference and routes to LoginScreen',
      (tester) async {
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => false);

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.text('Welcome to OKOA SEM'), findsOneWidget);

        // Tap Skip on Page 1
        await tester.tap(find.byKey(const Key('onboarding_skip_button')));
        await tester.pumpAndSettle();

        verify(() => mockPreferencesRepository.setOnboardingCompleted(true))
            .called(1);
        expect(find.byType(OnboardingScreen), findsNothing);
        expect(find.text('Sign In to OKOA SEM'), findsOneWidget);
      },
    );

    testWidgets(
      'c) returning unauthenticated user bypasses OnboardingScreen to LoginScreen',
      (tester) async {
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => true);
        when(() => mockAuthRepository.getCurrentUser())
            .thenAnswer((_) async => const Result.success(null));

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingScreen), findsNothing);
        expect(find.text('Sign In to OKOA SEM'), findsOneWidget);
      },
    );

    testWidgets(
      'returning authenticated user bypasses OnboardingScreen to HomeScreen',
      (tester) async {
        when(() => mockPreferencesRepository.hasCompletedOnboarding())
            .thenAnswer((_) async => true);
        when(() => mockAuthRepository.getCurrentUser())
            .thenAnswer((_) async => const Result.success(testUser));

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('OKOA SEM'), findsOneWidget);
        expect(find.text('Sign In to OKOA SEM'), findsNothing);
      },
    );
  });
}
