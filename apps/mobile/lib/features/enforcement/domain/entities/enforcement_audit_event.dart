/// Diagnostic categories for all Phase 8 and Phase 10 enforcement and override telemetry.
class EnforcementAuditCategories {
  // Phase 8 baseline categories
  static const String appBlocked = 'app_blocked';
  static const String enforcementStarted = 'enforcement_started';
  static const String enforcementStopped = 'enforcement_stopped';

  // Phase 10 override & emergency categories
  static const String overrideRequested = 'override_requested';
  static const String overrideAccepted = 'override_accepted';
  static const String overrideDenied = 'override_denied';
  static const String overrideExpired = 'override_expired';
  static const String overrideEndedEarly = 'override_ended_early';
  static const String emergencyActivated = 'emergency_activated';
  static const String emergencyEnded = 'emergency_ended';
  static const String restrictionReconciled = 'restriction_reconciled';
  static const String permissionRecoveryRequired =
      'permission_recovery_required';
  static const String statusUncertain = 'status_uncertain';

  /// Complete set of valid audit categories.
  static const List<String> all = [
    appBlocked,
    enforcementStarted,
    enforcementStopped,
    overrideRequested,
    overrideAccepted,
    overrideDenied,
    overrideExpired,
    overrideEndedEarly,
    emergencyActivated,
    emergencyEnded,
    restrictionReconciled,
    permissionRecoveryRequired,
    statusUncertain,
  ];

  static bool isValid(String category) => all.contains(category);
}

/// Pure Dart domain model representing a bounded diagnostic troubleshooting record.
///
/// **Privacy Policy**:
/// Strictly contains only non-sensitive diagnostic telemetry (category, timestamps,
/// package identifiers, occurrence/task IDs, and outcome flags). Raw screen contents,
/// user typed text, keystrokes, window accessibility nodes, personal messages, and
/// location coordinates are NEVER captured or logged.
class EnforcementAuditEvent {
  final String id;
  final String eventCategory;
  final DateTime timestamp;
  final String? packageIdentifier;
  final String? taskId;
  final String? occurrenceId;
  final String outcome;
  final bool serviceOperational;

  const EnforcementAuditEvent({
    required this.id,
    required this.eventCategory,
    required this.timestamp,
    this.packageIdentifier,
    this.taskId,
    this.occurrenceId,
    required this.outcome,
    required this.serviceOperational,
  });

