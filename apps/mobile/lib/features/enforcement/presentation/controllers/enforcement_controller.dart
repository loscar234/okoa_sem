import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/platform_providers.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/domain/repositories/task_repository.dart';
import '../../data/enforcement_audit_service.dart';
import '../../data/enforcement_platform_service.dart';
import '../../domain/entities/enforcement_audit_event.dart';
import '../../domain/entities/enforcement_health.dart';
import '../../domain/entities/enforcement_policy_result.dart';
import '../../domain/entities/enforcement_status.dart';
import '../../domain/entities/override_session_entity.dart';
import '../../domain/entities/user_enforcement_status.dart';
import '../../domain/services/enforcement_policy_engine.dart';
import 'enforcement_health_controller.dart';

/// Immutable whitelist of system components, launcher shells, and OKOA SEM
/// itself to guarantee absolute loop-prevention and prevent accidental lockouts.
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

/// Riverpod state controller coordinating real-time schedule evaluation,
/// native restriction snapshot synchronization, override reconciliation,
/// and periodic schedule synchronization.
class EnforcementController extends AsyncNotifier<EnforcementPolicyResult>
    with WidgetsBindingObserver {
  Timer? _pollingTimer;
  TaskEntity? _currentActiveTask;
  ScheduleOccurrenceEntity? _currentActiveOccurrence;
  OverrideSessionEntity? _currentActiveOverride;

  /// The currently active task driving the enforcement policy, if any.
  TaskEntity? get currentActiveTask => _currentActiveTask;

  /// The currently active schedule occurrence instance, if any.
  ScheduleOccurrenceEntity? get currentActiveOccurrence =>
      _currentActiveOccurrence;

  /// The currently active override session, if any.
  OverrideSessionEntity? get currentActiveOverride => _currentActiveOverride;

  @override
  Future<EnforcementPolicyResult> build() async {
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {
      // Binding might not be initialized in non-widget unit test environments.
    }

    // Set up periodic schedule synchronization (every 30 seconds)
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => refreshEnforcement(),
    );
    ref.onDispose(() {
      _pollingTimer?.cancel();
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
    });

    return _evaluateAndSynchronize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshEnforcement();
    }
  }

  /// Evaluates active schedule occurrences and active overrides for the current instant,
  /// reconciling expiration timestamps, and synchronizes the active restriction snapshot
  /// to the native Android platform bridge.
  Future<EnforcementPolicyResult> _evaluateAndSynchronize() async {
    final timeService = ref.read(timeServiceProvider);
    final now = timeService.now();
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final taskRepository = ref.read(taskRepositoryProvider);
    final platformService = ref.read(enforcementPlatformServiceProvider);
    final overrideRepository = ref.read(overrideRepositoryProvider);

    // 1. Fetch active schedule occurrences
    final activeOccurrences = await scheduleRepository.getActiveOccurrencesAt(
      now,
    );

    // 2. Query active override before evaluating policy
    final previouslyActive = _currentActiveOverride;
    final activeOverride = await overrideRepository.getActiveOverride(
      currentTime: now,
    );

    OverrideSessionEntity? validActiveOverride;

    if (activeOverride != null) {
      if (!now.isBefore(activeOverride.expiresAt)) {
        // Override elapsed: mark expired and do not apply
        await overrideRepository.expireOverride(activeOverride.id);
        try {
          final health =
              ref.read(enforcementHealthControllerProvider).value ??
              EnforcementHealth.statusUnconfirmed;
          await ref
              .read(enforcementAuditServiceProvider)
              .recordEvent(
                EnforcementAuditEvent.overrideExpired(
                  id: 'audit_expired_${now.millisecondsSinceEpoch}_${activeOverride.id}',
                  timestamp: now.toUtc(),
                  taskId: activeOverride.taskId,
                  occurrenceId: activeOverride.occurrenceId,
                  serviceOperational: health.isOperational,
                ),
              );
        } catch (_) {}
      } else {
        // Valid by duration: check whether underlying scheduled occurrence is still active
        final isOccurrenceExpired =
            !activeOverride.isEmergency &&
            activeOverride.occurrenceId != null &&
            !activeOccurrences.any(
              (occ) => occ.id == activeOverride.occurrenceId,
            );

        if (isOccurrenceExpired) {
          // Schedule has ended: expire override early so it doesn't bleed into non-scheduled times
          await overrideRepository.expireOverride(activeOverride.id);
          try {
            final health =
                ref.read(enforcementHealthControllerProvider).value ??
                EnforcementHealth.statusUnconfirmed;
            await ref
                .read(enforcementAuditServiceProvider)
                .recordEvent(
                  EnforcementAuditEvent.overrideExpired(
                    id: 'audit_expired_sched_${now.millisecondsSinceEpoch}_${activeOverride.id}',
                    timestamp: now.toUtc(),
                    taskId: activeOverride.taskId,
                    occurrenceId: activeOverride.occurrenceId,
                    serviceOperational: health.isOperational,
                  ),
                );
          } catch (_) {}
        } else {
          validActiveOverride = activeOverride;
        }
      }
    } else if (previouslyActive != null) {
      // Previously active override elapsed and was cleaned up
      try {
        final health =
            ref.read(enforcementHealthControllerProvider).value ??
            EnforcementHealth.statusUnconfirmed;
        await ref
            .read(enforcementAuditServiceProvider)
            .recordEvent(
              EnforcementAuditEvent.overrideExpired(
                id: 'audit_expired_${now.millisecondsSinceEpoch}_${previouslyActive.id}',
                timestamp: now.toUtc(),
                taskId: previouslyActive.taskId,
                occurrenceId: previouslyActive.occurrenceId,
                serviceOperational: health.isOperational,
              ),
            );
      } catch (_) {}
    }

    _currentActiveOverride = validActiveOverride;

    final List<TaskEntity> relatedTasks = [];
    for (final occ in activeOccurrences) {
      try {
        final template = await scheduleRepository.getTemplateById(
          occ.templateId,
        );
        if (template.taskId.isNotEmpty) {
          final task = await taskRepository.getTaskById(template.taskId);
          relatedTasks.add(task);
        } else {
          final allTasks = await taskRepository.getAllTasks();
          final matchingTasks = allTasks.where(
            (t) => t.templateId == template.id && !t.isArchived,
          );
          for (final task in matchingTasks) {
            if (task.isRunning) {
              relatedTasks.add(task);
            }
          }
        }
      } catch (_) {
        // Skip occurrences where template or task lookup fails
      }
    }

    _currentActiveOccurrence = activeOccurrences.firstOrNull;
    _currentActiveTask =
        relatedTasks
            .where((t) => !t.isArchived && t.restrictedApps.isNotEmpty)
            .firstOrNull ??
        relatedTasks
            .where((t) => t.taskType == TaskType.application && !t.isArchived)
            .firstOrNull;

    // 3. If a valid override is active, force overridden status and suspend restrictions
    if (validActiveOverride != null) {
      const overriddenResult = EnforcementPolicyResult(
        status: EnforcementStatus.overridden,
        restrictedApps: {},
        permittedApps: {},
      );

      await platformService.updateRestrictedPackages(const []);
      await platformService.setEnforcementActive(false);
      await _syncPolicyToNative(
        taskRepository: taskRepository,
        platformService: platformService,
        validActiveOverride: validActiveOverride,
      );

      return overriddenResult;
    }

    if (activeOccurrences.isEmpty) {
      _currentActiveTask = null;
      _currentActiveOccurrence = null;
      const idleResult = EnforcementPolicyResult.idle();
      await platformService.updateRestrictedPackages(const []);
      await platformService.setEnforcementActive(false);
      await _syncPolicyToNative(
        taskRepository: taskRepository,
        platformService: platformService,
        validActiveOverride: null,
      );
      return idleResult;
    }

    // 4. Otherwise evaluate normal enforcement policy
    final evaluated = EnforcementPolicyEngine.evaluate(
      activeOccurrences: activeOccurrences,
      relatedTasks: relatedTasks,
    );

    // Filter out all system whitelisted packages to guarantee loop prevention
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

    if (!shouldBeActive) {
      _currentActiveTask = null;
    }

    // Push snapshot down to native Android layer
    await platformService.updateRestrictedPackages(safeRestricted.toList());
    await platformService.setEnforcementActive(shouldBeActive);
    await _syncPolicyToNative(
      taskRepository: taskRepository,
      platformService: platformService,
      validActiveOverride: null,
    );
    return safeResult;
  }

  /// Synchronizes scheduled tasks and active override expiry down to the native
  /// Android layer so that [EnforcementForegroundService] can enforce autonomously
  /// in the background even if the Flutter isolate is suspended.
  Future<void> _syncPolicyToNative({
    required TaskRepository taskRepository,
    required EnforcementPlatformService platformService,
    OverrideSessionEntity? validActiveOverride,
  }) async {
    try {
      final allTasks = await taskRepository.getAllTasks();
      final scheduledTasks = allTasks
          .where(
            (t) =>
                !t.isArchived &&
                t.restrictedApps.isNotEmpty &&
                t.scheduledStartDateTime != null &&
                t.scheduledEndDateTime != null,
          )
          .map(
            (t) => {
              'id': t.id,
              'title': t.title,
              'startEpochMs': t.scheduledStartDateTime!.millisecondsSinceEpoch,
              'endEpochMs': t.scheduledEndDateTime!.millisecondsSinceEpoch,
              'restrictedApps': t.restrictedApps,
            },
          )
          .toList();

      final tasksJson = jsonEncode(scheduledTasks);
      final overrideExpiryMs =
          validActiveOverride?.expiresAt.millisecondsSinceEpoch ?? 0;

      await platformService.syncScheduledTasksPolicy(
        tasksJson: tasksJson,
        overrideExpiresAt: overrideExpiryMs,
        activeTaskTitle: _currentActiveTask?.title,
      );
    } catch (_) {
      // Gracefully handle missing stubs in mock tests or unsupported platforms
    }
  }

  /// Manually triggers an enforcement re-evaluation and pushes updates to native Android.
  Future<void> refreshEnforcement() async {
    if (!ref.mounted) return;
    state = const AsyncValue.loading();
    final result = await AsyncValue.guard(() => _evaluateAndSynchronize());
    if (!ref.mounted) return;
    state = result;
  }
}

/// Provider exposing the real-time [EnforcementController].
final enforcementControllerProvider =
    AsyncNotifierProvider<EnforcementController, EnforcementPolicyResult>(
      EnforcementController.new,
    );

/// Provider exposing the unified user-facing service status.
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
