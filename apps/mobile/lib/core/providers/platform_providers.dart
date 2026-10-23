import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/enforcement/data/enforcement_platform_service.dart';
import '../platform/method_channel_capability_service.dart';
import '../platform/platform_capability_service.dart';

/// Provider for checking whether the application is running in development/debug mode.
/// Defaults to [kDebugMode] from `package:flutter/foundation.dart`, but can be overridden in tests
/// to verify release mode behavior.
final isDevelopmentModeProvider = Provider<bool>((ref) => kDebugMode);

/// Notifier controlling whether developer diagnostic options are revealed in Settings.
/// In debug/development mode, it defaults to true.
/// In release mode, it defaults to false, but can be activated by authorized testers.
class DeveloperModeNotifier extends Notifier<bool> {
  @override
  bool build() {
    return ref.watch(isDevelopmentModeProvider);
  }

  void activate() {
    state = true;
  }

  void deactivate() {
    state = false;
  }
}

/// Provider exposing whether developer mode / diagnostics options are active.
final developerModeActiveProvider =
    NotifierProvider<DeveloperModeNotifier, bool>(DeveloperModeNotifier.new);

/// Provider exposing the native Android [PlatformCapabilityService].
final platformCapabilityServiceProvider = Provider<PlatformCapabilityService>((
  ref,
) {
  return MethodChannelCapabilityService();
});

/// Provider exposing the list of installed applications queried via [PlatformCapabilityService].
final installedApplicationsProvider = FutureProvider<List<Map<String, String>>>(
  (ref) async {
    final service = ref.watch(platformCapabilityServiceProvider);
    return service.getInstalledApplications();
  },
);

/// Provider exposing the native Android [EnforcementPlatformService].
final enforcementPlatformServiceProvider = Provider<EnforcementPlatformService>(
  (ref) {
    return MethodChannelEnforcementPlatformService();
  },
);
