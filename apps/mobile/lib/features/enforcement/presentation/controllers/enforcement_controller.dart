import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/platform_providers.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../domain/entities/enforcement_health.dart';
import '../../domain/entities/enforcement_policy_result.dart';
import '../../domain/entities/enforcement_status.dart';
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
/// native restriction snapshot synchronization, and periodic schedule reconciliation.
class EnforcementController extends AsyncNotifier<EnforcementPolicyResult> {
  Timer? _pollingTimer;
  TaskEntity? _currentActiveTask;
  ScheduleOccurrenceEntity? _currentActiveOccurrence;

  /// The currently active task driving the enforcement policy, if any.
  TaskEntity? get currentActiveTask => _currentActiveTask;

  /// The currently active schedule occurrence instance, if any.
  ScheduleOccurrenceEntity? get currentActiveOccurrence =>
      _currentActiveOccurrence;

  @override
  Future<EnforcementPolicyResult> build() async {
    // Set up periodic schedule synchronization (every 30 seconds)
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => refreshEnforcement(),
    );
    ref.onDispose(() => _pollingTimer?.cancel());

    return _evaluateAndSynchronize();
  }

  /// Evaluates active schedule occurrences for the current instant and synchronizes
  /// the active restriction snapshot to the native Android platform bridge.
  Future<EnforcementPolicyResult> _evaluateAndSynchronize() async {
    final timeService = ref.read(timeServiceProvider);
    final now = timeService.now();
    final scheduleRepository = ref.read(scheduleRepositoryProvider);
    final taskRepository = ref.read(taskRepositoryProvider);
    final platformService = ref.read(enforcementPlatformServiceProvider);

    final activeOccurrences = await scheduleRepository.getActiveOccurrencesAt(
      now,
    );

    if (activeOccurrences.isEmpty) {
      _currentActiveTask = null;
      _currentActiveOccurrence = null;
      const idleResult = EnforcementPolicyResult.idle();
      await platformService.updateRestrictedPackages(const []);
      await platformService.setEnforcementActive(false);
      return idleResult;
    }

    final List<TaskEntity> relatedTasks = [];
    for (final occ in activeOccurrences) {
      try {
        final template = await scheduleRepository.getTemplateById(
          occ.templateId,
        );
        final task = await taskRepository.getTaskById(template.taskId);
        relatedTasks.add(task);
      } catch (_) {
        // Skip occurrences where template or task lookup fails
      }
    }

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

    _currentActiveOccurrence = activeOccurrences.firstOrNull;
    _currentActiveTask = relatedTasks
        .where((t) => t.taskType == TaskType.application && !t.isArchived)
        .firstOrNull;

    final shouldBeActive =
        safeResult.status == EnforcementStatus.active &&
        safeRestricted.isNotEmpty;

    // Push snapshot down to native Android layer
    await platformService.updateRestrictedPackages(safeRestricted.toList());
    await platformService.setEnforcementActive(shouldBeActive);

    return safeResult;
  }

  /// Manually triggers an enforcement re-evaluation and pushes updates to native Android.
  Future<void> refreshEnforcement() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _evaluateAndSynchronize());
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
