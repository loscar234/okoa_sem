/// Operational enforcement modes representing strictness and intervention levels.
enum EnforcementMode {
  idle,
  focus,
  strict,
  violated;

  static EnforcementMode fromString(String value) {
    return EnforcementMode.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => EnforcementMode.idle,
    );
  }
}

/// Pure Dart domain entity tracking the real-time operational state of device enforcement.
class EnforcementStateEntity {
  final String? activeOccurrenceId;
  final EnforcementMode intendedMode;
  final EnforcementMode currentState;
  final DateTime lastTransitionTimestamp;

  const EnforcementStateEntity({
    this.activeOccurrenceId,
    required this.intendedMode,
    required this.currentState,
    required this.lastTransitionTimestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'activeOccurrenceId': activeOccurrenceId,
      'intendedMode': intendedMode.name,
      'currentState': currentState.name,
      'lastTransitionTimestamp': lastTransitionTimestamp
          .toUtc()
          .toIso8601String(),
    };
  }

  factory EnforcementStateEntity.fromMap(Map<String, dynamic> map) {
    return EnforcementStateEntity(
      activeOccurrenceId: map['activeOccurrenceId'] as String?,
      intendedMode: EnforcementMode.fromString(map['intendedMode'] as String),
      currentState: EnforcementMode.fromString(map['currentState'] as String),
      lastTransitionTimestamp: DateTime.parse(
        map['lastTransitionTimestamp'] as String,
      ).toUtc(),
    );
  }

  EnforcementStateEntity copyWith({
    String? activeOccurrenceId,
    EnforcementMode? intendedMode,
    EnforcementMode? currentState,
    DateTime? lastTransitionTimestamp,
  }) {
    return EnforcementStateEntity(
      activeOccurrenceId: activeOccurrenceId ?? this.activeOccurrenceId,
      intendedMode: intendedMode ?? this.intendedMode,
      currentState: currentState ?? this.currentState,
      lastTransitionTimestamp:
          lastTransitionTimestamp ?? this.lastTransitionTimestamp,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EnforcementStateEntity &&
          runtimeType == other.runtimeType &&
          activeOccurrenceId == other.activeOccurrenceId &&
          intendedMode == other.intendedMode &&
          currentState == other.currentState &&
          lastTransitionTimestamp == other.lastTransitionTimestamp;

  @override
  int get hashCode =>
      activeOccurrenceId.hashCode ^
      intendedMode.hashCode ^
      currentState.hashCode ^
      lastTransitionTimestamp.hashCode;

  @override
  String toString() {
    return 'EnforcementStateEntity(occurrence: $activeOccurrenceId, intended: ${intendedMode.name}, current: ${currentState.name})';
  }
}
