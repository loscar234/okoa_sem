import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/enforcement/domain/entities/override_session_entity.dart';
import 'package:mobile/features/enforcement/domain/entities/override_status.dart';
import 'package:mobile/features/enforcement/domain/services/override_policy_engine.dart';

void main() {
  group('Phase 10 — Task 2: Override Policy Engine Tests', () {
    final baseTime = DateTime.utc(2026, 10, 20, 14, 0);

    test('a) Requesting an override when 0 used grants success and sets a 30-minute expiration', () {
      final decision = OverridePolicyEngine.evaluateRequest(
        currentTime: baseTime,
        usedOverridesToday: 0,
        currentActiveOverride: null,
        reason: 'Need access to calculator reference',
        occurrenceId: 'occ-101',
        taskId: 'task-math-1',
      );

      expect(decision.isAllowed, isTrue);
      expect(decision.status, OverrideStatus.active);
      expect(decision.denialReason, isNull);
      expect(decision.remainingAllowance, 1);

      final session = decision.session;
      expect(session, isNotNull);
      expect(session!.createdAt, baseTime);
      expect(session.expiresAt, baseTime.add(const Duration(minutes: 30)));
      expect(session.reason, 'Need access to calculator reference');
      expect(session.isEmergency, isFalse);
      expect(session.occurrenceId, 'occ-101');
      expect(session.taskId, 'task-math-1');
      expect(session.isExpired(baseTime), isFalse);
      expect(session.remainingDuration(baseTime), const Duration(minutes: 30));
    });

    test('b) Requesting a 3rd override on the same calendar day is denied (allowance exhausted)', () {
      final decision = OverridePolicyEngine.evaluateRequest(
        currentTime: baseTime,
        usedOverridesToday: 2,
        currentActiveOverride: null,
        reason: 'Attempting 3rd override',
      );

      expect(decision.isAllowed, isFalse);
      expect(decision.status, OverrideStatus.exhausted);
      expect(decision.session, isNull);
      expect(
        decision.denialReason,
        contains('Daily override allowance (2 of 2 used) has been exhausted'),
      );
      expect(decision.remainingAllowance, 0);
    });

    test('c) Duplicate active override requests are rejected when an override is already in progress', () {
      final activeSession = OverrideSessionEntity(
        id: 'active-override-1',
        createdAt: baseTime.subtract(const Duration(minutes: 10)),
        expiresAt: baseTime.add(const Duration(minutes: 20)),
        reason: 'First override',
      );

      final decision = OverridePolicyEngine.evaluateRequest(
        currentTime: baseTime,
        usedOverridesToday: 1,
        currentActiveOverride: activeSession,
        reason: 'Second override attempt',
      );

      expect(decision.isAllowed, isFalse);
      expect(decision.status, OverrideStatus.active);
      expect(decision.session, isNull);
      expect(
        decision.denialReason,
        contains('An active override session is already in progress'),
      );
      expect(decision.remainingAllowance, 1);
    });

    test('d) Offline expiry calculation correctly determines whether an override has elapsed based on absolute UTC instants', () {
      final session = OverrideSessionEntity(
        id: 'session-expiry-test',
        createdAt: baseTime,
        expiresAt: baseTime.add(const Duration(minutes: 30)),
        reason: 'Study break',
        occurrenceId: 'occ-study-1',
      );

      // Before expiry: 29 minutes later
      final beforeExpiry = baseTime.add(const Duration(minutes: 29));
      expect(session.isExpired(beforeExpiry), isFalse);
      expect(
        session.remainingDuration(beforeExpiry),
        const Duration(minutes: 1),
      );
      expect(session.remainingSeconds(beforeExpiry), 60);
      expect(
        OverridePolicyEngine.isRestrictionSuspended(
          activeOverride: session,
          currentTime: beforeExpiry,
          targetOccurrenceId: 'occ-study-1',
        ),
        isTrue,
      );

      // Exact expiry: 30 minutes later
      final atExpiry = baseTime.add(const Duration(minutes: 30));
      expect(session.isExpired(atExpiry), isTrue);
      expect(session.remainingDuration(atExpiry), Duration.zero);
      expect(session.remainingSeconds(atExpiry), 0);
      expect(
        OverridePolicyEngine.isRestrictionSuspended(
          activeOverride: session,
          currentTime: atExpiry,
          targetOccurrenceId: 'occ-study-1',
        ),
        isFalse,
      );

      // After expiry: 31 minutes later
      final afterExpiry = baseTime.add(const Duration(minutes: 31));
      expect(session.isExpired(afterExpiry), isTrue);
      expect(session.remainingDuration(afterExpiry), Duration.zero);
      expect(
        OverridePolicyEngine.isRestrictionSuspended(
          activeOverride: session,
          currentTime: afterExpiry,
        ),
        isFalse,
      );
    });

    test('e) Duration clamping enforces strict 30-minute maximum and rejects non-positive durations', () {
      // Requested duration of 50 minutes is capped at 30 minutes
      final cappedDecision = OverridePolicyEngine.evaluateRequest(
        currentTime: baseTime,
        usedOverridesToday: 0,
        currentActiveOverride: null,
        requestedDuration: const Duration(minutes: 50),
      );

      expect(cappedDecision.isAllowed, isTrue);
      expect(
        cappedDecision.session!.expiresAt,
        baseTime.add(const Duration(minutes: 30)),
      );

      // Zero or negative duration is rejected
      final zeroDecision = OverridePolicyEngine.evaluateRequest(
        currentTime: baseTime,
        usedOverridesToday: 0,
        currentActiveOverride: null,
        requestedDuration: Duration.zero,
      );
      expect(zeroDecision.isAllowed, isFalse);
      expect(
        zeroDecision.denialReason,
        contains('must be strictly greater than 0 seconds'),
      );
    });

    test('f) Clock tampering / backward time travel anomaly is detected and rejected', () {
      final activeSession = OverrideSessionEntity(
        id: 'session-tamper-check',
        createdAt: baseTime,
        expiresAt: baseTime.add(const Duration(minutes: 30)),
        reason: 'Legitimate session',
      );

      // System clock rolled backward by 10 minutes (currentTime is before createdAt)
      final manipulatedClock = baseTime.subtract(const Duration(minutes: 10));

      final decision = OverridePolicyEngine.evaluateRequest(
        currentTime: manipulatedClock,
        usedOverridesToday: 1,
        currentActiveOverride: activeSession,
      );

      expect(decision.isAllowed, isFalse);
      expect(decision.status, OverrideStatus.active);
      expect(
        decision.denialReason,
        contains('Time anomaly detected: current system time is earlier'),
      );
    });

    test('g) Break-glass emergency access succeeds even when daily ordinary quota is exhausted', () {
      // Quota is completely exhausted (2 used today)
      final emergencyDecision = OverridePolicyEngine.evaluateRequest(
        currentTime: baseTime,
        usedOverridesToday: 2,
        currentActiveOverride: null,
        isEmergency: true,
        reason: 'Family urgent medical call',
      );

      expect(emergencyDecision.isAllowed, isTrue);
      expect(emergencyDecision.session, isNotNull);
      expect(emergencyDecision.session!.isEmergency, isTrue);
      expect(emergencyDecision.session!.reason, 'Family urgent medical call');
      // Ordinary allowance remaining remains 0
      expect(emergencyDecision.remainingAllowance, 0);

      // Emergency override suspends restrictions across any occurrence
      expect(
        OverridePolicyEngine.isRestrictionSuspended(
          activeOverride: emergencyDecision.session,
          currentTime: baseTime,
          targetOccurrenceId: 'any-occurrence-id',
        ),
        isTrue,
      );
    });

    test('h) Scope binding correctly validates targetOccurrenceId for ordinary overrides', () {
      final scopedSession = OverrideSessionEntity(
        id: 'session-scoped',
        createdAt: baseTime,
        expiresAt: baseTime.add(const Duration(minutes: 30)),
        reason: 'Chemistry lab exception',
        occurrenceId: 'occ-chem-1',
        isEmergency: false,
      );

      // Matches occurrence -> suspended
      expect(
        OverridePolicyEngine.isRestrictionSuspended(
          activeOverride: scopedSession,
          currentTime: baseTime,
          targetOccurrenceId: 'occ-chem-1',
        ),
        isTrue,
      );

      // Mismatches occurrence -> not suspended
      expect(
        OverridePolicyEngine.isRestrictionSuspended(
          activeOverride: scopedSession,
          currentTime: baseTime,
          targetOccurrenceId: 'occ-physics-2',
        ),
        isFalse,
      );

      // When targetOccurrenceId is omitted -> general match allowed
      expect(
        OverridePolicyEngine.isRestrictionSuspended(
          activeOverride: scopedSession,
          currentTime: baseTime,
        ),
        isTrue,
      );
    });

    test(
      'i) Calendar day key formatting and status resolution work accurately',
      () {
        final key1 = OverridePolicyEngine.formatCalendarDayKey(
          DateTime(2026, 10, 20),
        );
        expect(key1, '2026-10-20');

        final key2 = OverridePolicyEngine.formatCalendarDayKey(
          DateTime(2026, 1, 5),
        );
        expect(key2, '2026-01-05');

        // Status resolution
        expect(
          OverridePolicyEngine.resolveStatus(
            usedOverridesToday: 0,
            activeOverride: null,
            currentTime: baseTime,
          ),
          OverrideStatus.available,
        );

        expect(
          OverridePolicyEngine.resolveStatus(
            usedOverridesToday: 2,
            activeOverride: null,
            currentTime: baseTime,
          ),
          OverrideStatus.exhausted,
        );

        final activeSession = OverrideSessionEntity(
          id: 'test-session',
          createdAt: baseTime,
          expiresAt: baseTime.add(const Duration(minutes: 30)),
          reason: 'Test',
        );

        expect(
          OverridePolicyEngine.resolveStatus(
            usedOverridesToday: 0,
            activeOverride: activeSession,
            currentTime: baseTime,
          ),
          OverrideStatus.active,
        );
      },
    );
  });
}