  /// Factory for override request events.
  factory EnforcementAuditEvent.overrideRequested({
    required String id,
    required DateTime timestamp,
    String? taskId,
    String? occurrenceId,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.overrideRequested,
    timestamp: timestamp,
    taskId: taskId,
    occurrenceId: occurrenceId,
    outcome: 'requested',
    serviceOperational: serviceOperational,
  );

  /// Factory for accepted override events.
  factory EnforcementAuditEvent.overrideAccepted({
    required String id,
    required DateTime timestamp,
    String? taskId,
    String? occurrenceId,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.overrideAccepted,
    timestamp: timestamp,
    taskId: taskId,
    occurrenceId: occurrenceId,
    outcome: 'accepted',
    serviceOperational: serviceOperational,
  );

  /// Factory for denied override events.
  factory EnforcementAuditEvent.overrideDenied({
    required String id,
    required DateTime timestamp,
    String? taskId,
    String? occurrenceId,
    required String reason,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.overrideDenied,
    timestamp: timestamp,
    taskId: taskId,
    occurrenceId: occurrenceId,
    outcome: 'denied: $reason',
    serviceOperational: serviceOperational,
  );

  /// Factory for expired override events.
  factory EnforcementAuditEvent.overrideExpired({
    required String id,
    required DateTime timestamp,
    String? taskId,
    String? occurrenceId,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.overrideExpired,
    timestamp: timestamp,
    taskId: taskId,
    occurrenceId: occurrenceId,
    outcome: 'expired',
    serviceOperational: serviceOperational,
  );

  /// Factory for early override termination events.
  factory EnforcementAuditEvent.overrideEndedEarly({
    required String id,
    required DateTime timestamp,
    String? taskId,
    String? occurrenceId,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.overrideEndedEarly,
    timestamp: timestamp,
    taskId: taskId,
    occurrenceId: occurrenceId,
    outcome: 'ended_early',
    serviceOperational: serviceOperational,
  );

  /// Factory for break-glass emergency activation events.
  factory EnforcementAuditEvent.emergencyActivated({
    required String id,
    required DateTime timestamp,
    String? taskId,
    String? occurrenceId,
    required bool serviceOperational,
    String outcome = 'granted',
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.emergencyActivated,
    timestamp: timestamp,
    taskId: taskId,
    occurrenceId: occurrenceId,
    outcome: outcome,
    serviceOperational: serviceOperational,
  );

  /// Factory for emergency access conclusion events.
  factory EnforcementAuditEvent.emergencyEnded({
    required String id,
    required DateTime timestamp,
    String? taskId,
    String? occurrenceId,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.emergencyEnded,
    timestamp: timestamp,
    taskId: taskId,
    occurrenceId: occurrenceId,
    outcome: 'ended',
    serviceOperational: serviceOperational,
  );

  /// Factory for restriction reconciliation events.
  factory EnforcementAuditEvent.restrictionReconciled({
    required String id,
    required DateTime timestamp,
    String? taskId,
    String? occurrenceId,
    required String outcome,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.restrictionReconciled,
    timestamp: timestamp,
    taskId: taskId,
    occurrenceId: occurrenceId,
    outcome: outcome,
    serviceOperational: serviceOperational,
  );

  /// Factory for permission recovery requirement events.
  factory EnforcementAuditEvent.permissionRecoveryRequired({
    required String id,
    required DateTime timestamp,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.permissionRecoveryRequired,
    timestamp: timestamp,
    outcome: 'recovery_required',
    serviceOperational: serviceOperational,
  );

  /// Factory for status uncertainty events.
  factory EnforcementAuditEvent.statusUncertain({
    required String id,
    required DateTime timestamp,
    required bool serviceOperational,
  }) => EnforcementAuditEvent(
    id: id,
    eventCategory: EnforcementAuditCategories.statusUncertain,
    timestamp: timestamp,
    outcome: 'uncertain',
    serviceOperational: serviceOperational,
  );

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'eventCategory': eventCategory,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'packageIdentifier': packageIdentifier,
      'taskId': taskId,
      'occurrenceId': occurrenceId,
      'outcome': outcome,
      'serviceOperational': serviceOperational,
    };
  }

  factory EnforcementAuditEvent.fromMap(Map<String, dynamic> map) {
    return EnforcementAuditEvent(
      id: map['id'] as String,
      eventCategory: map['eventCategory'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String).toUtc(),
      packageIdentifier: map['packageIdentifier'] as String?,
      taskId: map['taskId'] as String?,
      occurrenceId: map['occurrenceId'] as String?,
      outcome: map['outcome'] as String? ?? 'unknown',
      serviceOperational: map['serviceOperational'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EnforcementAuditEvent &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          eventCategory == other.eventCategory &&
          timestamp == other.timestamp &&
          packageIdentifier == other.packageIdentifier &&
          taskId == other.taskId &&
          occurrenceId == other.occurrenceId &&
          outcome == other.outcome &&
          serviceOperational == other.serviceOperational;

  @override
  int get hashCode => Object.hash(
    id,
    eventCategory,
    timestamp,
    packageIdentifier,
    taskId,
    occurrenceId,
    outcome,
    serviceOperational,
  );

  @override
  String toString() {
    return 'EnforcementAuditEvent(category: $eventCategory, package: $packageIdentifier, outcome: $outcome, timestamp: $timestamp, serviceOperational: $serviceOperational)';
  }
}
