import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/preferences_repository.dart';
import '../../../core/providers/repository_providers.dart';
import '../domain/entities/enforcement_audit_event.dart';

/// Contract for recording and querying diagnostic troubleshooting events.
abstract class EnforcementAuditService {
  /// Records a diagnostic audit event to bounded local storage.
  ///
  /// Guarantees privacy: No user typed text, sensitive personal data,
  /// or raw accessibility window contents are ever logged.
  Future<void> recordEvent(EnforcementAuditEvent event);

  /// Retrieves the list of recorded diagnostic audit events (most recent first).
  Future<List<EnforcementAuditEvent>> getRecentEvents();

  /// Clears all recorded diagnostic audit events.
  Future<void> clearLogs();
}

/// Concrete implementation of [EnforcementAuditService] backed by [PreferencesRepository].
///
/// Implements a bounded FIFO ring buffer (maximum 50 events) to prevent table bloat.
class LocalEnforcementAuditServiceImpl implements EnforcementAuditService {
  static const String preferencesKey = 'enforcement_diagnostic_audit_logs';
  static const int maxEvents = 50;

  final PreferencesRepository _preferences;

  LocalEnforcementAuditServiceImpl(this._preferences);

  @override
  Future<void> recordEvent(EnforcementAuditEvent event) async {
    try {
      final currentList = await getRecentEvents();
      final updatedList = <EnforcementAuditEvent>[event, ...currentList];

      // Enforce ring buffer ceiling of 50 items
      if (updatedList.length > maxEvents) {
        updatedList.removeRange(maxEvents, updatedList.length);
      }

      final jsonPayload = jsonEncode(
        updatedList.map((e) => e.toMap()).toList(),
      );
      await _preferences.setString(preferencesKey, jsonPayload);
    } catch (_) {
      // Diagnostic telemetry failure should never crash the core app flow
    }
  }

  @override
  Future<List<EnforcementAuditEvent>> getRecentEvents() async {
    try {
      final rawJson = await _preferences.getString(preferencesKey);
      if (rawJson == null || rawJson.isEmpty) return [];

      final decoded = jsonDecode(rawJson) as List<dynamic>;
      return decoded
          .map(
            (item) =>
                EnforcementAuditEvent.fromMap(item as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> clearLogs() async {
    try {
      await _preferences.remove(preferencesKey);
    } catch (_) {}
  }
}

/// Provider exposing the [EnforcementAuditService].
final enforcementAuditServiceProvider = Provider<EnforcementAuditService>((
  ref,
) {
  final prefs = ref.watch(preferencesRepositoryProvider);
  return LocalEnforcementAuditServiceImpl(prefs);
});
