import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/network_providers.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/utilities/result.dart';
import '../../data/remote_auth_repository_impl.dart';
import '../../domain/entities/user_entity.dart';
import '../../../enforcement/presentation/controllers/lockdown_controller.dart';
import '../../../onboarding/presentation/controllers/onboarding_controller.dart';

/// Tracks whether the initial application startup authentication session check is in progress.
///
/// Starts as `true` on cold boot, and resolves to `false` once initial session restoration
/// completes. This state is strictly separated from user-initiated login submissions so that
/// submitting credentials does not trigger the application root anti-flash canvas.
class AuthBootstrapNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void completeBootstrap() {
    state = false;
  }
}

/// Provider exposing whether initial application session bootstrap is currently active.
final authBootstrapProvider = NotifierProvider<AuthBootstrapNotifier, bool>(
  AuthBootstrapNotifier.new,
);

/// Riverpod AsyncNotifier managing the authenticated user state and session actions.
class AuthController extends AsyncNotifier<UserEntity?> {
  bool _isAuthenticating = false;

  @override
  Future<UserEntity?> build() async {
    final authRepository = ref.watch(authRepositoryProvider);
    UserEntity? resolvedUser;
    try {
      final result = await authRepository.getCurrentUser();

      resolvedUser = await result.when(
        onSuccess: (user) async => user,
        onFailure: (_) async => await _recoverFromSecureStorage(),
      );
    } catch (e) {
      AppLogger.instance.warning(
        'Network or repository error during session check: $e. Falling back to local secure storage.',
      );
      resolvedUser = await _recoverFromSecureStorage();
    } finally {
      ref.read(authBootstrapProvider.notifier).completeBootstrap();
    }
    unawaited(LockdownController.syncNativeAuthState(resolvedUser != null));
    return resolvedUser;
  }

  Future<UserEntity?> _recoverFromSecureStorage() async {
    try {
      final storage = ref.read(secureStorageProvider);
      final userJson = await storage.read(
        key: RemoteAuthRepositoryImpl.userProfileKey,
      );
      final token = await storage.read(
        key: RemoteAuthRepositoryImpl.accessTokenKey,
      );
      if (userJson != null && token != null) {
        final map = jsonDecode(userJson) as Map<String, dynamic>;
        final user = UserEntity.fromMap(map);
        AppLogger.instance.info(
          'Recovered session from offline cache: ${user.email}',
        );
        return user;
      }
    } catch (e, st) {
      AppLogger.instance.error('Failed reading offline session cache', e, st);
    }
    return null;
  }

  /// Attempts to authenticate the student with [email] and [password].
  Future<Result<UserEntity>> login({
    required String email,
    required String password,
  }) async {
    if (_isAuthenticating) {
      return const Result.failure(
        ValidationFailure('Authentication request already in progress.'),
      );
    }

    _isAuthenticating = true;
    state = const AsyncLoading();

    try {
      final authRepository = ref.read(authRepositoryProvider);
      final result = await authRepository.login(
        email: email,
        password: password,
      );

      switch (result) {
        case Success(:final value):
          unawaited(LockdownController.syncNativeAuthState(true));
          state = AsyncData(value);
          return Result.success(value);
        case FailureResult(:final failure):
          unawaited(LockdownController.syncNativeAuthState(false));
          state = AsyncError(failure.message, StackTrace.current);
          return Result.failure(failure);
      }
    } catch (e, st) {
      AppLogger.instance.error(
        'Unexpected exception during login in AuthController',
        e,
        st,
      );
      final failure = PlatformFailure(
        'An unexpected error occurred during login. Please try again.',
        e,
      );
      state = AsyncError(failure.message, st);
      return Result.failure(failure);
    } finally {
      _isAuthenticating = false;
    }
  }

  /// Registers a new student user and establishes an authenticated session.
  Future<Result<UserEntity>> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (_isAuthenticating) {
      return const Result.failure(
        ValidationFailure('Registration request already in progress.'),
      );
    }

    _isAuthenticating = true;
    state = const AsyncLoading();

