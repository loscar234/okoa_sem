import 'package:flutter/services.dart';

import 'capability_status.dart';
import 'platform_capability_service.dart';

/// Concrete [PlatformCapabilityService] delegating capability queries to native
/// Kotlin code over Flutter's [MethodChannel].
class MethodChannelCapabilityService implements PlatformCapabilityService {
  static const String defaultChannelName = 'com.okoasem/platform_capabilities';

  final MethodChannel _channel;

  MethodChannelCapabilityService([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel(defaultChannelName);

  @override
  Future<CapabilityStatus> checkCapabilityAvailability(
    String capabilityName,
  ) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'checkCapabilityAvailability',
        <String, dynamic>{'capabilityName': capabilityName},
      );
      return CapabilityStatus.fromString(result);
    } on PlatformException {
      return CapabilityStatus.failed;
    } catch (_) {
      return CapabilityStatus.failed;
    }
  }

  @override
  Future<void> requestCapabilityEnvironment(String capabilityName) async {
    try {
      await _channel.invokeMethod<void>(
        'requestCapabilityEnvironment',
        <String, dynamic>{'capabilityName': capabilityName},
      );
    } on PlatformException {
      // Platform exception handled gracefully
    } catch (_) {}
  }
}
