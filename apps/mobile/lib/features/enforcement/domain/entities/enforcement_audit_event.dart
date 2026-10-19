/// Pure Dart domain model representing a bounded diagnostic troubleshooting record.
///
/// **Privacy Policy**:
/// Strictly contains only non-sensitive diagnostic telemetry (category, timestamps,
/// package identifiers, and outcome flags). Raw screen contents, user typed text,
/// window accessibility nodes, and personal messages are NEVER captured or logged.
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
