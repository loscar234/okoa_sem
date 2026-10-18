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
    // Step a: Update the template definition in the repository
    await scheduleRepository.updateRecurringSchedule(updatedTemplate);

    // Step b: Purge only future pending occurrences, leaving past and completed records intact
    await scheduleRepository.deletePendingFutureOccurrences(
      updatedTemplate.id,
      effectiveFrom,
    );

    // Step c: Regenerate future occurrences based on the new recurrence rules
    final newOccurrences = generatorService.generateOccurrences(
      template: updatedTemplate,
      windowStart: effectiveFrom,
      windowEnd: windowEnd,
    );

    // Step d: Idempotently batch insert newly generated occurrences
    await scheduleRepository.batchInsertOccurrences(newOccurrences);
  }
}
