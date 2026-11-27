/// Represents the concrete availability and operational state of a device capability.
///
/// Prevents silent failures by distinguishing between hardware capability,
/// user permission states, and runtime channel faults.
enum CapabilityStatus {
  /// The hardware and OS support the capability and all requisite permissions are granted.
  supported,

  /// The capability exists on the device, but the user must grant runtime or special permissions.
  permissionRequired,

  /// The capability requires permissions that the user has explicitly denied or revoked.
  permissionDenied,

  /// Android still reports the accessibility toggle as enabled, but the service
  /// binder is no longer alive and requires a manual toggle cycle.
  malfunctioning,

  /// The device hardware, Android API level, or manufacturer ROM does not support this capability.
  unsupported,

  /// An error or [PlatformException] occurred while querying the capability over the native channel.
  failed,

  /// The capability status could not be determined or the native platform returned an unrecognized state.
  unknown;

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
      case 'MALFUNCTIONING':
        return CapabilityStatus.malfunctioning;
      case 'UNSUPPORTED':
        return CapabilityStatus.unsupported;
      case 'FAILED':
        return CapabilityStatus.failed;
      default:
        return CapabilityStatus.unknown;
    }
  }
}
