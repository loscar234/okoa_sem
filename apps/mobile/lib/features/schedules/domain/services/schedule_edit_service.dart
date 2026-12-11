import '../entities/schedule_template_entity.dart';
import '../repositories/schedule_repository.dart';
import 'schedule_generator_service.dart';

/// Domain service orchestrating safe schedule template edits.
///
/// Enforces the OKOA SEM Edit Policy:
/// - Historical completion records and past occurrences are strictly immutable.
/// - Template edits only replace *future pending* occurrences from [effectiveFrom] forward.
/// - Future occurrences are regenerated idempotently and inserted with collision protection.
class ScheduleEditService {
  final ScheduleRepository scheduleRepository;
  final ScheduleGeneratorService generatorService;

  const ScheduleEditService({
    required this.scheduleRepository,
    this.generatorService = const ScheduleGeneratorService(),
  });

  /// Updates an existing recurring schedule template while preserving historical sessions.
  ///
  /// Parameters:
  /// - [updatedTemplate]: The modified template with new times or recurrence rules.
  /// - [effectiveFrom]: The cutoff date from which pending occurrences are replaced (typically today).
  /// - [windowEnd]: The boundary of the future generation window.
  Future<void> updateRecurringSchedule({
    required ScheduleTemplateEntity updatedTemplate,
    required DateTime effectiveFrom,
    required DateTime windowEnd,
  }) async {
    final existingTemplate = await scheduleRepository.getTemplateById(
      updatedTemplate.id,
    );
    final preservedTemplate = updatedTemplate.copyWith(
      timezonePolicy: existingTemplate.timezonePolicy,
    );

    // Generate before mutating persisted data so an unknown timezone cannot
    // leave the template edited with its pending occurrences deleted.
    final newOccurrences = generatorService.generateOccurrences(
      template: preservedTemplate,
      windowStart: effectiveFrom,
      windowEnd: windowEnd,
    );

    await scheduleRepository.updateRecurringSchedule(preservedTemplate);
    await scheduleRepository.deletePendingFutureOccurrences(
      preservedTemplate.id,
      effectiveFrom,
    );
    await scheduleRepository.batchInsertOccurrences(newOccurrences);
  }
}
