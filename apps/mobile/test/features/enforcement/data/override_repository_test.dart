import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/features/enforcement/data/repositories/local_override_repository_impl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late LocalOverrideRepositoryImpl repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = LocalOverrideRepositoryImpl(database);
  });

  tearDown(() async {
    await database.close();
  });

  group(
    'LocalOverrideRepositoryImpl - Daily Allowance & Quota Enforcement',
    () {
      test(
        'enforces max 2 overrides per local day; 3rd attempt is rejected',
        () async {
          final baseTime = DateTime.utc(2026, 10, 20, 10, 0);
          const dayKey = '2026-10-20';

          // 1. First override
          final firstOverride = await repository.createOverride(
            id: 'override-1',
            localDayKey: dayKey,
            reason: 'Reason 1',
            duration: const Duration(minutes: 30),
            currentTime: baseTime,
          );
          expect(firstOverride.id, equals('override-1'));

          // 2. Advance time past first expiration and create second override
          final time2 = baseTime.add(const Duration(minutes: 31));
          final secondOverride = await repository.createOverride(
            id: 'override-2',
            localDayKey: dayKey,
            reason: 'Reason 2',
            duration: const Duration(minutes: 30),
            currentTime: time2,
          );
          expect(secondOverride.id, equals('override-2'));

          // 3. Advance time past second expiration and attempt 3rd override on same day
          final time3 = time2.add(const Duration(minutes: 31));
          expect(
            () => repository.createOverride(
              id: 'override-3',
              localDayKey: dayKey,
              reason: 'Reason 3',
              duration: const Duration(minutes: 30),
              currentTime: time3,
            ),
            throwsA(
              isA<ValidationFailure>().having(
                (f) => f.message,
                'message',
                contains('Daily override allowance exhausted (max 2 per day).'),
              ),
            ),
          );

          // Verify records for day
          final dayRecords = await repository.getOverridesForDay(dayKey);
          expect(dayRecords.length, equals(2));
        },
      );

      test('daily allowance is partitioned per local day key', () async {
        const day1 = '2026-10-20';
        const day2 = '2026-10-21';
        final time1 = DateTime.utc(2026, 10, 20, 10, 0);
        final time2 = DateTime.utc(2026, 10, 20, 11, 0);
        final time3 = DateTime.utc(2026, 10, 21, 8, 0);

        // 2 on Day 1
        await repository.createOverride(
          id: 'day1-ov1',
          localDayKey: day1,
          reason: 'Day 1 Ov 1',
          duration: const Duration(minutes: 15),
          currentTime: time1,
        );

        await repository.createOverride(
          id: 'day1-ov2',
          localDayKey: day1,
          reason: 'Day 1 Ov 2',
          duration: const Duration(minutes: 15),
          currentTime: time2,
        );

        // Day 1 now exhausted
        expect(
          () => repository.createOverride(
            id: 'day1-ov3',
            localDayKey: day1,
            reason: 'Day 1 Ov 3',
            duration: const Duration(minutes: 15),
            currentTime: time2.add(const Duration(minutes: 30)),
          ),
          throwsA(isA<ValidationFailure>()),
        );

        // Day 2 accepts up to 2
        final day2Ov1 = await repository.createOverride(
          id: 'day2-ov1',
          localDayKey: day2,
          reason: 'Day 2 Ov 1',
          duration: const Duration(minutes: 15),
          currentTime: time3,
        );
        expect(day2Ov1.id, equals('day2-ov1'));
      });
    },
  );

  group(
    'LocalOverrideRepositoryImpl - Consumed on Acceptance & Cancellation',
    () {
      test('cancelling an override marks it cancelled but does NOT restore the daily slot', () async {
        final baseTime = DateTime.utc(2026, 10, 20, 9, 0);
        const dayKey = '2026-10-20';

        // 1. Create and cancel first override
        await repository.createOverride(
          id: 'ov-cancelled-1',
          localDayKey: dayKey,
          reason: 'Cancel me',
          duration: const Duration(minutes: 30),
          currentTime: baseTime,
        );
        await repository.cancelOverride('ov-cancelled-1');

        // Check DB row status
        final records = await repository.getOverridesForDay(dayKey);
        expect(records.length, equals(1));

        // 2. Create second override
        final time2 = baseTime.add(const Duration(minutes: 5));
        await repository.createOverride(
          id: 'ov-2',
          localDayKey: dayKey,
          reason: 'Second override',
          duration: const Duration(minutes: 15),
          currentTime: time2,
        );

        // 3. Third attempt must be rejected even though first was cancelled
        final time3 = time2.add(const Duration(minutes: 20));
        expect(
          () => repository.createOverride(
            id: 'ov-3',
            localDayKey: dayKey,
            reason: 'Third override attempt',
            duration: const Duration(minutes: 15),
            currentTime: time3,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (f) => f.message,
              'message',
              contains('Daily override allowance exhausted (max 2 per day).'),
            ),
          ),
        );
      });
    },
  );

  group('LocalOverrideRepositoryImpl - Single Active Session Rule', () {
    test('rejects creating new override when another is currently active and unexpired', () async {
      final now = DateTime.utc(2026, 10, 20, 14, 0);
      const dayKey = '2026-10-20';

      await repository.createOverride(
        id: 'active-1',
        localDayKey: dayKey,
        reason: 'Studying',
        duration: const Duration(minutes: 30),
        currentTime: now,
      );

      // 10 minutes later (still 20 minutes left)
      final later = now.add(const Duration(minutes: 10));
      expect(
        () => repository.createOverride(
          id: 'active-2',
          localDayKey: dayKey,
          reason: 'Simultaneous attempt',
          duration: const Duration(minutes: 20),
          currentTime: later,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.message,
            'message',
            contains('An active override session is already in progress.'),
          ),
        ),
      );
    });
  });

  group('LocalOverrideRepositoryImpl - Emergency Overrides', () {
    test('emergency override bypasses daily allowance but respects active session constraint', () async {
      final now = DateTime.utc(2026, 10, 20, 16, 0);
      const dayKey = '2026-10-20';

      // Exhaust regular daily allowance
      await repository.createOverride(
        id: 'reg-1',
        localDayKey: dayKey,
        reason: 'Reg 1',
        duration: const Duration(minutes: 10),
        currentTime: now,
      );

      final t2 = now.add(const Duration(minutes: 15));
      await repository.createOverride(
        id: 'reg-2',
        localDayKey: dayKey,
        reason: 'Reg 2',
        duration: const Duration(minutes: 10),
        currentTime: t2,
      );

      // Now create emergency override after reg-2 expired
      final t3 = t2.add(const Duration(minutes: 15));
      final emergency = await repository.createOverride(
        id: 'emerg-1',
        localDayKey: dayKey,
        reason: 'Medical call',
        isEmergency: true,
        duration: const Duration(minutes: 15),
        currentTime: t3,
      );
      expect(emergency.id, equals('emerg-1'));
      expect(emergency.isEmergency, isTrue);

      // Emergency does not count against non-emergency quota, but while active, another attempt is blocked
      expect(
        () => repository.createOverride(
          id: 'emerg-2',
          localDayKey: dayKey,
          reason: 'Second emergency',
          isEmergency: true,
          duration: const Duration(minutes: 20),
          currentTime: t3.add(const Duration(minutes: 5)),
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.message,
            'message',
            contains('An active override session is already in progress.'),
          ),
        ),
      );
    });
  });

  group('LocalOverrideRepositoryImpl - Active Override & Automatic Expiration', () {
    test(
      'getActiveOverride returns current active override and null when expired',
      () async {
        final now = DateTime.utc(2026, 10, 20, 12, 0);
        const dayKey = '2026-10-20';

        expect(await repository.getActiveOverride(currentTime: now), isNull);

        await repository.createOverride(
          id: 'active-ov',
          localDayKey: dayKey,
          reason: 'Active test',
          duration: const Duration(minutes: 20),
          currentTime: now,
        );

        // Within expiration window
        final active = await repository.getActiveOverride(
          currentTime: now.add(const Duration(minutes: 10)),
        );
        expect(active, isNotNull);
        expect(active!.id, equals('active-ov'));

        // Exactly at or past expiration window
        final expired = await repository.getActiveOverride(
          currentTime: now.add(const Duration(minutes: 20, seconds: 1)),
        );
        expect(expired, isNull);

        // Calling again confirms DB status was transitioned to expired
        expect(
          await repository.getActiveOverride(
            currentTime: now.add(const Duration(minutes: 25)),
          ),
          isNull,
        );
      },
    );

    test(
      'expireOverride explicitly transitions an active override to expired',
      () async {
        final now = DateTime.utc(2026, 10, 20, 15, 0);
        const dayKey = '2026-10-20';

        await repository.createOverride(
          id: 'ov-to-expire',
          localDayKey: dayKey,
          reason: 'To be expired',
          duration: const Duration(minutes: 30),
          currentTime: now,
        );

        // Verify active
        expect(await repository.getActiveOverride(currentTime: now), isNotNull);

        // Explicitly expire
        await repository.expireOverride('ov-to-expire');

        // Verify no longer active
        expect(await repository.getActiveOverride(currentTime: now), isNull);
      },
    );
  });

  group(
    'LocalOverrideRepositoryImpl - Persistence Across Simulated Restarts',
    () {
      test(
        'allowance and state survive re-instantiating repository instance',
        () async {
          final now = DateTime.utc(2026, 10, 20, 8, 0);
          const dayKey = '2026-10-20';

          // Create one override using repository instance 1
          await repository.createOverride(
            id: 'restart-ov-1',
            localDayKey: dayKey,
            reason: 'Before restart',
            duration: const Duration(minutes: 15),
            currentTime: now,
          );

          // Simulate app restart by instantiating new repository instance over same DB
          final restartedRepo = LocalOverrideRepositoryImpl(database);

          // Active override is still retrieved
          final active = await restartedRepo.getActiveOverride(
            currentTime: now.add(const Duration(minutes: 5)),
          );
          expect(active, isNotNull);
          expect(active!.id, equals('restart-ov-1'));

          // Daily allowance counts the prior session
          final dayRecords = await restartedRepo.getOverridesForDay(dayKey);
          expect(dayRecords.length, equals(1));

          // Can create exactly 1 more before hitting quota
          final t2 = now.add(const Duration(minutes: 20));
          await restartedRepo.createOverride(
            id: 'restart-ov-2',
            localDayKey: dayKey,
            reason: 'After restart',
            duration: const Duration(minutes: 15),
            currentTime: t2,
          );

          // 3rd attempt is rejected on restartedRepo
          final t3 = t2.add(const Duration(minutes: 20));
          expect(
            () => restartedRepo.createOverride(
              id: 'restart-ov-3',
              localDayKey: dayKey,
              reason: 'Quota exceeded after restart',
              duration: const Duration(minutes: 15),
              currentTime: t3,
            ),
            throwsA(isA<ValidationFailure>()),
          );
        },
      );
    },
  );
}
