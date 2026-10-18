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

  /// Retrieves whether the user has completed the initial onboarding flow.
  /// Defaults to `false` if not set or invalid.
  Future<bool> hasCompletedOnboarding();

  /// Persists the onboarding completion status.
  Future<void> setOnboardingCompleted(bool isCompleted);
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
}
