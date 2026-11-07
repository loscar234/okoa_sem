import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../domain/entities/schedule_occurrence_entity.dart';
import '../../domain/entities/schedule_template_entity.dart';

/// Riverpod state controller providing the upcoming 7-day schedule agenda.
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

  /// Manually triggers a reload of the upcoming agenda.
  Future<void> refresh() async {
    if (!ref.mounted) return;
    state = const AsyncValue.loading();
    final nextState = await AsyncValue.guard(() => _fetchAgenda());
    if (!ref.mounted) return;
    state = nextState;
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
