/// Lifecycle and availability states for enforcement override sessions and allowances.
enum OverrideStatus {
  /// Override allowance is available to be requested for the current calendar day.
  available,

  /// An override is currently active and restrictions are temporarily suspended.
  active,

  /// An active override duration has fully elapsed and restrictions should resume.
  expired,

  /// The daily override allowance has been completely consumed for the current calendar day.
  exhausted;

  /// Whether an override is currently active.
  bool get isActive => this == OverrideStatus.active;

  /// Whether ordinary overrides can currently be requested.
  bool get isAvailable => this == OverrideStatus.available;

  /// Whether an override session has elapsed.
  bool get isExpired => this == OverrideStatus.expired;

  /// Whether the daily quota has been exhausted.
  bool get isExhausted => this == OverrideStatus.exhausted;

  static OverrideStatus fromString(String value) {
    return OverrideStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == value.trim().toLowerCase(),
      orElse: () => OverrideStatus.available,
    );
  }
}
