import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/repository_providers.dart';

/// Watches the clock and database to enforce the 7:00 AM planning rule.
class LockdownController extends AsyncNotifier<bool> {
  // Communication channel to native Android Kotlin code
  static const _platform = MethodChannel('com.okoasem.mobile/lockdown');

  @override
  Future<bool> build() async {
    final isLocked = await _checkLockdownStatus();
    await _syncNativeLockdown(isLocked);
    return isLocked;
  }

  Future<bool> _checkLockdownStatus() async {
    final now = DateTime.now();
    
    // 1. If it's before 7:00 AM, no lockdown
    // (Keep your temporary test rule here if you want to test: now.hour < 0)
    if (now.hour < 7) {
      return false;
    }

    // 2. Check if the user has ANY tasks scheduled for today.
    // We use the existing TaskRepository to fetch tasks and verify the date.
    final taskRepository = ref.read(taskRepositoryProvider);
    final allTasks = await taskRepository.getAllTasks();
    
    // Get the exact start time of today (Midnight)
    final startOfDay = DateTime(now.year, now.month, now.day);

    // Check if any task was created today
    final hasTaskToday = allTasks.any((task) {
      // Task entity saves in UTC, so we convert it back to local time to compare
      final localCreatedAt = task.createdAt.toLocal();
      return localCreatedAt.isAfter(startOfDay) || localCreatedAt.isAtSameMomentAs(startOfDay);
    });

    if (!hasTaskToday) {
      return true; // No tasks created today -> TOTAL LOCKDOWN CONTINUES
    }

    return false; // A task was created today -> UNLOCK THE PHONE!
  }
  
  /// Call this after the user creates a task to immediately remove the lock
  Future<void> reevaluate() async {
    state = const AsyncLoading();
    final isLocked = await _checkLockdownStatus();
    await _syncNativeLockdown(isLocked); // Tell Android to un-pin the screen
    state = AsyncData(isLocked);
  }

  /// Tells the Android OS to physically lock or unlock the Home gestures
  Future<void> _syncNativeLockdown(bool isLocked) async {
    try {
      if (isLocked) {
        await _platform.invokeMethod('enableLockdown');
      } else {
        await _platform.invokeMethod('disableLockdown');
      }
    } on PlatformException catch (e) {
      print('Failed to sync native lockdown: ${e.message}');
    }
  }
}

final lockdownControllerProvider =
    AsyncNotifierProvider<LockdownController, bool>(LockdownController.new);