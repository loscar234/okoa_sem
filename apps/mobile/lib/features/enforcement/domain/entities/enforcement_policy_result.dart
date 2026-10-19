import 'enforcement_status.dart';

/// Computed enforcement policy outcome containing the active status
/// and mathematically resolved sets of restricted and permitted applications.
class EnforcementPolicyResult {
  final EnforcementStatus status;
  final Set<String> restrictedApps;
  final Set<String> permittedApps;

  const EnforcementPolicyResult({
    required this.status,
    required this.restrictedApps,
    required this.permittedApps,
  });

  /// Factory constructor for idle status with empty package sets.
  const EnforcementPolicyResult.idle()
    : status = EnforcementStatus.idle,
      restrictedApps = const {},
      permittedApps = const {};

  /// Whether active application restriction is currently required.
  bool get hasRestrictions =>
      status == EnforcementStatus.active && restrictedApps.isNotEmpty;

  /// Whether a specific package name is restricted under this policy.
  bool isPackageRestricted(String packageName) =>
      restrictedApps.contains(packageName);

  /// Whether a specific package name is explicitly permitted under this policy.
  bool isPackagePermitted(String packageName) =>
      permittedApps.contains(packageName);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EnforcementPolicyResult &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          _setEquals(restrictedApps, other.restrictedApps) &&
          _setEquals(permittedApps, other.permittedApps);

  @override
  int get hashCode =>
      status.hashCode ^
      _setHashCode(restrictedApps) ^
      _setHashCode(permittedApps);

  static bool _setEquals<T>(Set<T> a, Set<T> b) {
    if (a.length != b.length) return false;
    return a.containsAll(b);
  }

  static int _setHashCode<T>(Set<T> set) {
    return set.fold(0, (prev, element) => prev ^ element.hashCode);
  }

  @override
  String toString() {
    return 'EnforcementPolicyResult(status: ${status.name}, '
        'restricted: ${restrictedApps.toList()}, permitted: ${permittedApps.toList()})';
  }
}
