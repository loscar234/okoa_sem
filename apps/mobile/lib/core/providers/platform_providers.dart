import 'package:flutter_riverpod/flutter_riverpod.dart';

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
