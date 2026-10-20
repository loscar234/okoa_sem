import 'dart:convert';

import '../../features/planning/domain/entities/planning_deadline_config.dart';
import '../errors/exceptions.dart';
import 'app_database.dart';

/// Abstract contract for reading and writing persisted key-value app configurations.
abstract class PreferencesRepository {
  /// Retrieves the persisted string value for [key], or null if not found.
  Future<String?> getString(String key);

  /// Persists or updates the key-value pair [key] -> [value].
  Future<void> setString(String key, String value);

  /// Removes the key-value pair associated with [key].
  Future<void> remove(String key);

  /// Clears all stored key-value pairs.
  Future<void> clear();

  /// Key used to store onboarding completion status in preferences.
  static const String onboardingCompletedKey = 'onboarding_completed';

  /// Key used to store daily planning deadline configuration in preferences.
  static const String dailyPlanningDeadlineKey = 'daily_planning_deadline';

  /// Retrieves whether the user has completed the initial onboarding flow.
  /// Defaults to `false` if not set or invalid.
  Future<bool> hasCompletedOnboarding();

  /// Persists the onboarding completion status.
  Future<void> setOnboardingCompleted(bool isCompleted);

  /// Retrieves the daily planning deadline configuration, or null if not configured/invalid.
  Future<PlanningDeadlineConfig?> getDailyPlanningDeadline();

  /// Persists the daily planning deadline configuration as a JSON string.
  Future<void> setDailyPlanningDeadline(PlanningDeadlineConfig config);

  /// Formats the preferences storage key for a target date's plan completion timestamp.
  static String dailyPlanCompletionKey(DateTime targetDate) {
    final y = targetDate.year;
    final m = targetDate.month.toString().padLeft(2, '0');
    final d = targetDate.day.toString().padLeft(2, '0');
    return 'daily_plan_completed_$y$m$d';
  }

  /// Formats the preferences storage key for a target date's missed deadline timestamp.
  static String dailyPlanMissedKey(DateTime targetDate) {
    final y = targetDate.year;
    final m = targetDate.month.toString().padLeft(2, '0');
    final d = targetDate.day.toString().padLeft(2, '0');
    return 'daily_plan_missed_$y$m$d';
  }

  /// Retrieves the timestamp when the daily plan for [targetDate] was marked complete, or null.
  Future<DateTime?> getDailyPlanCompletion(DateTime targetDate);

  /// Persists the timestamp when the daily plan for [targetDate] was confirmed and completed.
  Future<void> setDailyPlanCompletion(
    DateTime targetDate,
    DateTime completedAt,
  );

  /// Retrieves the timestamp when the daily plan for [targetDate] was recorded as missed, or null.
  Future<DateTime?> getDailyPlanMissedAt(DateTime targetDate);

  /// Persists the timestamp when the daily plan for [targetDate] was missed.
  Future<void> setDailyPlanMissed(DateTime targetDate, DateTime missedAt);

  /// Key used to store the timestamp of the last successful cloud synchronization.
  static const String lastSyncTimestampKey = 'last_sync_timestamp';

  /// Retrieves the timestamp of the last successful cloud synchronization, or null.
  Future<DateTime?> getLastSyncTimestamp();

  /// Persists the timestamp of the last successful cloud synchronization.
  Future<void> setLastSyncTimestamp(DateTime timestamp);
}

/// Concrete implementation of [PreferencesRepository] backed by Drift's [AppPreferences] table.
class PreferencesRepositoryImpl implements PreferencesRepository {
  final AppDatabase database;

  PreferencesRepositoryImpl(this.database);

  @override
  Future<String?> getString(String key) async {
    try {
      final query = database.select(database.appPreferences)
        ..where((tbl) => tbl.key.equals(key));
      final record = await query.getSingleOrNull();
      return record?.value;
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to read preference for key: $key', e);
    }
  }

  @override
  Future<void> setString(String key, String value) async {
    try {
      await database
          .into(database.appPreferences)
          .insertOnConflictUpdate(
            AppPreferencesCompanion.insert(key: key, value: value),
          );
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to set preference for key: $key', e);
    }
  }

  @override
  Future<void> remove(String key) async {
    try {
      await (database.delete(
        database.appPreferences,
      )..where((tbl) => tbl.key.equals(key))).go();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to remove preference for key: $key', e);
    }
  }

  @override
  Future<void> clear() async {
    try {
      await database.delete(database.appPreferences).go();
    } catch (e) {
      if (e is DatabaseException) rethrow;
      throw DatabaseException('Failed to clear preferences', e);
    }
  }

  @override
  Future<bool> hasCompletedOnboarding() async {
    final value = await getString(PreferencesRepository.onboardingCompletedKey);
    return value == 'true';
  }

  @override
  Future<void> setOnboardingCompleted(bool isCompleted) async {
    await setString(
      PreferencesRepository.onboardingCompletedKey,
      isCompleted.toString(),
    );
  }

  @override
  Future<PlanningDeadlineConfig?> getDailyPlanningDeadline() async {
    try {
      final value = await getString(
        PreferencesRepository.dailyPlanningDeadlineKey,
      );
      if (value == null || value.trim().isEmpty) return null;
      final map = jsonDecode(value) as Map<String, dynamic>;
      return PlanningDeadlineConfig.fromMap(map);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setDailyPlanningDeadline(PlanningDeadlineConfig config) async {
    final jsonStr = jsonEncode(config.toMap());
    await setString(PreferencesRepository.dailyPlanningDeadlineKey, jsonStr);
  }

  @override
  Future<DateTime?> getDailyPlanCompletion(DateTime targetDate) async {
    final key = PreferencesRepository.dailyPlanCompletionKey(targetDate);
    final value = await getString(key);
    if (value == null || value.trim().isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }

  @override
  Future<void> setDailyPlanCompletion(
    DateTime targetDate,
    DateTime completedAt,
  ) async {
    final key = PreferencesRepository.dailyPlanCompletionKey(targetDate);
    await setString(key, completedAt.toUtc().toIso8601String());
  }

  @override
  Future<DateTime?> getDailyPlanMissedAt(DateTime targetDate) async {
    final key = PreferencesRepository.dailyPlanMissedKey(targetDate);
    final value = await getString(key);
    if (value == null || value.trim().isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }

  @override
  Future<void> setDailyPlanMissed(
    DateTime targetDate,
    DateTime missedAt,
  ) async {
    final key = PreferencesRepository.dailyPlanMissedKey(targetDate);
    await setString(key, missedAt.toUtc().toIso8601String());
  }

  @override
  Future<DateTime?> getLastSyncTimestamp() async {
    final value = await getString(PreferencesRepository.lastSyncTimestampKey);
    if (value == null || value.trim().isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }

  @override
  Future<void> setLastSyncTimestamp(DateTime timestamp) async {
    await setString(
      PreferencesRepository.lastSyncTimestampKey,
      timestamp.toUtc().toIso8601String(),
    );
  }
}
