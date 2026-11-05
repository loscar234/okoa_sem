import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/platform_providers.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../domain/entities/enforcement_health.dart';
import '../../domain/entities/enforcement_policy_result.dart';
import '../../domain/entities/enforcement_status.dart';
import '../../domain/entities/override_session_entity.dart';
import '../../domain/entities/user_enforcement_status.dart';
import '../../domain/services/enforcement_policy_engine.dart';
import 'enforcement_health_controller.dart';
import '../../../../app/router/app_router.dart';

const Set<String> systemWhitelistedPackages = {
  'com.okoasem.mobile',
  'com.android.settings',
  'com.google.android.apps.nexuslauncher',
  'com.android.launcher',
  'com.android.launcher3',
  'com.google.android.googlequicksearchbox',
  'com.sec.android.app.launcher',
  'com.miui.home',
  'com.huawei.android.launcher',
  'com.oppo.launcher',
  'com.oneplus.launcher',
};

class EnforcementController extends AsyncNotifier<EnforcementPolicyResult>
    with WidgetsBindingObserver {
  Timer? _pollingTimer;
  TaskEntity? _currentActiveTask;
  ScheduleOccurrenceEntity? _currentActiveOccurrence;
  OverrideSessionEntity? _currentActiveOverride;

  TaskEntity? get currentActiveTask => _currentActiveTask;
  ScheduleOccurrenceEntity? get currentActiveOccurrence =>
      _currentActiveOccurrence;
  OverrideSessionEntity? get currentActiveOverride => _currentActiveOverride;

  @override
  Future<EnforcementPolicyResult> build() async {
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}

    // RESTORED: 5-second polling loop
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => refreshEnforcement(),
    );

    ref.onDispose(() {
      _pollingTimer?.cancel();
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
    });

    // Setup the callback listener from Native Kotlin
    _listenForBlockedApps();

    return _evaluateAndSynchronize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshEnforcement();
    }
  }

  void _listenForBlockedApps() {
    try {
      final platformService = ref.read(enforcementPlatformServiceProvider);
      platformService.appBlockedStream.listen((blockedPackageName) {
        AppLogger.instance.info(
          '🛡️ NATIVE INTERCEPT: User attempted to open $blockedPackageName!',
        );

        // Navigate to the Restriction Wall UI
        final activeTask = _currentActiveTask;
        final taskTitle = activeTask?.title ?? '';
        final uri = Uri(
          path: '/restricted',
          queryParameters: {
            'package': blockedPackageName,
            if (taskTitle.isNotEmpty) 'task': taskTitle,
          },
        );
        ref.read(appRouterProvider).go(uri.toString(), extra: activeTask);
      });
    } catch (_) {
      // Native event streams may be unavailable in tests or non-Android builds.
    }
  }

  Future<EnforcementPolicyResult> _evaluateAndSynchronize() async {
    AppLogger.instance.info(
      '🔄 [5s SYNC] Running offline enforcement database evaluation...',
    );
    final timeService = ref.read(timeServiceProvider);
    final now = timeService.now();
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final taskRepository = ref.read(taskRepositoryProvider);
    final platformService = ref.read(enforcementPlatformServiceProvider);
    final overrideRepository = ref.read(overrideRepositoryProvider);

    final activeOccurrences = await scheduleRepository.getActiveOccurrencesAt(
      now,
    );

    final activeOverride = await overrideRepository.getActiveOverride(
      currentTime: now,
    );

    OverrideSessionEntity? validActiveOverride;

    if (activeOverride != null) {
      if (!now.isBefore(activeOverride.expiresAt)) {
        await overrideRepository.expireOverride(activeOverride.id);
        AppLogger.instance.info('⚠️ Override Session Expired!');
      } else {
        final isOccurrenceExpired =
            !activeOverride.isEmergency &&
            activeOverride.occurrenceId != null &&
            !activeOccurrences.any(
              (occ) => occ.id == activeOverride.occurrenceId,
            );

        if (isOccurrenceExpired) {
          await overrideRepository.expireOverride(activeOverride.id);
          AppLogger.instance.info(
            '⚠️ Schedule ended early, terminating Override!',
          );
        } else {
          validActiveOverride = activeOverride;
        }
      }
    }

    _currentActiveOverride = validActiveOverride;

    if (validActiveOverride != null) {
      AppLogger.instance.info(
        '🔓 STATUS: OVERRIDDEN. Suspending native Kotlin restrictions.',
      );
      const overriddenResult = EnforcementPolicyResult(
        status: EnforcementStatus.overridden,
        restrictedApps: {},
        permittedApps: {},
      );
      await platformService.updateRestrictedPackages(const []);
      await platformService.setEnforcementActive(false);
      return overriddenResult;
    }

    final List<TaskEntity> relatedTasks = [];
    for (final occ in activeOccurrences) {
      try {
        final template = await scheduleRepository.getTemplateById(
          occ.templateId,
        );
        final task = await taskRepository.getTaskById(template.taskId);
        relatedTasks.add(task);
      } catch (_) {}
    }

    // Fallback check: check all application tasks in local_tasks directly for currently running tasks
    try {
      final allTasks = await taskRepository.getAllTasks();
      for (final task in allTasks) {
        if (task.taskType == TaskType.application &&
            !task.isArchived &&
            task.startTime != null &&
            task.durationMinutes != null &&
            task.durationMinutes! > 0) {
          final parts = task.startTime!.split(':');
          if (parts.length == 2) {
            final startH = int.tryParse(parts[0]);
            final startM = int.tryParse(parts[1]);
            if (startH != null && startM != null) {
              final taskStart = DateTime(
                now.year,
                now.month,
                now.day,
                startH,
                startM,
              );
              final taskEnd = taskStart.add(
                Duration(minutes: task.durationMinutes!),
              );
              if (!now.isBefore(taskStart) && !now.isAfter(taskEnd)) {
                if (!relatedTasks.any((t) => t.id == task.id)) {
                  relatedTasks.add(task);
                }
              }
            }
          }
        }
      }
    } catch (_) {}

    _currentActiveTask = relatedTasks
        .where((t) => t.taskType == TaskType.application && !t.isArchived)
        .firstOrNull;
    if (activeOccurrences.isNotEmpty) {
      _currentActiveOccurrence = activeOccurrences.firstOrNull;
    } else if (_currentActiveTask != null &&
        _currentActiveTask!.startTime != null &&
        _currentActiveTask!.durationMinutes != null) {
      final parts = _currentActiveTask!.startTime!.split(':');
      if (parts.length == 2) {
        final startH = int.tryParse(parts[0]) ?? 0;
        final startM = int.tryParse(parts[1]) ?? 0;
        final taskStart = DateTime(
          now.year,
          now.month,
          now.day,
          startH,
          startM,
        ).toUtc();
        final taskEnd = taskStart.add(
          Duration(minutes: _currentActiveTask!.durationMinutes!),
        );
        _currentActiveOccurrence = ScheduleOccurrenceEntity(
          id: 'active_${_currentActiveTask!.id}',
          templateId: _currentActiveTask!.templateId ?? '',
          scheduledDate: DateTime.utc(now.year, now.month, now.day),
          actualStartTime: taskStart,
          actualEndTime: taskEnd,
          status: 'active',
        );
      }
    } else {
      _currentActiveOccurrence = null;
    }

    if (validActiveOverride != null) {
      AppLogger.instance.info(
        '🔓 STATUS: OVERRIDDEN. Suspending native Kotlin restrictions.',
      );
      const overriddenResult = EnforcementPolicyResult(
        status: EnforcementStatus.overridden,
        restrictedApps: {},
        permittedApps: {},
      );
      await platformService.updateRestrictedPackages(const []);
      await platformService.setEnforcementActive(false);
      return overriddenResult;
    }

    if (activeOccurrences.isEmpty && relatedTasks.isEmpty) {
      AppLogger.instance.info(
        '💤 STATUS: IDLE. No active schedule occurrences or tasks found in DB.',
      );
      _currentActiveTask = null;
      _currentActiveOccurrence = null;
      const idleResult = EnforcementPolicyResult.idle();
      await platformService.updateRestrictedPackages(const []);
      await platformService.setEnforcementActive(false);
      return idleResult;
    }

    final effectiveOccurrences = activeOccurrences.isNotEmpty
        ? activeOccurrences
        : (_currentActiveOccurrence != null
              ? [_currentActiveOccurrence!]
              : <ScheduleOccurrenceEntity>[]);

    final evaluated = EnforcementPolicyEngine.evaluate(
      activeOccurrences: effectiveOccurrences,
      relatedTasks: relatedTasks,
    );

    final safeRestricted = evaluated.restrictedApps
        .where(
          (pkg) =>
              !systemWhitelistedPackages.contains(pkg.trim().toLowerCase()),
        )
        .toSet();
    final safePermitted = evaluated.permittedApps
        .where(
          (pkg) =>
              !systemWhitelistedPackages.contains(pkg.trim().toLowerCase()),
        )
        .toSet();

    final safeResult = EnforcementPolicyResult(
      status: evaluated.status,
      restrictedApps: safeRestricted,
      permittedApps: safePermitted,
    );
    final shouldBeActive =
        safeResult.status == EnforcementStatus.active &&
        safeRestricted.isNotEmpty;

    if (shouldBeActive) {
      AppLogger.instance.info(
        '🔒 STATUS: ACTIVE. Blocking ${safeRestricted.length} packages natively via Kotlin.',
      );
    } else {
      AppLogger.instance.info(
        '💤 STATUS: IDLE. Math resolved to no blocked apps.',
      );
    }

    await platformService.updateRestrictedPackages(safeRestricted.toList());
    await platformService.setEnforcementActive(shouldBeActive);
    return safeResult;
  }

  Future<void> refreshEnforcement() async {
    state = await AsyncValue.guard(() => _evaluateAndSynchronize());
  }
}

final enforcementControllerProvider =
    AsyncNotifierProvider<EnforcementController, EnforcementPolicyResult>(
      EnforcementController.new,
    );

final userEnforcementStatusProvider = Provider<UserEnforcementStatus>((ref) {
  final health =
      ref.watch(enforcementHealthControllerProvider).value ??
      EnforcementHealth.statusUnconfirmed;
  final policyResult = ref.watch(enforcementControllerProvider).value;
  return UserEnforcementStatus.resolve(
    health: health,
    policyResult: policyResult,
  );
});
