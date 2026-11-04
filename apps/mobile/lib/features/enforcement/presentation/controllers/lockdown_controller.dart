import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/repository_providers.dart';

/// Watches the clock and database to enforce the strict 7:00 AM planning rule.
class LockdownController extends AsyncNotifier<bool> {
  // Communication channel to native Android Kotlin code
  static const _platform = MethodChannel('com.okoasem.mobile/lockdown');

  @override
  Future<bool> build() async {
    try {
      final isLocked = await _checkLockdownStatus();
      await _syncNativeLockdown(isLocked);
      return isLocked;
    } catch (e, st) {
      AppLogger.instance.warning('Error in LockdownController: $e', e, st);
      return false;
    }
  }

  Future<bool> _checkLockdownStatus() async {
    final now = DateTime.now();

    // 1. If it's before 7:00 AM, no lockdown
    if (now.hour < 7) {
      return false;
    }

    // 2. Check if the user has a ScheduleTemplate for today.
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final dateKey = '$y-$m-$d';

    final allTemplates = await scheduleRepository.getAllTemplates();
    final todayWeekday = now.weekday; // 1 = Monday, 7 = Sunday

    final hasTemplateToday = allTemplates.any((t) {
      if (t.dateKey == dateKey) return true;
      if (t.recurrenceRules.contains(todayWeekday)) return true;
      return false;
    });

    if (hasTemplateToday) {
      return false; // Day is planned -> unlock!
    }

    // 3. Check if any active occurrences exist for today
    final occurrencesToday = await scheduleRepository.getOccurrencesForDate(
      now,
    );
    if (occurrencesToday.isNotEmpty) {
      return false;
    }

    // 4. NEW FIX: Check if the user has manually created ANY tasks today.
    // This ensures the wall drops immediately even if template creation is delayed.
    final taskRepository = ref.read(taskRepositoryProvider);
    final allTasks = await taskRepository.getAllTasks();
    final hasTaskToday = allTasks.any((t) {
      final localCreated = t.createdAt.toLocal();
      return localCreated.year == now.year &&
          localCreated.month == now.month &&
          localCreated.day == now.day;
    });

    if (hasTaskToday) {
      return false; // User created a task today -> unlock!
    }

    // Passed 7:00 AM and NO schedule/task for today -> LOCKDOWN
    return true;
  }

  /// Call this after the user creates a schedule/task to immediately remove the lock
  Future<void> reevaluate() async {
    try {
      if (!ref.mounted) return;
      state = const AsyncLoading();
      final isLocked = await _checkLockdownStatus();
      if (!ref.mounted) return;
      await _syncNativeLockdown(isLocked); // Tell Android to un-pin the screen
      if (!ref.mounted) return;
      state = AsyncData(isLocked);
    } catch (e, st) {
      AppLogger.instance.warning(
        'Error in LockdownController.reevaluate: $e',
        e,
        st,
      );
    }
  }

  /// Tells the Android OS to physically lock or unlock the Home gestures
  Future<void> _syncNativeLockdown(bool isLocked) async {
    try {
      if (isLocked) {
        await _platform.invokeMethod('enableLockdown');
      } else {
        await _platform.invokeMethod('disableLockdown');
      }
    } catch (e, st) {
      AppLogger.instance.warning('Failed to sync native lockdown: $e', e, st);
    }
  }
}

final lockdownControllerProvider =
    AsyncNotifierProvider<LockdownController, bool>(LockdownController.new);
