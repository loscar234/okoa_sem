import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../domain/entities/schedule_occurrence_entity.dart';
import '../../domain/entities/schedule_template_entity.dart';

/// Pure presentation entity representing a recurring schedule with its associated task and next occurrence.
class RecurringScheduleItem {
  final ScheduleTemplateEntity template;
  final TaskEntity? task;
  final DateTime? nextOccurrence;
  final String status;

  const RecurringScheduleItem({
    required this.template,
    this.task,
    this.nextOccurrence,
    this.status = 'ACTIVE',
  });

  String get id => template.id;

  String get title {
    if (task != null && task!.title.trim().isNotEmpty) {
      return task!.title;
    }
    if (template.name.trim().isNotEmpty) {
      return template.name;
    }
    return 'Task unavailable';
  }

  String? get description => task?.description;
  TaskType? get taskType => task?.taskType;
  List<int> get recurrenceDays => template.recurrenceRules;
  String get startTime => template.startTime;
  String get endTime => template.endTime;
  String get timezonePolicy => template.timezonePolicy;
}

/// Calculates the next upcoming occurrence for a recurring template based on its recurrence rules and time.
DateTime? calculateNextOccurrence(
  ScheduleTemplateEntity template,
  DateTime now,
) {
  if (template.recurrenceRules.isEmpty) return null;

  final startParts = template.startTime.split(':');
  if (startParts.length < 2) return null;
  final startHour = int.tryParse(startParts[0]) ?? 0;
  final startMinute = int.tryParse(startParts[1]) ?? 0;

  final endParts = template.endTime.split(':');
  final endHour = endParts.length >= 2 ? (int.tryParse(endParts[0]) ?? 0) : 0;
  final endMinute = endParts.length >= 2 ? (int.tryParse(endParts[1]) ?? 0) : 0;

  // Search upcoming 14 days
  for (int i = 0; i < 14; i++) {
    final candidateDay = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(Duration(days: i));
    if (template.recurrenceRules.contains(candidateDay.weekday)) {
      final sessionStart = DateTime(
        candidateDay.year,
        candidateDay.month,
        candidateDay.day,
        startHour,
        startMinute,
      );
      final sessionEnd = DateTime(
        candidateDay.year,
        candidateDay.month,
        candidateDay.day,
        endHour,
        endMinute,
      );

      if (i == 0) {
        if (now.isBefore(sessionEnd)) {
          return sessionStart;
        }
      } else {
        return sessionStart;
      }
    }
  }
  return null;
}

/// Riverpod controller providing strictly recurring schedule templates with resolved tasks.
class RecurringAgendaController
    extends AsyncNotifier<List<RecurringScheduleItem>> {
  @override
  Future<List<RecurringScheduleItem>> build() async {
    return _fetchRecurringSchedules();
  }

  Future<List<RecurringScheduleItem>> _fetchRecurringSchedules() async {
    final scheduleRepo = ref.watch(scheduleRepositoryProvider);
    final taskRepo = ref.watch(taskRepositoryProvider);

    // 1. Fetch all templates and strictly filter for recurring templates
    final allTemplates = await scheduleRepo.getAllTemplates();
    final recurringTemplates = allTemplates
        .where((t) => t.isRecurring)
        .toList();

    // 2. Resolve tasks in batch to prevent N+1 queries and eliminate loading flickers
    final allTasks = await taskRepo.getAllTasks();
    final taskMap = {for (final t in allTasks) t.id: t};

    // 3. Formulate presentation items with status and next occurrences
    final now = DateTime.now();
    final items = <RecurringScheduleItem>[];

    for (final template in recurringTemplates) {
      final task = taskMap[template.taskId];
      final nextOcc = calculateNextOccurrence(template, now);
      final status = (task != null && task.isArchived) ? 'PAUSED' : 'ACTIVE';

      items.add(
        RecurringScheduleItem(
          template: template,
          task: task,
          nextOccurrence: nextOcc,
          status: status,
        ),
      );
    }

    // Sort by next occurrence, then by start time
    items.sort((a, b) {
      if (a.nextOccurrence != null && b.nextOccurrence != null) {
        return a.nextOccurrence!.compareTo(b.nextOccurrence!);
      }
      if (a.nextOccurrence != null) return -1;
      if (b.nextOccurrence != null) return 1;
      return a.startTime.compareTo(b.startTime);
    });

    return items;
  }

  /// Manually triggers a reload of the recurring agenda.
  Future<void> refresh() async {
    if (!ref.mounted) return;
    state = const AsyncValue.loading();
    final nextState = await AsyncValue.guard(() => _fetchRecurringSchedules());
    if (!ref.mounted) return;
    state = nextState;
  }
}

