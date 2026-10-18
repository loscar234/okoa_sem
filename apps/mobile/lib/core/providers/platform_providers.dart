import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/method_channel_capability_service.dart';
import '../platform/platform_capability_service.dart';

/// Provider exposing the native Android [PlatformCapabilityService].
final platformCapabilityServiceProvider = Provider<PlatformCapabilityService>((
  ref,
) {
  return MethodChannelCapabilityService();
});
