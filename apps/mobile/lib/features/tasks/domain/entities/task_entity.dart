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
  final DateTime createdAt;
  final DateTime updatedAt;

  const TaskEntity({
    required this.id,
    this.templateId,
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
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'templateId': templateId,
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
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory TaskEntity.fromMap(Map<String, dynamic> map) {
    return TaskEntity(
      id: map['id'] as String,
      templateId: map['templateId'] as String?,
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
      createdAt: DateTime.parse(map['createdAt'] as String).toUtc(),
      updatedAt: DateTime.parse(map['updatedAt'] as String).toUtc(),
    );
  }

  /// Checks if the task is within 30 minutes of starting, or already past its start time.
  bool get isLockedForEditing {
    if (startTime == null || startTime!.isEmpty) return false;
    try {
      final now = DateTime.now();
      final parts = startTime!.split(':');
      if (parts.length != 2) return false;
      final startHour = int.parse(parts[0]);
      final startMinute = int.parse(parts[1]);
      final scheduledTime = DateTime(
        now.year,
        now.month,
        now.day,
        startHour,
        startMinute,
      );
      final difference = scheduledTime.difference(now);
      return difference.inMinutes <= 30;
    } catch (e) {
      return false;
    }
  }

  /// Computes the exact start DateTime for today based on [startTime].
  DateTime? get scheduledStartDateTime {
    if (startTime == null || startTime!.trim().isEmpty) return null;
    try {
      final parts = startTime!.trim().split(':');
      if (parts.length != 2) return null;
      final startHour = int.parse(parts[0]);
      final startMinute = int.parse(parts[1]);
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day, startHour, startMinute);
    } catch (_) {
      return null;
    }
  }

  /// Computes the exact end DateTime based on [startTime] and [durationMinutes].
  DateTime? get scheduledEndDateTime {
    final start = scheduledStartDateTime;
    if (start == null) return null;
    final duration = durationMinutes ?? 0;
    return start.add(Duration(minutes: duration));
  }

  /// Evaluates the task lifecycle state against the current clock:
  /// - [TaskLifecycleState.upcoming]: before startTime.
  /// - [TaskLifecycleState.running]: between startTime and endTime.
  /// - [TaskLifecycleState.completed]: after endTime or archived.
  TaskLifecycleState get lifecycleState {
    if (isArchived) return TaskLifecycleState.completed;

    final start = scheduledStartDateTime;
    final end = scheduledEndDateTime;
    if (start == null) return TaskLifecycleState.upcoming;

    final now = DateTime.now();
    if (now.isBefore(start)) {
      return TaskLifecycleState.upcoming;
    } else if (end != null &&
        (now.isBefore(end) || now.isAtSameMomentAs(end))) {
      return TaskLifecycleState.running;
    } else {
      return TaskLifecycleState.completed;
    }
  }

  /// Whether this task is currently active and executing.
  bool get isRunning => lifecycleState == TaskLifecycleState.running;

  /// Whether this task has finished execution and is in history/read-only mode.
  bool get isCompleted => lifecycleState == TaskLifecycleState.completed;

  /// Whether this task is scheduled for the future.
  bool get isUpcoming => lifecycleState == TaskLifecycleState.upcoming;

  /// Determines whether the task can be edited:
  /// Strictly only allowed when [upcoming] AND NOT within the 30-minute pre-lockdown window.
  bool get canEdit {
    if (isArchived) return false;
    if (lifecycleState != TaskLifecycleState.upcoming) return false;
    return !isLockedForEditing;
  }

  /// Determines whether the task can be deleted or archived:
  /// Strictly only allowed when [upcoming] AND NOT within the 30-minute pre-lockdown window.
  bool get canDelete {
    if (isArchived) return false;
    if (lifecycleState != TaskLifecycleState.upcoming) return false;
    return !isLockedForEditing;
  }

  TaskEntity copyWith({
    String? id,
    String? templateId,
    String? title,
    String? description,
    TaskType? taskType,
    List<String>? restrictedApps,
    List<String>? permittedApps,
    MovementTaskConfiguration? movementConfig,
    String? startTime,
    int? durationMinutes,
    int? targetSteps,
    bool? enforceWithTime,
    bool? isArchived,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskEntity(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      title: title ?? this.title,
      description: description ?? this.description,
      taskType: taskType ?? this.taskType,
      restrictedApps: restrictedApps ?? this.restrictedApps,
      permittedApps: permittedApps ?? this.permittedApps,
      movementConfig: movementConfig ?? this.movementConfig,
      startTime: startTime ?? this.startTime,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      targetSteps: targetSteps ?? this.targetSteps,
      enforceWithTime: enforceWithTime ?? this.enforceWithTime,
      isArchived: isArchived ?? this.isArchived,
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
