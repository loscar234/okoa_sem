/// Operational enforcement states representing the real-time device restriction status.
enum EnforcementStatus {
  /// No scheduled enforcement session is active; device operates normally.
  idle,

  /// Active focus session in progress; restricted applications are actively intercepted and blocked.
  active,

  /// The active enforcement session has been temporarily or manually overridden.
  overridden,

  /// The active enforcement window has successfully completed all intervals.
  completed,

  /// An unexpected error, permission loss, or service interruption occurred.
  error;

  static EnforcementStatus fromString(String value) {
    return EnforcementStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => EnforcementStatus.idle,
    );
  }
}
