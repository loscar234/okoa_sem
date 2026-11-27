/// Represents the concrete availability and operational state of a device capability.
///
/// Prevents silent failures by distinguishing between hardware capability,
/// user permission states, runtime channel faults, and binder malfunction.
enum CapabilityStatus {
  /// The hardware and OS support the capability and all requisite permissions are granted.
  /// For accessibility service: system setting ON + binder actively connected.
  supported,

  /// The capability exists on the device, but the user must grant runtime or special permissions.
  permissionRequired,

  /// The capability requires permissions that the user has explicitly denied or revoked.
  permissionDenied,

  /// The device hardware, Android API level, or manufacturer ROM does not support this capability.
  unsupported,

  /// An error or [PlatformException] occurred while querying the capability over the native channel.
  failed,

  /// The capability status could not be determined or the native platform returned an unrecognized state.
  unknown,

  /// **Accessibility Service specific**: System setting is ON but the service binder is dead/disconnected.
  /// Android shows "This service is malfunctioning." User must toggle the setting OFF and ON to rebind.
  malfunctioning;

  /// Parses a string representation from the native platform into a [CapabilityStatus].
  static CapabilityStatus fromString(String? value) {
    if (value == null) return CapabilityStatus.unknown;
    final normalized = value.trim().toUpperCase();
    switch (normalized) {
      case 'SUPPORTED':
        return CapabilityStatus.supported;
      case 'PERMISSION_REQUIRED':
        return CapabilityStatus.permissionRequired;
      case 'PERMISSION_DENIED':
        return CapabilityStatus.permissionDenied;
      case 'UNSUPPORTED':
        return CapabilityStatus.unsupported;
      case 'FAILED':
        return CapabilityStatus.failed;
      case 'MALFUNCTIONING':
        return CapabilityStatus.malfunctioning;
      default:
        return CapabilityStatus.unknown;
    }
  }
}