    try {
      final authRepository = ref.read(authRepositoryProvider);
      final result = await authRepository.register(
        email: email,
        password: password,
        displayName: displayName,
      );

      switch (result) {
        case Success(:final value):
          unawaited(LockdownController.syncNativeAuthState(true));
          state = AsyncData(value);
          return Result.success(value);
        case FailureResult(:final failure):
          unawaited(LockdownController.syncNativeAuthState(false));
          state = AsyncError(failure.message, StackTrace.current);
          return Result.failure(failure);
      }
    } catch (e, st) {
      AppLogger.instance.error(
        'Unexpected exception during registration in AuthController',
        e,
        st,
      );
      final failure = PlatformFailure(
        'An unexpected error occurred during registration. Please try again.',
        e,
      );
      state = AsyncError(failure.message, st);
      return Result.failure(failure);
    } finally {
      _isAuthenticating = false;
    }
  }

  /// Clears stored credentials and resets user state to unauthenticated (`null`).
  Future<void> logout() async {
    state = const AsyncLoading();
    unawaited(LockdownController.syncNativeAuthState(false));
    try {
      final authRepository = ref.read(authRepositoryProvider);
      await authRepository.logout();
    } catch (e, st) {
      AppLogger.instance.error('Unexpected error during logout', e, st);
    } finally {
      unawaited(LockdownController.syncNativeAuthState(false));
      state = const AsyncData(null);
    }
  }

  /// Permanently deletes the student account from cloud, wipes all local
  /// SQLite tables, clears secure storage & preferences, and resets state.
  Future<Result<void>> deleteAccount() async {
    state = const AsyncLoading();
    final authRepository = ref.read(authRepositoryProvider);
    final database = ref.read(appDatabaseProvider);
    final preferences = ref.read(preferencesRepositoryProvider);

    final result = await authRepository.deleteAccount();

    // Wipe local preferences
    try {
      await preferences.clear();
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to clear preferences during account deletion',
        e,
        st,
      );
    }

    // Wipe all local Drift tables
    try {
      await database.transaction(() async {
        await database.delete(database.localSyncQueue).go();
        await database.delete(database.localOverrideRecords).go();
        await database.delete(database.localCompletionRecords).go();
        await database.delete(database.localScheduleOccurrences).go();
        await database.delete(database.localScheduleTemplates).go();
        await database.delete(database.localOverrides).go();
        await database.delete(database.localTasks).go();
        await database.delete(database.appPreferences).go();
      });
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to wipe local database during account deletion',
        e,
        st,
      );
    }

    // Reset onboarding state
    try {
      await ref.read(onboardingControllerProvider.notifier).resetOnboarding();
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to reset onboarding during account deletion',
        e,
        st,
      );
    }

    unawaited(LockdownController.syncNativeAuthState(false));
    state = const AsyncData(null);
    return result;
  }

  // --- NEW: Password Recovery State Management ---

  /// Requests a password reset code to be sent to the user's email.
  Future<void> forgotPassword(String email) async {
    try {
      final authRepo =
          ref.read(authRepositoryProvider) as RemoteAuthRepositoryImpl;
      await authRepo.forgotPassword(email);
    } catch (e, st) {
      AppLogger.instance.error('Forgot password request failed', e, st);
      rethrow;
    }
  }

  /// Submits the 6-digit code and the new password to complete recovery.
  Future<void> resetPassword(
    String email,
    String code,
    String newPassword,
  ) async {
    try {
      final authRepo =
          ref.read(authRepositoryProvider) as RemoteAuthRepositoryImpl;
      await authRepo.resetPassword(email, code, newPassword);
    } catch (e, st) {
      AppLogger.instance.error('Reset password request failed', e, st);
      rethrow;
    }
  }

  // -----------------------------------------------

  /// Resets an active error state back to clean idle data.
  void clearError() {
    if (state.hasError) {
      state = AsyncData(state.value);
    }
  }

  /// Handles forced local session expiration (e.g. from failed token refresh).
  void handleSessionExpired() {
    unawaited(LockdownController.syncNativeAuthState(false));
    state = const AsyncData(null);
  }
}

/// Provider exposing the [AuthController] and authenticated [UserEntity?].
final authControllerProvider =
    AsyncNotifierProvider<AuthController, UserEntity?>(AuthController.new);
