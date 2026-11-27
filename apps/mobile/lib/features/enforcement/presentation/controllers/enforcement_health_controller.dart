import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/platform/capability_status.dart';
import '../../../../core/providers/platform_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../data/enforcement_audit_service.dart';
import '../../domain/entities/enforcement_audit_event.dart';
import '../../domain/entities/enforcement_health.dart';

/// Riverpod state controller coordinating real-time capability health inspection
/// of the Android application enforcement pipeline.
class EnforcementHealthController extends AsyncNotifier<EnforcementHealth> {
  @override
  Future<EnforcementHealth> build() async {
    return _evaluateHealth();
  }

  /// Evaluates operating system accessibility capability and runtime binding state.
  Future<EnforcementHealth> _evaluateHealth() async {
    try {
      final capabilityService = ref.read(platformCapabilityServiceProvider);
      final platformService = ref.read(enforcementPlatformServiceProvider);

      // Check OS-level capability support and permission state
      final capabilityStatus = await capabilityService
          .checkCapabilityAvailability('ACCESSIBILITY_SERVICE');

      final EnforcementHealth result;
      if (capabilityStatus == CapabilityStatus.permissionDenied ||
          capabilityStatus == CapabilityStatus.unsupported ||
          capabilityStatus == CapabilityStatus.failed ||
          capabilityStatus == CapabilityStatus.malfunctioning) {
        result = EnforcementHealth.permissionUnavailable;
      } else if (capabilityStatus == CapabilityStatus.permissionRequired) {
        result = EnforcementHealth.disabled;
      } else {
        // Check Settings permission state vs actual running service connection
        final isEnabledInSettings = await platformService
            .isAccessibilityServiceEnabled();
        if (!isEnabledInSettings &&
            capabilityStatus != CapabilityStatus.supported) {
          result = EnforcementHealth.disabled;
        } else {
          final isRunning = await platformService
              .isAccessibilityServiceActive();
          if (isRunning) {
            result = EnforcementHealth.enabled;
          } else if (isEnabledInSettings ||
              capabilityStatus == CapabilityStatus.supported) {
            result = EnforcementHealth.disconnected;
          } else {
            result = EnforcementHealth.disabled;
          }
        }
      }

      try {
        final timeService = ref.read(timeServiceProvider);
        final now = timeService.now();
        if (result.isPermissionRequired) {
          await ref
              .read(enforcementAuditServiceProvider)
              .recordEvent(
                EnforcementAuditEvent.permissionRecoveryRequired(
                  id: 'audit_perm_rec_${now.millisecondsSinceEpoch}',
                  timestamp: now.toUtc(),
                  serviceOperational: false,
                ),
              );
        }
      } catch (_) {}

      return result;
    } catch (_) {
      try {
        final timeService = ref.read(timeServiceProvider);
        final now = timeService.now();
        await ref
            .read(enforcementAuditServiceProvider)
            .recordEvent(
              EnforcementAuditEvent.statusUncertain(
                id: 'audit_uncertain_${now.millisecondsSinceEpoch}',
                timestamp: now.toUtc(),
                serviceOperational: false,
              ),
            );
      } catch (_) {}
      return EnforcementHealth.statusUnconfirmed;
    }
  }

  /// Re-evaluates enforcement health (e.g., triggered on app resume or manual retry).
  Future<void> checkHealth() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _evaluateHealth());
  }

  /// Launches the native operating system Accessibility Settings screen.
  Future<void> requestAccessibilitySettings() async {
    final platformService = ref.read(enforcementPlatformServiceProvider);
    await platformService.requestAccessibilitySettings();
  }
}

/// Provider exposing the real-time [EnforcementHealthController].
final enforcementHealthControllerProvider =
    AsyncNotifierProvider<EnforcementHealthController, EnforcementHealth>(
      EnforcementHealthController.new,
    );
