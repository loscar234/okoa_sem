import '../../../movement/domain/entities/movement_task_configuration.dart';

/// Supported task types defining the tracking and enforcement mechanism.
enum TaskType {
  time,
  application,
  movement;

  static TaskType fromString(String value) {
    return TaskType.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => TaskType.time,
    );
  }
}

/// Pure Dart domain entity representing a schedulable student task.
/// The 3 strict lifecycle states of a task.
enum TaskLifecycleState {
  /// The task is scheduled for the future. Can be edited or deleted
  /// unless it is within the 30-minute pre-lockdown window.
  upcoming,

  /// The task is currently executing. Editing and deleting are strictly disabled.
  /// The native enforcement engine is actively blocking restrictedApps.
  running,

  /// The task's durationMinutes has elapsed or the user finished it.
  /// It is moved to history/read-only mode.
  completed,
}

class TaskEntity {
  final String id;
  final String? templateId;
  final String? dateKey;
  final String title;
  final String description;
  final TaskType taskType;
  final List<String> restrictedApps;
  final List<String> permittedApps;
  final MovementTaskConfiguration? movementConfig;
  final String? startTime;
  final int? durationMinutes;
  final int? targetSteps;
  final bool enforceWithTime;
  final bool isArchived;
  final int overrideCount;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const TaskEntity({
    required this.id,
    this.templateId,
    this.dateKey,
    required this.title,
    required this.description,
    required this.taskType,
    this.restrictedApps = const [],
    this.permittedApps = const [],
    this.movementConfig,
    this.startTime,
    this.durationMinutes,
    this.targetSteps,
    this.enforceWithTime = false,
    this.isArchived = false,
    this.overrideCount = 0,
    this.status = 'PENDING',
    required this.createdAt,
    required this.updatedAt,
  });

  /// Checks if this task has reached the maximum permitted paid overrides (3 per task).
  bool get isMaxOverridesReached => overrideCount >= 3;

  static const String missingRequirementTitle = 'Add a task requirement';
  static const String missingRequirementMessage =
      'Choose at least one app to restrict, set a movement goal, or use both before creating your task.';

  /// Returns whether a task configuration satisfies at least one actionable
  /// enforcement capability: restricted apps or a positive movement step goal.
  static bool hasValidRequirements({
    required List<String> restrictedApps,
    int? targetSteps,
    MovementTaskConfiguration? movementConfig,
  }) {
    final hasRestrictedApps = restrictedApps.any(
      (pkg) => pkg.trim().isNotEmpty,
    );
    final hasValidMovementTarget =
        (targetSteps != null && targetSteps > 0) ||
        (targetSteps == null &&
            movementConfig != null &&
            movementConfig.targetSteps > 0);
    return hasRestrictedApps || hasValidMovementTarget;
  }

  /// Whether this task defines at least one restricted application package.
  bool get hasAppRestrictions =>
      restrictedApps.any((pkg) => pkg.trim().isNotEmpty);

  /// Whether this task has at least one actionable enforcement requirement
  /// (restricted applications and/or a positive step goal).
  bool get hasActionableRequirement => hasValidRequirements(
    restrictedApps: restrictedApps,
    targetSteps: targetSteps,
    movementConfig: movementConfig,
  );

  /// Whether this task defines a step-based movement requirement.
  bool get hasMovementRequirement =>
      taskType == TaskType.movement ||
      (targetSteps != null && targetSteps! > 0) ||
      (movementConfig != null && movementConfig!.targetSteps > 0);

