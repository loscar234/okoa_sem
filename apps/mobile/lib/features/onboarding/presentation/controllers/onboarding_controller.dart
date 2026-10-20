import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/repository_providers.dart';

/// Riverpod state controller managing whether the user has completed onboarding.
class OnboardingController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    try {
      final repository = ref.watch(preferencesRepositoryProvider);
      return await repository.hasCompletedOnboarding();
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to read onboarding state from preferences; defaulting to false',
        e,
        st,
      );
      return false;
    }
  }

  /// Persists onboarding completion status and updates state.
  Future<void> completeOnboarding() async {
    final repository = ref.read(preferencesRepositoryProvider);
    try {
      await repository.setOnboardingCompleted(true);
      state = const AsyncData(true);
      AppLogger.instance.info('Onboarding completed and persisted.');
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to persist onboarding completion',
        e,
        st,
      );
      // Ensure in-memory state progresses so user is not trapped on failure
      state = const AsyncData(true);
    }
  }

  /// Resets onboarding status back to false.
  Future<void> resetOnboarding() async {
    final repository = ref.read(preferencesRepositoryProvider);
    try {
      await repository.setOnboardingCompleted(false);
    } catch (_) {}
    state = const AsyncData(false);
  }
}

/// Provider exposing [OnboardingController] and whether onboarding has been completed.
final onboardingControllerProvider =
    AsyncNotifierProvider<OnboardingController, bool>(OnboardingController.new);