/// Provider exposing strictly recurring schedule templates.
final recurringAgendaControllerProvider =
    AsyncNotifierProvider<
      RecurringAgendaController,
      List<RecurringScheduleItem>
    >(RecurringAgendaController.new);

/// Riverpod state controller providing the upcoming 7-day schedule agenda (for occurrences consumers).
class AgendaController extends AsyncNotifier<List<ScheduleOccurrenceEntity>> {
  @override
  Future<List<ScheduleOccurrenceEntity>> build() async {
    return _fetchAgenda();
  }

  Future<List<ScheduleOccurrenceEntity>> _fetchAgenda() async {
    final repository = ref.read(scheduleRepositoryProvider);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 7));
    return repository.getOccurrencesForDateRange(start, end);
  }

  /// Manually triggers a reload of the upcoming agenda and recurring schedules.
  Future<void> refresh() async {
    if (!ref.mounted) return;
    state = const AsyncValue.loading();
    final nextState = await AsyncValue.guard(() => _fetchAgenda());
    if (!ref.mounted) return;
    state = nextState;
    ref.invalidate(recurringAgendaControllerProvider);
  }

  /// Resolves the parent [TaskEntity] for a given [templateId].
  Future<TaskEntity?> getTaskForOccurrence(String templateId) async {
    try {
      final scheduleRepo = ref.read(scheduleRepositoryProvider);
      final taskRepo = ref.read(taskRepositoryProvider);
      final template = await scheduleRepo.getTemplateById(templateId);
      return await taskRepo.getTaskById(template.taskId);
    } catch (_) {
      return null;
    }
  }
}

/// Provider exposing the reactive [AgendaController] and list of upcoming occurrences.
final agendaControllerProvider =
    AsyncNotifierProvider<AgendaController, List<ScheduleOccurrenceEntity>>(
      AgendaController.new,
    );

/// Family provider resolving the [TaskEntity] associated with a [templateId].
final taskForTemplateProvider = FutureProvider.family<TaskEntity?, String>((
  ref,
  templateId,
) async {
  try {
    final scheduleRepo = ref.watch(scheduleRepositoryProvider);
    final taskRepo = ref.watch(taskRepositoryProvider);
    final template = await scheduleRepo.getTemplateById(templateId);
    return await taskRepo.getTaskById(template.taskId);
  } catch (_) {
    return null;
  }
});

/// Family provider resolving a [ScheduleTemplateEntity] by its [templateId].
final templateByIdProvider =
    FutureProvider.family<ScheduleTemplateEntity?, String>((
      ref,
      templateId,
    ) async {
      try {
        final scheduleRepo = ref.watch(scheduleRepositoryProvider);
        return await scheduleRepo.getTemplateById(templateId);
      } catch (_) {
        return null;
      }
    });

/// Family provider resolving a [ScheduleOccurrenceEntity] by its [occurrenceId].
final occurrenceByIdProvider =
    FutureProvider.family<ScheduleOccurrenceEntity?, String>((
      ref,
      occurrenceId,
    ) async {
      try {
        final scheduleRepo = ref.watch(scheduleRepositoryProvider);
        return await scheduleRepo.getOccurrenceById(occurrenceId);
      } catch (_) {
        return null;
      }
    });
