import '../../../tasks/domain/repositories/task_repository.dart';
import '../entities/schedule_template_entity.dart';
import '../repositories/schedule_repository.dart';
import 'schedule_generator_service.dart';

/// Domain service responsible for detecting scheduling overlaps and conflicts
/// across proposed time intervals and existing scheduled sessions.
class ConflictDetectorService {
  final ScheduleRepository scheduleRepository;
  final TaskRepository taskRepository;

  const ConflictDetectorService({
    required this.scheduleRepository,
    required this.taskRepository,
  });

  /// Evaluates whether the proposed time interval [start] to [end] overlaps
  /// with any existing scheduled session.
  ///
  /// Optionally ignores occurrences associated with [excludeTemplateId] (e.g., when editing).
  ///
  /// Returns a formatted warning string if an overlap exists, or `null` if the interval is clear.
  Future<String?> checkConflict({
    required DateTime start,
    required DateTime end,
    String? excludeTemplateId,
  }) async {
    final overlaps = await scheduleRepository.getOverlappingOccurrences(
      start,
      end,
    );

    final filtered = excludeTemplateId != null
        ? overlaps.where((o) => o.templateId != excludeTemplateId).toList()
        : overlaps;

    if (filtered.isEmpty) {
      return null;
    }

    // Resolve the title of the overlapping task for a clear, educational warning
    final firstConflict = filtered.first;
    try {
      final template = await scheduleRepository.getTemplateById(
        firstConflict.templateId,
      );
      final task = await taskRepository.getTaskById(template.taskId);
      return "Warning: This schedule overlaps with '${task.title}'.";
    } catch (_) {
      return 'Warning: This schedule overlaps with an existing scheduled session.';
    }
  }

  /// Evaluates whether recurring sessions generated from [template] between [windowStart]
  /// and [windowEnd] conflict with any existing scheduled occurrences.
  Future<String?> checkTemplateConflicts({
    required ScheduleTemplateEntity template,
    required DateTime windowStart,
    required DateTime windowEnd,
    ScheduleGeneratorService generator = const ScheduleGeneratorService(),
  }) async {
    final occurrences = generator.generateOccurrences(
      template: template,
      windowStart: windowStart,
      windowEnd: windowEnd,
    );

    for (final occ in occurrences) {
      if (occ.actualStartTime != null && occ.actualEndTime != null) {
        final warning = await checkConflict(
          start: occ.actualStartTime!,
          end: occ.actualEndTime!,
          excludeTemplateId: template.id,
        );
        if (warning != null) {
          return warning;
        }
      }
    }

    return null;
  }
}
