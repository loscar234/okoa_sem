import '../entities/schedule_occurrence_entity.dart';
import '../entities/schedule_template_entity.dart';

/// Abstract domain repository interface for Schedule Template and Occurrence management.
abstract class ScheduleRepository {
  /// Atomically persists a schedule template and its corresponding initial occurrence.
  ///
  /// Wrapped in a single database transaction: both must succeed, or all changes roll back.
  Future<void> createOneTimeSchedule(
    ScheduleTemplateEntity template,
    ScheduleOccurrenceEntity occurrence, {
    bool simulateFailure = false,
  });

  /// Persists a recurring schedule template.
  ///
  /// Note: Generating individual occurrences across recurrence days is handled in Task 6.
  Future<void> createRecurringSchedule(
    ScheduleTemplateEntity template, {
    bool simulateFailure = false,
  });

  /// Inserts a batch of schedule occurrences, ignoring any conflicting IDs (idempotent).
  Future<void> batchInsertOccurrences(
    List<ScheduleOccurrenceEntity> occurrences,
  );

  /// Retrieves a schedule template by its unique [id].
  Future<ScheduleTemplateEntity> getTemplateById(String id);

  /// Retrieves all schedule templates associated with a specific [taskId].
  Future<List<ScheduleTemplateEntity>> getTemplatesForTask(String taskId);

  /// Retrieves all schedule templates (Folders).
  Future<List<ScheduleTemplateEntity>> getAllTemplates();

  /// Retrieves the total historical count of schedules created across all time.
  Future<int> getAllTimeScheduleCount();

  /// Retrieves or systematically auto-generates the daily ScheduleTemplate folder for [date] formatted as '[N] [YYYY-MM-DD]'.
  Future<ScheduleTemplateEntity> getOrCreateDailyScheduleTemplate(
    DateTime date,
  );

  /// Retrieves a schedule occurrence by its unique [id].
  Future<ScheduleOccurrenceEntity> getOccurrenceById(String id);

  /// Retrieves all valid, active schedule occurrences for a specific calendar date (UTC midnight).
  ///
  /// Filters out cancelled occurrences and occurrences whose parent tasks are archived.
  /// Results are ordered chronologically by start time.
  Future<List<ScheduleOccurrenceEntity>> getOccurrencesForDate(DateTime date);

  /// Retrieves the validated daily plan occurrences for [date], excluding cancelled
  /// occurrences and archived tasks, ordered chronologically by start time.
  Future<List<ScheduleOccurrenceEntity>> getValidDailyPlan(DateTime date);

  /// Retrieves all schedule occurrences within a date range [start] to [end].
  Future<List<ScheduleOccurrenceEntity>> getOccurrencesForDateRange(
    DateTime start,
    DateTime end,
  );

  /// Queries for any occurrences whose time boundaries overlap with [start] to [end].
  Future<List<ScheduleOccurrenceEntity>> getOverlappingOccurrences(
    DateTime start,
    DateTime end,
  );

  /// Deletes only pending occurrences matching [templateId] where scheduledDate >= [fromDate].
  /// Preserves historical past occurrences and non-pending (e.g. completed) records.
  Future<void> deletePendingFutureOccurrences(
    String templateId,
    DateTime fromDate,
  );

  /// Deletes all pending future occurrences associated with all templates of a given [taskId].
  Future<void> deletePendingFutureOccurrencesForTask(
    String taskId,
    DateTime fromDate,
  );

  /// Updates an existing recurring schedule template.
  Future<void> updateRecurringSchedule(ScheduleTemplateEntity updatedTemplate);

  /// Updates an existing schedule occurrence record (e.g. partial override reschedule or status sync).
  Future<void> updateOccurrence(ScheduleOccurrenceEntity occurrence);

  /// Updates only the status of an occurrence identified by [occurrenceId].
  Future<void> updateOccurrenceStatus(String occurrenceId, String status);

  /// Retrieves the active schedule occurrence at [timestamp], or null if no session is active.
  /// Filters out completed, cancelled, overridden, expired, missed occurrences and ineligible tasks.
  Future<ScheduleOccurrenceEntity?> getActiveOccurrenceAt(DateTime timestamp);

  /// Retrieves all active enforceable schedule occurrences at [timestamp].
  /// Filters out completed, cancelled, overridden, expired, missed occurrences and ineligible tasks.
  Future<List<ScheduleOccurrenceEntity>> getActiveOccurrencesAt(
    DateTime timestamp,
  );
}
