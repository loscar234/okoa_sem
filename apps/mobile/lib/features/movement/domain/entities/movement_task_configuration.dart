import 'dart:convert';

/// Type-specific movement configuration parameters for movement tasks.
class MovementTaskConfiguration {
  /// Target step count to achieve (e.g. 2,000 steps).
  final int targetSteps;

  /// Optional minimum active duration required in minutes (0 if purely step-based).
  final int minimumQualifyingDurationMinutes;

  /// Whether reaching the step target completes the session early,
  /// or if the user must remain active until the scheduled window expires.
  final bool allowEarlyCompletion;

  const MovementTaskConfiguration({
    this.targetSteps = 2000,
    this.minimumQualifyingDurationMinutes = 0,
    this.allowEarlyCompletion = true,
  }) : assert(targetSteps > 0, 'Target steps must be greater than zero'),
       assert(
         minimumQualifyingDurationMinutes >= 0,
         'Minimum qualifying duration cannot be negative',
       );

  /// Evaluates whether the current progress satisfies the completion criteria.
  bool isTargetSatisfied({required int currentSteps, int elapsedMinutes = 0}) {
    final stepsReached = currentSteps >= targetSteps;
    final durationReached = elapsedMinutes >= minimumQualifyingDurationMinutes;

    if (allowEarlyCompletion) {
      return stepsReached && durationReached;
    } else {
      // When early completion is disabled, both steps and qualifying duration must be met
      return stepsReached && durationReached;
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'targetSteps': targetSteps,
      'minimumQualifyingDurationMinutes': minimumQualifyingDurationMinutes,
      'allowEarlyCompletion': allowEarlyCompletion,
    };
  }

  factory MovementTaskConfiguration.fromMap(Map<String, dynamic> map) {
    return MovementTaskConfiguration(
      targetSteps: (map['targetSteps'] as num?)?.toInt() ?? 2000,
      minimumQualifyingDurationMinutes:
          (map['minimumQualifyingDurationMinutes'] as num?)?.toInt() ?? 0,
      allowEarlyCompletion: map['allowEarlyCompletion'] as bool? ?? true,
    );
  }

  String toJson() => jsonEncode(toMap());

  factory MovementTaskConfiguration.fromJson(String source) {
    return MovementTaskConfiguration.fromMap(
      jsonDecode(source) as Map<String, dynamic>,
    );
  }

  MovementTaskConfiguration copyWith({
    int? targetSteps,
    int? minimumQualifyingDurationMinutes,
    bool? allowEarlyCompletion,
  }) {
    return MovementTaskConfiguration(
      targetSteps: targetSteps ?? this.targetSteps,
      minimumQualifyingDurationMinutes:
          minimumQualifyingDurationMinutes ??
          this.minimumQualifyingDurationMinutes,
      allowEarlyCompletion: allowEarlyCompletion ?? this.allowEarlyCompletion,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MovementTaskConfiguration &&
          runtimeType == other.runtimeType &&
          targetSteps == other.targetSteps &&
          minimumQualifyingDurationMinutes ==
              other.minimumQualifyingDurationMinutes &&
          allowEarlyCompletion == other.allowEarlyCompletion;

  @override
  int get hashCode =>
      targetSteps.hashCode ^
      minimumQualifyingDurationMinutes.hashCode ^
      allowEarlyCompletion.hashCode;

  @override
  String toString() {
    return 'MovementTaskConfiguration(targetSteps: $targetSteps, '
        'minimumQualifyingDurationMinutes: $minimumQualifyingDurationMinutes, '
        'allowEarlyCompletion: $allowEarlyCompletion)';
  }
}
