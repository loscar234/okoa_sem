import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/services/daily_plan_eligibility.dart';

/// Watches the clock, authentication state, and local schedule database to enforce
/// the offline-capable 7:00 AM unplanned-day lockdown rule.
class LockdownController extends AsyncNotifier<bool> {
  /// Communication channel to native Android Kotlin lockdown enforcement.
  static const MethodChannel _platform = MethodChannel(
    'com.okoasem.mobile/lockdown',
  );

  Timer? _boundaryTimer;
  Timer? _pollingTimer;

  /// Pushes the current authentication flag to native Android preferences so
  /// background services only enforce unplanned-day lockdown while signed in.
  static Future<void> syncNativeAuthState(bool isAuthenticated) async {
    try {
      await _platform.invokeMethod('setUserAuthenticated', {
        'authenticated': isAuthenticated,
      });
      if (!isAuthenticated) {
        await _platform.invokeMethod('disableLockdown');
      }
    } catch (e, st) {
      AppLogger.instance.warning(
        'Failed to sync native lockdown auth state: $e',
        e,
        st,
      );
    }
  }

  @override
  Future<bool> build() async {
    _boundaryTimer?.cancel();
    _pollingTimer?.cancel();

    ref.onDispose(() {
      _boundaryTimer?.cancel();
      _pollingTimer?.cancel();
      try {
        _platform.setMethodCallHandler(null);
      } catch (_) {}
    });

    try {
      _platform.setMethodCallHandler((call) async {
        if (call.method == 'onTotalLockdownTriggered' && ref.mounted) {
          await reevaluate();
        }
        return null;
      });
    } catch (_) {}

    final authAsync = ref.watch(authControllerProvider);
    if (authAsync.isLoading && !authAsync.hasValue) {
      return false;
    }

    final isAuthenticated = authAsync.value != null;
    unawaited(syncNativeAuthState(isAuthenticated));

    try {
      final now = ref.read(timeServiceProvider).now();
      final isLocked = await _evaluateLockdown(
        isAuthenticated: isAuthenticated,
        localNow: now,
      );
      if (!ref.mounted) return false;
      _scheduleTimers(now);
      unawaited(
        _syncNativeLockdown(
          isLocked,
          dayKey: DailyPlanEligibility.formatDateKey(now),
        ),
      );
      return isLocked;
    } catch (e, st) {
      AppLogger.instance.warning('Error in LockdownController: $e', e, st);
      return false;
    }
  }

  Future<bool> _evaluateLockdown({
    required bool isAuthenticated,
    required DateTime localNow,
  }) async {
    if (!isAuthenticated) {
      return false;
    }
    if (localNow.hour < DailyPlanEligibility.lockdownStartHour) {
      return false;
    }

    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final taskRepository = ref.read(taskRepositoryProvider);

    final allTasks = await taskRepository.getAllTasks();
    final allTemplates = await scheduleRepository.getAllTemplates();
    final occurrencesToday = await scheduleRepository.getOccurrencesForDate(
      localNow,
    );

    return DailyPlanEligibility.shouldLockdownAt(
      isAuthenticated: isAuthenticated,
      localNow: localNow,
      tasks: allTasks,
      templates: allTemplates,
      occurrencesForDate: occurrencesToday,
    );
  }

  void _scheduleTimers(DateTime now) {
    _boundaryTimer?.cancel();
    _pollingTimer?.cancel();

    final DateTime nextBoundary;
    if (now.hour < DailyPlanEligibility.lockdownStartHour) {
      nextBoundary = DateTime(
        now.year,
        now.month,
        now.day,
        DailyPlanEligibility.lockdownStartHour,
        0,
        1,
      );
    } else {
      nextBoundary = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 1, seconds: 2));
    }

    final delta = nextBoundary.difference(now);
    final safeDelay = delta.isNegative ? const Duration(seconds: 1) : delta;
    _boundaryTimer = Timer(safeDelay, () {
      if (ref.mounted) {
        unawaited(reevaluate());
      }
    });

    // Periodic safety check catches OS wall-clock or timezone shifts while app stays open.
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (ref.mounted) {
        unawaited(reevaluate());
      }
    });
  }

  /// Re-evaluates lockdown status immediately (e.g. on app resume, task/schedule
  /// mutations, logout, or crossing 07:00 / midnight boundaries).
  Future<void> reevaluate() async {
    try {
      if (!ref.mounted) return;
      final authAsync = ref.read(authControllerProvider);
      if (authAsync.isLoading && !authAsync.hasValue) {
        return;
      }

      final isAuthenticated = authAsync.value != null;
      unawaited(syncNativeAuthState(isAuthenticated));

      final now = ref.read(timeServiceProvider).now();
      final isLocked = await _evaluateLockdown(
        isAuthenticated: isAuthenticated,
        localNow: now,
      );
      if (!ref.mounted) return;

      _scheduleTimers(now);
      if (state.value != isLocked || state.isLoading || state.hasError) {
        state = AsyncData(isLocked);
      }
      unawaited(
        _syncNativeLockdown(
          isLocked,
          dayKey: DailyPlanEligibility.formatDateKey(now),
        ),
      );
    } catch (e, st) {
      AppLogger.instance.warning(
        'Error in LockdownController.reevaluate: $e',
        e,
        st,
      );
    }
  }

  /// Tells Android native services to enable or disable physical app lockdown.
  Future<void> _syncNativeLockdown(bool isLocked, {String? dayKey}) async {
    try {
      if (isLocked) {
        await _platform.invokeMethod('enableLockdown', {'dayKey': ?dayKey});
      } else {
        await _platform.invokeMethod('disableLockdown', {'dayKey': ?dayKey});
      }
    } catch (e, st) {
      AppLogger.instance.warning('Failed to sync native lockdown: $e', e, st);
    }
  }
}

final lockdownControllerProvider =
    AsyncNotifierProvider<LockdownController, bool>(LockdownController.new);
