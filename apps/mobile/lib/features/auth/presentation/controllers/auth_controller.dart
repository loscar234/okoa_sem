import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/utilities/result.dart';
import '../../domain/entities/user_entity.dart';

/// Riverpod AsyncNotifier managing the authenticated user state and session actions.
class AuthController extends AsyncNotifier<UserEntity?> {
  @override
  Future<UserEntity?> build() async {
    final authRepository = ref.watch(authRepositoryProvider);
    final result = await authRepository.getCurrentUser();

    return result.when(onSuccess: (user) => user, onFailure: (_) => null);
  }

  /// Attempts to authenticate the student with [email] and [password].
  Future<Result<UserEntity>> login({
    required String email,
    required String password,
  }) async {
    if (state.isLoading) {
      return const Result.failure(
        ValidationFailure('Authentication request already in progress.'),
      );
    }

    state = const AsyncLoading();

    final authRepository = ref.read(authRepositoryProvider);
    final result = await authRepository.login(email: email, password: password);

    return result.when(
      onSuccess: (user) {
        state = AsyncData(user);
        return Result.success(user);
      },
      onFailure: (failure) {
        state = AsyncError(failure.message, StackTrace.current);
        return Result.failure(failure);
      },
    );
  }

  /// Registers a new student user and establishes an authenticated session.
  Future<Result<UserEntity>> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (state.isLoading) {
      return const Result.failure(
        ValidationFailure('Registration request already in progress.'),
      );
    }

    state = const AsyncLoading();

    final authRepository = ref.read(authRepositoryProvider);
    final result = await authRepository.register(
      email: email,
      password: password,
      displayName: displayName,
    );

    return result.when(
      onSuccess: (user) {
        state = AsyncData(user);
        return Result.success(user);
      },
      onFailure: (failure) {
        state = AsyncError(failure.message, StackTrace.current);
        return Result.failure(failure);
      },
    );
  }

  /// Clears stored credentials and resets user state to unauthenticated (`null`).
  Future<void> logout() async {
    state = const AsyncLoading();
    final authRepository = ref.read(authRepositoryProvider);
    await authRepository.logout();
    state = const AsyncData(null);
  }

  /// Resets an active error state back to clean idle data.
  void clearError() {
    if (state.hasError) {
      state = AsyncData(state.value);
    }
  }

  /// Handles forced local session expiration (e.g. from failed token refresh).
  void handleSessionExpired() {
    state = const AsyncData(null);
  }
}

/// Provider exposing the [AuthController] and authenticated [UserEntity?].
final authControllerProvider =
    AsyncNotifierProvider<AuthController, UserEntity?>(AuthController.new);
