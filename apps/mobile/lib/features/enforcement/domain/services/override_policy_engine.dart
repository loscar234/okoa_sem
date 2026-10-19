import '../entities/override_session_entity.dart';
import '../entities/override_status.dart';

/// Result of an override evaluation or request decision.
class OverrideDecision {
  final bool isAllowed;
  final OverrideStatus status;
  final OverrideSessionEntity? session;
  final String? denialReason;
  final int remainingAllowance;

  const OverrideDecision.granted({
    required this.session,
    required this.remainingAllowance,
  }) : isAllowed = true,
       status = OverrideStatus.active,
       denialReason = null;

  const OverrideDecision.denied({
    required this.status,
    required this.denialReason,
    this.remainingAllowance = 0,
  }) : isAllowed = false,
       session = null;

  @override
  String toString() {
    return 'OverrideDecision(isAllowed: $isAllowed, status: $status, reason: $denialReason, remaining: $remainingAllowance)';
  }
}

/// Pure Dart domain engine evaluating enforcement override eligibility,
/// daily allowance quotas, duration bounding, duplicate rejection, and clock tampering defense.
class OverridePolicyEngine {
  const OverridePolicyEngine._();

  /// Maximum ordinary overrides permitted per local calendar day.
  static const int maxDailyOverrides = 2;

  /// Maximum duration permitted for a single override session in minutes.
  static const int maxOverrideDurationMinutes = 30;

  /// Formats a local date into the canonical calendar day key (`YYYY-MM-DD`).
  static String formatCalendarDayKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Calculates the remaining ordinary overrides available for today.
  static int calculateRemainingAllowance(int usedOverridesToday) {
    return (maxDailyOverrides - usedOverridesToday).clamp(0, maxDailyOverrides);
  }

  /// Evaluates an override request and determines whether it can be granted.
  ///
  /// Semantic Rules:
  /// 1. Clock Tampering Defense: [currentTime] must not be in the past relative to
  ///    an active override's `createdAt` timestamp.
  /// 2. Duplicate Prevention: Denies request if an active, unexpired override is already in progress.
  /// 3. Duration Bounding: Requested duration is strictly capped at [maxOverrideDurationMinutes] (30 min).
  /// 4. Emergency Bypass: If [isEmergency] is true, allowance limits are bypassed without decrementing
  ///    ordinary daily quotas.
  /// 5. Allowance Cap: Ordinary requests are rejected with [OverrideStatus.exhausted] if [usedOverridesToday] >= [maxDailyOverrides].
  /// 6. Scope Binding: Overrides are tied to the specified [occurrenceId] or active restriction.
  static OverrideDecision evaluateRequest({
    required DateTime currentTime,
    required int usedOverridesToday,
    required OverrideSessionEntity? currentActiveOverride,
    String reason = '',
    Duration requestedDuration = const Duration(
      minutes: maxOverrideDurationMinutes,
    ),
    bool isEmergency = false,
    String? occurrenceId,
    String? taskId,
    String? overrideId,
  }) {
    final currentUtc = currentTime.toUtc();

    // 1. Duration Validation & Clamping
    if (requestedDuration.isNegative || requestedDuration.inSeconds <= 0) {
      return const OverrideDecision.denied(
        status: OverrideStatus.available,
        denialReason:
            'Override duration must be strictly greater than 0 seconds.',
        remainingAllowance: 0,
      );
    }

    final effectiveDuration =
        requestedDuration > const Duration(minutes: maxOverrideDurationMinutes)
        ? const Duration(minutes: maxOverrideDurationMinutes)
        : requestedDuration;

    // 2. Duplicate Prevention & Clock Tampering Defense
    if (currentActiveOverride != null) {
      final overrideCreatedUtc = currentActiveOverride.createdAt.toUtc();

      // Check for clock anomaly (time moved backward behind session start)
      if (currentUtc.isBefore(overrideCreatedUtc)) {
        return OverrideDecision.denied(
          status: OverrideStatus.active,
          denialReason: 'Time anomaly detected: current system time is earlier than active override start time.',
          remainingAllowance: calculateRemainingAllowance(usedOverridesToday),
        );
      }

      // Check if current override is still unexpired
      if (!currentActiveOverride.isExpired(currentUtc)) {
        return OverrideDecision.denied(
          status: OverrideStatus.active,
          denialReason: 'An active override session is already in progress. Wait for it to expire before requesting another.',
          remainingAllowance: calculateRemainingAllowance(usedOverridesToday),
        );
      }
    }

    // 3. Emergency Break-Glass Path
    if (isEmergency) {
      final expiresAt = currentUtc.add(effectiveDuration);
      final session = OverrideSessionEntity(
        id: overrideId ?? 'emergency_${currentUtc.millisecondsSinceEpoch}',
        createdAt: currentUtc,
        expiresAt: expiresAt,
        reason: reason.trim().isNotEmpty
            ? reason.trim()
            : 'Break-Glass Emergency Access',
        isEmergency: true,
        occurrenceId: occurrenceId,
        taskId: taskId,
      );

      return OverrideDecision.granted(
        session: session,
        remainingAllowance: calculateRemainingAllowance(usedOverridesToday),
      );
    }

    // 4. Daily Allowance Quota Check (Ordinary Overrides)
    if (usedOverridesToday >= maxDailyOverrides) {
      return const OverrideDecision.denied(
        status: OverrideStatus.exhausted,
        denialReason: 'Daily override allowance (2 of 2 used) has been exhausted for today.',
        remainingAllowance: 0,
      );
    }

    // 5. Grant Ordinary Override
    final expiresAt = currentUtc.add(effectiveDuration);
    final session = OverrideSessionEntity(
      id: overrideId ?? 'override_${currentUtc.millisecondsSinceEpoch}',
      createdAt: currentUtc,
      expiresAt: expiresAt,
      reason: reason.trim().isNotEmpty
          ? reason.trim()
          : 'Temporary Academic Override',
      isEmergency: false,
      occurrenceId: occurrenceId,
      taskId: taskId,
    );

    final remaining = calculateRemainingAllowance(usedOverridesToday + 1);

    return OverrideDecision.granted(
      session: session,
      remainingAllowance: remaining,
    );
  }

  /// Determines whether an active restriction is currently suspended by an override.
  ///
  /// Returns `true` if:
  /// - [activeOverride] is present, AND
  /// - [activeOverride] has not expired relative to [currentTime], AND
  /// - If [targetOccurrenceId] is provided, matches the override's `occurrenceId` (or is emergency).
  static bool isRestrictionSuspended({
    required OverrideSessionEntity? activeOverride,
    required DateTime currentTime,
    String? targetOccurrenceId,
  }) {
    if (activeOverride == null) return false;
    if (activeOverride.isExpired(currentTime)) return false;

    // Emergency overrides suspend all restrictions unconditionally
    if (activeOverride.isEmergency) return true;

    // Occurrence-scoped check: if specified on both sides, they must match
    if (targetOccurrenceId != null &&
        activeOverride.occurrenceId != null &&
        activeOverride.occurrenceId != targetOccurrenceId) {
      return false;
    }

    return true;
  }

  /// Resolves the current status of the override system for user presentation.
  static OverrideStatus resolveStatus({
    required int usedOverridesToday,
    required OverrideSessionEntity? activeOverride,
    required DateTime currentTime,
  }) {
    if (activeOverride != null && !activeOverride.isExpired(currentTime)) {
      return OverrideStatus.active;
    }
    if (usedOverridesToday >= maxDailyOverrides) {
      return OverrideStatus.exhausted;
    }
    return OverrideStatus.available;
  }
}
