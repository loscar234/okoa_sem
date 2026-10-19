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
class TaskEntity {
  final String id;
  final String title;
  final String description;
  final TaskType taskType;
  final List<String> restrictedApps;
  final List<String> permittedApps;
  final MovementTaskConfiguration? movementConfig;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;

  const TaskEntity({
    required this.id,
    required this.title,
    required this.description,
    required this.taskType,
    this.restrictedApps = const [],
    this.permittedApps = const [],
    this.movementConfig,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'taskType': taskType.name,
      'restrictedApps': restrictedApps,
      'permittedApps': permittedApps,
      'movementConfig': movementConfig?.toMap(),
      'isArchived': isArchived,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory TaskEntity.fromMap(Map<String, dynamic> map) {
    return TaskEntity(
      id: map['id'] as String,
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
      isArchived: map['isArchived'] as bool? ?? false,
      createdAt: DateTime.parse(map['createdAt'] as String).toUtc(),
      updatedAt: DateTime.parse(map['updatedAt'] as String).toUtc(),
    );
  }

  TaskEntity copyWith({
    String? id,
    String? title,
    String? description,
    TaskType? taskType,
    List<String>? restrictedApps,
    List<String>? permittedApps,
    MovementTaskConfiguration? movementConfig,
    bool? isArchived,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      taskType: taskType ?? this.taskType,
      restrictedApps: restrictedApps ?? this.restrictedApps,
      permittedApps: permittedApps ?? this.permittedApps,
      movementConfig: movementConfig ?? this.movementConfig,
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
          title == other.title &&
          description == other.description &&
          taskType == other.taskType &&
          movementConfig == other.movementConfig &&
          isArchived == other.isArchived &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt &&
          _listEquals(restrictedApps, other.restrictedApps) &&
          _listEquals(permittedApps, other.permittedApps);

  @override
  int get hashCode =>
      id.hashCode ^
      title.hashCode ^
      description.hashCode ^
      taskType.hashCode ^
      movementConfig.hashCode ^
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
        'restricted: ${restrictedApps.length}, permitted: ${permittedApps.length}, '
        'movementConfig: $movementConfig, isArchived: $isArchived)';
  }
}
