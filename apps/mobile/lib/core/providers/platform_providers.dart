import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/enforcement/data/enforcement_platform_service.dart';
import '../platform/method_channel_capability_service.dart';
import '../platform/platform_capability_service.dart';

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
