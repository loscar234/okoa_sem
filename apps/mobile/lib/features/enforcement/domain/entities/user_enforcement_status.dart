import 'enforcement_health.dart';
import 'enforcement_policy_result.dart';
import 'enforcement_status.dart';

/// Standard user-facing service status categories.
///
/// Ensures clear, predictable messaging aligned across UI banners,
/// settings screens, and restriction overlays.
enum UserEnforcementStatus {
  /// Accessibility service is active and a restriction policy is currently running.
  protectionActive,

  /// Accessibility service is healthy, but no eligible app restriction is active right now.
  noRestrictionScheduled,

  /// Android Accessibility capability is turned off or denied by the user.
  permissionRequired,

  /// Operating system capability state cannot currently be confirmed.
  protectionStatusUnknown,

  /// Configuration or service problem needs user or system attention (e.g. unbound service).
  recoveryNeeded;

  /// User-facing label conforming to the OKOA SEM specification.
  String get label => switch (this) {
    UserEnforcementStatus.protectionActive => 'Protection active',
    UserEnforcementStatus.noRestrictionScheduled => 'No restriction scheduled',
    UserEnforcementStatus.permissionRequired => 'Permission required',
    UserEnforcementStatus.protectionStatusUnknown =>
      'Protection status unknown',
    UserEnforcementStatus.recoveryNeeded => 'Recovery needed',
  };

  /// Evaluates current [EnforcementHealth] and [EnforcementPolicyResult] to compute
  /// the single authoritative [UserEnforcementStatus].
  static UserEnforcementStatus resolve({
    required EnforcementHealth health,
    required EnforcementPolicyResult? policyResult,
  }) {
    // 1. Health state takes precedence for missing capabilities and recovery needs
    if (health == EnforcementHealth.disabled) {
      return UserEnforcementStatus.permissionRequired;
    }
    if (health == EnforcementHealth.disconnected ||
        health == EnforcementHealth.permissionUnavailable) {
      return UserEnforcementStatus.recoveryNeeded;
    }
    if (health == EnforcementHealth.statusUnconfirmed) {
      return UserEnforcementStatus.protectionStatusUnknown;
    }

    // 2. When health is enabled/operational, check the active restriction policy
    if (health == EnforcementHealth.enabled) {
      if (policyResult != null &&
          policyResult.status == EnforcementStatus.active &&
          policyResult.restrictedApps.isNotEmpty) {
        return UserEnforcementStatus.protectionActive;
      }
      return UserEnforcementStatus.noRestrictionScheduled;
    }

    return UserEnforcementStatus.protectionStatusUnknown;
  }
}
