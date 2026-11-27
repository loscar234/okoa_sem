import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/platform/capability_status.dart';
import '../../../../core/providers/platform_providers.dart';

/// Riverpod state controller managing native Android capability and permission states
/// required for autonomous background task enforcement.
class PermissionController
    extends AsyncNotifier<Map<String, CapabilityStatus>> {
  static const String accessibilityServiceKey = 'ACCESSIBILITY_SERVICE';
  static const String usageStatsKey = 'USAGE_STATS';
  static const String systemAlertWindowKey = 'SYSTEM_ALERT_WINDOW';
  static const String ignoreBatteryOptimizationsKey =
      'IGNORE_BATTERY_OPTIMIZATIONS';
  static const String backgroundRestrictionsKey = 'BACKGROUND_RESTRICTIONS';

  @override
  Future<Map<String, CapabilityStatus>> build() async {
    return _fetchStatuses();
  }

  Future<Map<String, CapabilityStatus>> _fetchStatuses() async {
    final service = ref.read(platformCapabilityServiceProvider);
    final accessibility = await service.checkCapabilityAvailability(
      accessibilityServiceKey,
    );
    final usage = await service.checkCapabilityAvailability(usageStatsKey);
    final overlay = await service.checkCapabilityAvailability(
      systemAlertWindowKey,
    );
    final battery = await service.checkCapabilityAvailability(
      ignoreBatteryOptimizationsKey,
    );

    return {
      accessibilityServiceKey: accessibility,
      usageStatsKey: usage,
      systemAlertWindowKey: overlay,
      ignoreBatteryOptimizationsKey: battery,
    };
  }

  /// Refreshes capability statuses (e.g., when returning to app from Android Settings).
  Future<void> refreshStatuses() async {
    try {
      final statuses = await _fetchStatuses();
      state = AsyncData(statuses);
      AppLogger.instance.info(
        'Refreshed permission capabilities: '
        'Accessibility=${statuses[accessibilityServiceKey]?.name}, '
        'Usage=${statuses[usageStatsKey]?.name}, '
        'Overlay=${statuses[systemAlertWindowKey]?.name}, '
        'BatteryOpt=${statuses[ignoreBatteryOptimizationsKey]?.name}',
      );
    } catch (e, st) {
      AppLogger.instance.error('Failed to refresh permission statuses', e, st);
    }
  }

  /// Requests the operating system to open the appropriate Settings screen,
  /// then refreshes current capability availability.
  Future<void> openSettingsFor(String capabilityName) async {
    final service = ref.read(platformCapabilityServiceProvider);
    AppLogger.instance.info('Opening settings for capability: $capabilityName');
    await service.requestCapabilityEnvironment(capabilityName);
    await refreshStatuses();
  }
}

/// Provider exposing [PermissionController] and the current map of capability statuses.
final permissionControllerProvider =
    AsyncNotifierProvider<PermissionController, Map<String, CapabilityStatus>>(
      PermissionController.new,
    );