  /// Whether this task combines movement execution with conditional app restrictions.
  bool get isMovementGatedRestriction =>
      taskType == TaskType.movement && hasAppRestrictions;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'templateId': templateId,
      'dateKey': dateKey,
      'title': title,
      'description': description,
      'taskType': taskType.name,
      'restrictedApps': restrictedApps,
      'permittedApps': permittedApps,
      'movementConfig': movementConfig?.toMap(),
      'startTime': startTime,
      'durationMinutes': durationMinutes,
      'targetSteps': targetSteps,
      'enforceWithTime': enforceWithTime,
      'isArchived': isArchived,
      'overrideCount': overrideCount,
      'status': status,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory TaskEntity.fromMap(Map<String, dynamic> map) {
    return TaskEntity(
      id: map['id'] as String,
      templateId: map['templateId'] as String?,
      dateKey: map['dateKey'] as String?,
      title: map['title'] as String,
      description: map['description'] as String? ?? '',
      taskType: TaskType.fromString(map['taskType'] as String),
      restrictedApps:
          (map['restrictedApps'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      permittedApps:
          (map['permittedApps'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      movementConfig: map['movementConfig'] != null
          ? MovementTaskConfiguration.fromMap(
              map['movementConfig'] as Map<String, dynamic>,
            )
          : null,
      startTime: map['startTime'] as String?,
      durationMinutes: (map['durationMinutes'] as num?)?.toInt(),
      targetSteps: (map['targetSteps'] as num?)?.toInt(),
      enforceWithTime: map['enforceWithTime'] as bool? ?? false,
      isArchived: map['isArchived'] as bool? ?? false,
      overrideCount: (map['overrideCount'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'PENDING',
      createdAt: DateTime.parse(map['createdAt'] as String).toUtc(),
      updatedAt: DateTime.parse(map['updatedAt'] as String).toUtc(),
    );
  }

  /// Checks if the task is upcoming and begins within the next 30 minutes.
  bool get isLockedForEditing {
    if (isArchived) return false;
    final start = scheduledStartDateTime;
    if (start == null) return false;
    final now = DateTime.now();
    final difference = start.difference(now);
    return !difference.isNegative && difference.inMinutes <= 30;
  }

  /// Computes the exact start DateTime based on [startTime] and [dateKey] (falling back
  /// to the local calendar date of [createdAt], never floating to DateTime.now()).
  DateTime? get scheduledStartDateTime {
    if (startTime == null || startTime!.trim().isEmpty) return null;
    try {
      final parts = startTime!.trim().split(':');
      if (parts.length != 2) return null;
      final startHour = int.parse(parts[0]);
      final startMinute = int.parse(parts[1]);

      if (dateKey != null && dateKey!.trim().isNotEmpty) {
        final dateParts = dateKey!.trim().split('-');
        if (dateParts.length == 3) {
          final year = int.parse(dateParts[0]);
          final month = int.parse(dateParts[1]);
          final day = int.parse(dateParts[2]);
          return DateTime(year, month, day, startHour, startMinute);
        }
      }

      final localCreated = createdAt.toLocal();
      return DateTime(
        localCreated.year,
        localCreated.month,
        localCreated.day,
        startHour,
        startMinute,
      );
    } catch (_) {
      return null;
    }
  }

  /// Computes the exact end DateTime based on [startTime] and [durationMinutes].
  DateTime? get scheduledEndDateTime {
    final start = scheduledStartDateTime;
    if (start == null) return null;
    final duration = (durationMinutes != null && durationMinutes! > 0)
        ? durationMinutes!
        : 30;
    return start.add(Duration(minutes: duration));
  }

  /// Evaluates the task lifecycle state against an explicit instant [now]:
  /// - [TaskLifecycleState.upcoming]: currentTime is before startTime.
  /// - [TaskLifecycleState.running]: currentTime is inside [startTime, endTime).
  /// - [TaskLifecycleState.completed]: currentTime is at/after endTime or status is terminal/archived.
  TaskLifecycleState lifecycleStateAt(DateTime now) {
    final normalizedStatus = status.trim().toUpperCase();
    if (isArchived ||
        normalizedStatus == 'OVERRIDDEN' ||
        normalizedStatus == 'COMPLETED' ||
        normalizedStatus == 'CANCELLED' ||
        normalizedStatus == 'CANCELED' ||
        normalizedStatus == 'EXPIRED' ||
        normalizedStatus == 'MISSED' ||
        normalizedStatus == 'ARCHIVED') {
      return TaskLifecycleState.completed;
    }

    final start = scheduledStartDateTime;
    final end = scheduledEndDateTime;
    if (start == null || end == null) return TaskLifecycleState.upcoming;

    if (now.isBefore(start)) {
      return TaskLifecycleState.upcoming;
    } else if (!now.isBefore(end)) {
      return TaskLifecycleState.completed;
    } else {
      return TaskLifecycleState.running;
    }
  }

  /// Evaluates the task lifecycle state against the current clock:
  /// - [TaskLifecycleState.upcoming]: currentTime is before startTime.
  /// - [TaskLifecycleState.running]: currentTime is between startTime and endTime.
  /// - [TaskLifecycleState.completed]: currentTime is after endTime or archived.
  TaskLifecycleState get lifecycleState => lifecycleStateAt(DateTime.now());

  /// Whether this task is currently active and executing.
  bool get isRunning => lifecycleState == TaskLifecycleState.running;

  /// Whether this task has finished execution and is in history/read-only mode.
  bool get isCompleted => lifecycleState == TaskLifecycleState.completed;

  /// Whether this task is scheduled for the future.
  bool get isUpcoming => lifecycleState == TaskLifecycleState.upcoming;

  /// Determines whether the task can be edited:
  /// Strictly only allowed when [upcoming] AND NOT within the 30-minute pre-lockdown window.
  bool get canEdit {
    if (isArchived || status == 'OVERRIDDEN') return false;
    if (lifecycleState != TaskLifecycleState.upcoming) return false;
    return !isLockedForEditing;
  }

  /// Determines whether the task can be deleted or archived:
  /// Strictly only allowed when [upcoming] AND NOT within the 30-minute pre-lockdown window.
  bool get canDelete {
    if (isArchived || status == 'OVERRIDDEN') return false;
    if (lifecycleState != TaskLifecycleState.upcoming) return false;
    return !isLockedForEditing;
  }

  TaskEntity copyWith({
    String? id,
    String? templateId,
    String? dateKey,
    String? title,
    String? description,
    TaskType? taskType,
    List<String>? restrictedApps,
    List<String>? permittedApps,
    MovementTaskConfiguration? movementConfig,
    bool clearMovementRequirement = false,
    String? startTime,
    int? durationMinutes,
    int? targetSteps,
    bool? enforceWithTime,
    bool? isArchived,
    int? overrideCount,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskEntity(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      dateKey: dateKey ?? this.dateKey,
      title: title ?? this.title,
      description: description ?? this.description,
      taskType: taskType ?? this.taskType,
      restrictedApps: restrictedApps ?? this.restrictedApps,
      permittedApps: permittedApps ?? this.permittedApps,
      movementConfig: clearMovementRequirement
          ? null
          : (movementConfig ?? this.movementConfig),
      startTime: startTime ?? this.startTime,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      targetSteps: clearMovementRequirement
          ? null
          : (targetSteps ?? this.targetSteps),
      enforceWithTime: enforceWithTime ?? this.enforceWithTime,
      isArchived: isArchived ?? this.isArchived,
      overrideCount: overrideCount ?? this.overrideCount,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskEntity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          templateId == other.templateId &&
          dateKey == other.dateKey &&
          title == other.title &&
          description == other.description &&
          taskType == other.taskType &&
          movementConfig == other.movementConfig &&
          startTime == other.startTime &&
          durationMinutes == other.durationMinutes &&
          targetSteps == other.targetSteps &&
          enforceWithTime == other.enforceWithTime &&
          isArchived == other.isArchived &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt &&
          _listEquals(restrictedApps, other.restrictedApps) &&
          _listEquals(permittedApps, other.permittedApps);

  @override
  int get hashCode =>
      id.hashCode ^
      templateId.hashCode ^
      (dateKey?.hashCode ?? 0) ^
      title.hashCode ^
      description.hashCode ^
      taskType.hashCode ^
      movementConfig.hashCode ^
      startTime.hashCode ^
      durationMinutes.hashCode ^
      targetSteps.hashCode ^
      enforceWithTime.hashCode ^
      isArchived.hashCode ^
      createdAt.hashCode ^
      updatedAt.hashCode ^
      _listHashCode(restrictedApps) ^
      _listHashCode(permittedApps);

  static bool _listEquals<T>(List<T>? a, List<T>? b) {
    if (a == null) return b == null;
    if (b == null || a.length != b.length) return false;
    for (int index = 0; index < a.length; index += 1) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  static int _listHashCode<T>(List<T> list) {
    return list.fold(0, (prev, element) => prev ^ element.hashCode);
  }

  @override
  String toString() {
    return 'TaskEntity(id: $id, title: $title, taskType: ${taskType.name}, '
        'startTime: $startTime, duration: $durationMinutes, targetSteps: $targetSteps, '
        'enforceWithTime: $enforceWithTime, '
        'restricted: ${restrictedApps.length}, permitted: ${permittedApps.length}, '
        'movementConfig: $movementConfig, isArchived: $isArchived)';
  }
}
