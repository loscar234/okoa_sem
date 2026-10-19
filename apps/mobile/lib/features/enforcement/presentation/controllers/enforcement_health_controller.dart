import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/platform/capability_status.dart';
import '../../../../core/providers/platform_providers.dart';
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

      if (capabilityStatus == CapabilityStatus.permissionDenied ||
          capabilityStatus == CapabilityStatus.unsupported ||
          capabilityStatus == CapabilityStatus.failed) {
        return EnforcementHealth.permissionUnavailable;
      }

      if (capabilityStatus == CapabilityStatus.permissionRequired) {
        return EnforcementHealth.disabled;
      }

      // Check Settings permission state vs actual running service connection
      final isEnabledInSettings = await platformService
          .isAccessibilityServiceEnabled();
      if (!isEnabledInSettings &&
          capabilityStatus != CapabilityStatus.supported) {
        return EnforcementHealth.disabled;
      }

      final isRunning = await platformService.isAccessibilityServiceActive();
      if (isRunning) {
        return EnforcementHealth.enabled;
      }

      // If enabled in settings but service is not bound/running, it is disconnected
      if (isEnabledInSettings ||
          capabilityStatus == CapabilityStatus.supported) {
        return EnforcementHealth.disconnected;
      }

      return EnforcementHealth.disabled;
    } catch (_) {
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
