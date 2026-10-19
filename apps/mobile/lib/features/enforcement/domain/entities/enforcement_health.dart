/// Represents the concrete operational health of the application enforcement pipeline.
///
/// Prevents false senses of security by strictly differentiating between user permission
/// settings, active OS runtime binding states, and unconfirmed states.
enum EnforcementHealth {
  /// Accessibility Service is actively running, bound, and verified connected by the OS.
  enabled,

  /// Accessibility Service is disabled by the user in Android System Settings.
  disabled,

  /// Accessibility Service permission is granted in Settings, but the service process
  /// was dropped, killed, or temporarily unbound by the operating system.
  disconnected,

  /// Crucial platform capabilities (e.g. Accessibility or Usage Stats) are denied,
  /// unsupported by the ROM, or unavailable on this device.
  permissionUnavailable,

  /// Initial or indeterminate state before OS capabilities have been evaluated.
  statusUnconfirmed;

  /// Returns `true` only when the enforcement pipeline is completely active,
  /// running, and verified operational by the host operating system.
  bool get isOperational => this == EnforcementHealth.enabled;

  /// Returns `true` if the state indicates a failure, disconnection, or missing permission
  /// that requires honest guidance or user remediation.
  bool get requiresAction =>
      this == EnforcementHealth.disabled ||
      this == EnforcementHealth.disconnected ||
      this == EnforcementHealth.permissionUnavailable;

  /// Returns `true` if operating system permissions are disabled or unavailable.
  bool get isPermissionRequired =>
      this == EnforcementHealth.disabled ||
      this == EnforcementHealth.permissionUnavailable;

  /// Human-readable display label for the health status.
  String get displayLabel => switch (this) {
    EnforcementHealth.enabled => 'Protection Active',
    EnforcementHealth.disabled => 'Protection Disabled',
    EnforcementHealth.disconnected =>
      'Protection Paused (Service Disconnected)',
    EnforcementHealth.permissionUnavailable => 'Permissions Unavailable',
    EnforcementHealth.statusUnconfirmed => 'Checking Protection Status...',
  };
}
