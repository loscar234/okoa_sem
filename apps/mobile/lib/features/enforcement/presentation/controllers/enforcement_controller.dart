import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/providers/platform_providers.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../../movement/data/movement_sensor_service.dart';
import '../../../movement/presentation/controllers/movement_tracking_controller.dart';
import '../../../movement/presentation/controllers/movement_tracking_state.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../schedules/domain/repositories/schedule_repository.dart';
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
  TaskEntity? _currentFocusTask;
  ScheduleOccurrenceEntity? _currentActiveOccurrence;
  OverrideSessionEntity? _currentActiveOverride;

  /// The currently active restricted-application task driving app blocking, if any.
  TaskEntity? get currentActiveTask => _currentActiveTask;

  /// The authoritative currently active task (application, time, or movement) for Focus display, if any.
  TaskEntity? get currentFocusTask => _currentFocusTask;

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

    ref.listen<AsyncValue<MovementTrackingState>>(
      movementTrackingControllerProvider,
      (prev, next) {
        final pVal = prev?.value;
        final nVal = next.value;
        if (nVal == null) return;
        final changed = pVal != null
            ? (pVal.isMoving != nVal.isMoving ||
                  pVal.taskProgressStatus != nVal.taskProgressStatus ||
                  pVal.activityStatus != nVal.activityStatus)
            : (nVal.isMoving ||
                  nVal.taskProgressStatus ==
                      MovementTaskProgressStatus.completed ||
                  nVal.activityStatus ==
                      MovementActivityStatus.sensorUnavailable);
        if (changed) {
          refreshEnforcement();
        }
      },
    );

    return _evaluateAndSynchronize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshEnforcement();
    }
  }

  static bool _taskWindowOverlapsOccurrence(
    TaskEntity task,
    ScheduleOccurrenceEntity occ, {
    String? fallbackDateKey,
  }) {
    final occStart = occ.actualStartTime?.toUtc();
    final occEnd = occ.actualEndTime?.toUtc();
    if (occStart == null || occEnd == null) return true;

    final window = EnforcementPolicyEngine.resolveTaskWindow(
      task,
      fallbackDateKey: fallbackDateKey,
    );
    if (window == null) return false;

    final taskStartUtc = window.start.toUtc();
    final taskEndUtc = window.end.toUtc();
    return taskStartUtc.isBefore(occEnd) && taskEndUtc.isAfter(occStart);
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

    // 1. Fetch candidate active schedule occurrences and validate every candidate
    //    strictly by calendar date, DateTime window, and non-terminal status.
    final rawActiveOccurrences = await scheduleRepository
        .getActiveOccurrencesAt(now);

    final List<ScheduleOccurrenceEntity> eligibleOccurrences = [];
    final List<TaskEntity> relatedTasks = [];
    final Set<String> seenTaskIds = {};
    List<TaskEntity>? cachedAllTasks;

    for (final occ in rawActiveOccurrences) {
      if (!EnforcementPolicyEngine.isOccurrenceCurrentlyEnforceable(occ, now)) {
        continue;
      }

      try {
        final template = await scheduleRepository.getTemplateById(
          occ.templateId,
        );
        if (template.taskId.isNotEmpty) {
          final task = await taskRepository.getTaskById(template.taskId);
          if (EnforcementPolicyEngine.isOccurrenceCurrentlyEnforceable(
            occ,
            now,
            relatedTask: task,
          )) {
            eligibleOccurrences.add(occ);
            if (seenTaskIds.add(task.id)) {
              relatedTasks.add(task);
            }
          }
        } else {
          // Daily folder template (1-to-many tasks)
          try {
            cachedAllTasks ??= await taskRepository.getAllTasks();
          } catch (_) {
            cachedAllTasks = const [];
          }
          final matchingTasks = cachedAllTasks
              .where(
                (t) =>
                    t.templateId == template.id &&
                    EnforcementPolicyEngine.isTaskCurrentlyEnforceable(
                      t,
                      now,
                      fallbackDateKey: template.dateKey,
                    ) &&
                    _taskWindowOverlapsOccurrence(
                      t,
                      occ,
                      fallbackDateKey: template.dateKey,
                    ),
              )
              .toList();

          if (matchingTasks.isNotEmpty) {
            eligibleOccurrences.add(occ);
            for (final task in matchingTasks) {
              if (seenTaskIds.add(task.id)) {
                relatedTasks.add(task);
              }
            }
          }
        }
      } catch (_) {
        // Skip occurrences where template or task lookup fails
      }
    }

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
            !eligibleOccurrences.any(
              (occ) => occ.id == activeOverride.occurrenceId,
            );

        if (isOccurrenceExpired) {
          // Schedule has ended or was completed/overridden: expire override early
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
    _currentActiveOccurrence = eligibleOccurrences.firstOrNull;
    _currentFocusTask = relatedTasks
        .where((t) => EnforcementPolicyEngine.isTaskStatusEligible(t))
        .firstOrNull;
    _currentActiveTask =
        relatedTasks
            .where(
              (t) =>
                  EnforcementPolicyEngine.isTaskStatusEligible(t) &&
                  t.restrictedApps.isNotEmpty,
            )
            .firstOrNull ??
        relatedTasks
            .where(
              (t) =>
                  EnforcementPolicyEngine.isStrictAppRestrictionTaskType(
                    t.taskType,
                  ) &&
                  EnforcementPolicyEngine.isTaskStatusEligible(t),
            )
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
        scheduleRepository: scheduleRepository,
        taskRepository: taskRepository,
        platformService: platformService,
        validActiveOverride: validActiveOverride,
        now: now,
        activeWindowEndEpochMs: 0,
      );

      return overriddenResult;
    }

    if (eligibleOccurrences.isEmpty) {
      _currentActiveTask = null;
      _currentFocusTask = null;
      _currentActiveOccurrence = null;
      const idleResult = EnforcementPolicyResult.idle();
      await platformService.updateRestrictedPackages(const []);
      await platformService.setEnforcementActive(false);
      await _syncPolicyToNative(
        scheduleRepository: scheduleRepository,
        taskRepository: taskRepository,
        platformService: platformService,
        validActiveOverride: null,
        now: now,
        activeWindowEndEpochMs: 0,
      );
      return idleResult;
    }

    // 4. Read authoritative native movement state before falling back to UI controller
    MovementNativeStateSnapshot? nativeMovement;
    try {
      nativeMovement = await ref
          .read(movementSensorServiceProvider)
          .getMovementState();
    } catch (_) {}

    final trackingState = ref.read(movementTrackingControllerProvider).value;
    final bool isMovementUnlockActive = nativeMovement != null
        ? (nativeMovement.sensorAvailable && nativeMovement.isMoving)
        : (trackingState?.isMoving == true &&
              trackingState?.isSensorAvailable == true);

    final Set<String> completedMovementOccurrenceIds = {
      ...?nativeMovement?.completedOccurrenceIds,
      if (nativeMovement == null &&
          trackingState?.taskProgressStatus ==
              MovementTaskProgressStatus.completed &&
          trackingState?.occurrenceId != null)
        trackingState!.occurrenceId!,
    };

    // 5. Evaluate combined strict + movement-gated policy
    final evaluated = EnforcementPolicyEngine.evaluate(
      activeOccurrences: eligibleOccurrences,
      relatedTasks: relatedTasks,
      now: now,
      isMovementUnlockActive: isMovementUnlockActive,
      completedMovementOccurrenceIds: completedMovementOccurrenceIds,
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

    final activeEndMs = shouldBeActive
        ? (_currentActiveOccurrence?.actualEndTime
                  ?.toUtc()
                  .millisecondsSinceEpoch ??
              _currentActiveTask?.scheduledEndDateTime
                  ?.toUtc()
                  .millisecondsSinceEpoch ??
              0)
        : 0;

    // Push snapshot down to native Android layer
    await platformService.updateRestrictedPackages(safeRestricted.toList());
    await platformService.setEnforcementActive(shouldBeActive);
    await _syncPolicyToNative(
      scheduleRepository: scheduleRepository,
      taskRepository: taskRepository,
      platformService: platformService,
      validActiveOverride: null,
      now: now,
      activeWindowEndEpochMs: activeEndMs,
    );
    return safeResult;
  }

  /// Synchronizes ONLY eligible upcoming/currently-active scheduled application tasks
  /// and active override expiry down to native Android so [EnforcementForegroundService]
  /// never enforces completed, overridden, archived, or historical tasks offline.
  Future<void> _syncPolicyToNative({
    required ScheduleRepository scheduleRepository,
    required TaskRepository taskRepository,
    required EnforcementPlatformService platformService,
    required DateTime now,
    OverrideSessionEntity? validActiveOverride,
    int activeWindowEndEpochMs = 0,
  }) async {
    try {
      final allTasks = await taskRepository.getAllTasks();
      final Map<String, Map<String, dynamic>> serializedByKey = {};

      // 1. Export eligible dated/active tasks whose end timestamp is still in the future
      for (final t in allTasks) {
        if (!EnforcementPolicyEngine.isTaskStatusEligible(t)) continue;
        final isAppTask =
            EnforcementPolicyEngine.isStrictAppRestrictionTaskType(
              t.taskType,
            ) &&
            t.hasAppRestrictions;
        final isMovementTask = t.taskType == TaskType.movement;
        if (!isAppTask && !isMovementTask) {
          continue;
        }
        final window = EnforcementPolicyEngine.resolveTaskWindow(t);
        if (window == null) continue;
        // Skip expired / historical windows
        if (!window.end.toUtc().isAfter(now.toUtc())) continue;

        serializedByKey[t.id] = {
          'id': t.id,
          'title': t.title,
          'taskType': t.taskType.name,
          'dateKey': t.dateKey,
          'status': t.status,
          'startEpochMs': window.start.toUtc().millisecondsSinceEpoch,
          'endEpochMs': window.end.toUtc().millisecondsSinceEpoch,
          'restrictedApps': t.restrictedApps,
          'targetSteps': t.targetSteps ?? t.movementConfig?.targetSteps ?? 0,
          'enforceWithTime': t.enforceWithTime,
          'minimumQualifyingDurationMinutes':
              t.movementConfig?.minimumQualifyingDurationMinutes ?? 0,
          'allowEarlyCompletion':
              t.movementConfig?.allowEarlyCompletion ?? true,
        };
      }

      // 2. Also export eligible occurrences for today/tomorrow (captures recurring schedules)
      try {
        final upcomingOccurrences = await scheduleRepository
            .getOccurrencesForDateRange(
              now.subtract(const Duration(days: 1)),
              now.add(const Duration(days: 1)),
            );
        for (final occ in upcomingOccurrences) {
          if (!EnforcementPolicyEngine.isOccurrenceStatusEligible(occ.status)) {
            continue;
          }
          final startUtc = occ.actualStartTime?.toUtc();
          final endUtc = occ.actualEndTime?.toUtc();
          if (startUtc == null || endUtc == null) continue;
          if (!endUtc.isAfter(now.toUtc())) continue;

          try {
            final template = await scheduleRepository.getTemplateById(
              occ.templateId,
            );
            if (template.taskId.isNotEmpty) {
              final task = await taskRepository.getTaskById(template.taskId);
              final eligibleApp =
                  EnforcementPolicyEngine.isStrictAppRestrictionTaskType(
                    task.taskType,
                  ) &&
                  task.hasAppRestrictions;
              final eligibleMove = task.taskType == TaskType.movement;
              if (EnforcementPolicyEngine.isTaskStatusEligible(task) &&
                  (eligibleApp || eligibleMove)) {
                serializedByKey['occ_${occ.id}'] = {
                  'id': task.id,
                  'occurrenceId': occ.id,
                  'title': task.title,
                  'taskType': task.taskType.name,
                  'status': occ.status,
                  'startEpochMs': startUtc.millisecondsSinceEpoch,
                  'endEpochMs': endUtc.millisecondsSinceEpoch,
                  'restrictedApps': task.restrictedApps,
                  'targetSteps':
                      task.targetSteps ?? task.movementConfig?.targetSteps ?? 0,
                  'enforceWithTime': task.enforceWithTime,
                  'minimumQualifyingDurationMinutes':
                      task.movementConfig?.minimumQualifyingDurationMinutes ??
                      0,
                  'allowEarlyCompletion':
                      task.movementConfig?.allowEarlyCompletion ?? true,
                };
              }
            }
          } catch (_) {}
        }
      } catch (_) {}

      final tasksJson = jsonEncode(serializedByKey.values.toList());
      final overrideExpiryMs =
          validActiveOverride?.expiresAt.millisecondsSinceEpoch ?? 0;

      await platformService.syncScheduledTasksPolicy(
        tasksJson: tasksJson,
        overrideExpiresAt: overrideExpiryMs,
        activeTaskTitle: _currentActiveTask?.title,
        activeWindowEndEpochMs: activeWindowEndEpochMs,
      );
    } catch (_) {
      // Gracefully handle missing stubs in mock tests or unsupported platforms
    }
  }

  /// Revalidates enforcement state synchronously with repositories before allowing
  /// navigation to the full-screen App Restriction Wall (`/restricted`).
  /// Prevents stale native events or async race conditions from triggering a block.
  Future<bool> revalidateRestrictionTrigger({
    required String blockedPackage,
  }) async {
    try {
      final result = await _evaluateAndSynchronize();
      if (ref.mounted) {
        state = AsyncData(result);
      }
      final now = ref.read(timeServiceProvider).now();
      final allowed = EnforcementPolicyEngine.canTriggerRestrictionWall(
        policyResult: result,
        activeTask: _currentActiveTask,
        activeOccurrence: _currentActiveOccurrence,
        activeOverride: _currentActiveOverride,
        now: now,
        blockedPackage: blockedPackage,
      );
      if (!allowed) {
        AppLogger.instance.info(
          'Suppressed restriction wall navigation for $blockedPackage at $now',
        );
      }
      return allowed;
    } catch (e, st) {
      AppLogger.instance.warning(
        'Restriction trigger validation failed safely: $e',
        e,
        st,
      );
      return false;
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
