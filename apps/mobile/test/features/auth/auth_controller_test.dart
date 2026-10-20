import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository mockAuthRepository;
  late ProviderContainer container;

  const testUser = UserEntity(
    id: 'test-user-123',
    email: 'student@university.edu',
    displayName: 'Alex Morgan',
  );

  setUp(() {
    mockAuthRepository = MockAuthRepository();
  });

  tearDown(() {
    container.dispose();
  });

  group('AuthController Unit Tests', () {
    test('initial state builds as null when no session is cached', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(null));

      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );

      final user = await container.read(authControllerProvider.future);
      expect(user, isNull);
    });

    test('initial state restores cached user profile if present', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(testUser));

      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );

      final user = await container.read(authControllerProvider.future);
      expect(user, equals(testUser));
    });

    test('login updates state to AsyncData(user) on success', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(null));
      when(
        () => mockAuthRepository.login(
          email: 'student@university.edu',
          password: 'Password123',
        ),
      ).thenAnswer((_) async => const Result.success(testUser));

      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );

      final notifier = container.read(authControllerProvider.notifier);
      await container.read(authControllerProvider.future);

      final result = await notifier.login(
        email: 'student@university.edu',
        password: 'Password123',
      );

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, equals(testUser));
      expect(container.read(authControllerProvider).value, equals(testUser));
    });

    test('mocked network failure safely reports error and does not authenticate user', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(null));
      when(
        () => mockAuthRepository.login(
          email: 'student@university.edu',
          password: 'Password123',
        ),
      ).thenAnswer(
        (_) async => const Result.failure(
          PlatformFailure('Unable to connect to the authentication server.'),
        ),
      );

      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );

      final notifier = container.read(authControllerProvider.notifier);
      await container.read(authControllerProvider.future);

      final result = await notifier.login(
        email: 'student@university.edu',
        password: 'Password123',
      );

      expect(result.isFailure, isTrue);
      expect(result.failureOrNull, isA<PlatformFailure>());
      // Verification: State is an error and user is definitely NOT authenticated
      expect(container.read(authControllerProvider).hasError, isTrue);
      expect(container.read(authControllerProvider).value, isNull);
    });

    test('register updates state to AsyncData(user) on success', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(null));
      when(
        () => mockAuthRepository.register(
          email: 'student@university.edu',
          password: 'Password123',
          displayName: 'Alex Morgan',
        ),
      ).thenAnswer((_) async => const Result.success(testUser));

      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );

      final notifier = container.read(authControllerProvider.notifier);
      await container.read(authControllerProvider.future);

      final result = await notifier.register(
        email: 'student@university.edu',
        password: 'Password123',
        displayName: 'Alex Morgan',
      );

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, equals(testUser));
      expect(container.read(authControllerProvider).value, equals(testUser));
    });

    test(
      'repeated submissions are controlled and rejected while isLoading',
      () async {
        final completer = Completer<Result<UserEntity>>();
        when(() => mockAuthRepository.getCurrentUser())
            .thenAnswer((_) async => const Result.success(null));
        when(
          () => mockAuthRepository.login(
            email: 'student@university.edu',
            password: 'Password123',
          ),
        ).thenAnswer((_) => completer.future);

        container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepository),
          ],
        );

        final notifier = container.read(authControllerProvider.notifier);
        await container.read(authControllerProvider.future);

        // Trigger first submission (which hangs waiting for completer)
        final firstFuture = notifier.login(
          email: 'student@university.edu',
          password: 'Password123',
        );

        expect(container.read(authControllerProvider).isLoading, isTrue);

        // Attempt second submission immediately while isLoading is active
        final secondResult = await notifier.login(
          email: 'student@university.edu',
          password: 'Password123',
        );

        expect(secondResult.isFailure, isTrue);
        expect(secondResult.failureOrNull, isA<ValidationFailure>());
        expect(
          secondResult.failureOrNull!.message,
          contains('already in progress'),
        );

        // Complete the first call
        completer.complete(const Result.success(testUser));
        final firstResult = await firstFuture;
        expect(firstResult.isSuccess, isTrue);
        expect(container.read(authControllerProvider).value, equals(testUser));
      },
    );

    test('logout clears user state and deletes stored credentials', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(testUser));
      when(() => mockAuthRepository.logout())
          .thenAnswer((_) async => const Result.success(null));

      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );

      final notifier = container.read(authControllerProvider.notifier);
      await container.read(authControllerProvider.future);

      expect(container.read(authControllerProvider).value, equals(testUser));

      await notifier.logout();

      expect(container.read(authControllerProvider).value, isNull);
      verify(() => mockAuthRepository.logout()).called(1);
    });

    test('login catches unexpected exception, sets AsyncError, and returns Failure', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(null));
      when(
        () => mockAuthRepository.login(
          email: 'student@university.edu',
          password: 'Password123',
        ),
      ).thenThrow(Exception('Simulated crash / OEM keystore failure'));

      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );

      final notifier = container.read(authControllerProvider.notifier);
      await container.read(authControllerProvider.future);

      final result = await notifier.login(
        email: 'student@university.edu',
        password: 'Password123',
      );

      expect(result.isFailure, isTrue);
      expect(result.failureOrNull, isA<PlatformFailure>());
      expect(
        result.failureOrNull!.message,
        contains('unexpected error occurred'),
      );
      expect(container.read(authControllerProvider).hasError, isTrue);
    });

    test('register catches unexpected exception, sets AsyncError, and returns Failure', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => const Result.success(null));
      when(
        () => mockAuthRepository.register(
          email: 'student@university.edu',
          password: 'Password123',
          displayName: 'Alex Morgan',
        ),
      ).thenThrow(Exception('Simulated registration network exception'));

      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
        ],
      );

      final notifier = container.read(authControllerProvider.notifier);
      await container.read(authControllerProvider.future);

      final result = await notifier.register(
        email: 'student@university.edu',
        password: 'Password123',
        displayName: 'Alex Morgan',
      );

      expect(result.isFailure, isTrue);
      expect(result.failureOrNull, isA<PlatformFailure>());
      expect(
        result.failureOrNull!.message,
        contains('unexpected error occurred'),
      );
      expect(container.read(authControllerProvider).hasError, isTrue);
    });
  });
}
