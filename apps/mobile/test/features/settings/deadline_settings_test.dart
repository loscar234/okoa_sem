import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/planning/domain/entities/planning_deadline_config.dart';
import 'package:mobile/features/settings/presentation/controllers/deadline_settings_controller.dart';
import 'package:mobile/features/settings/presentation/deadline_settings_section.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlanningDeadlineConfig Entity Tests', () {
    test('serializes and deserializes time and timezone policy correctly', () {
      const config = PlanningDeadlineConfig(
        time: TimeOfDay(hour: 22, minute: 30),
        timezonePolicy: 'Africa/Nairobi',
      );

      final map = config.toMap();
      expect(map['hour'], equals(22));
      expect(map['minute'], equals(30));
      expect(map['timezonePolicy'], equals('Africa/Nairobi'));

      final restored = PlanningDeadlineConfig.fromMap(map);
      expect(restored.time.hour, equals(22));
      expect(restored.time.minute, equals(30));
      expect(restored.timezonePolicy, equals('Africa/Nairobi'));
      expect(restored, equals(config));
    });

    test('copyWith updates specified fields only', () {
      const original = PlanningDeadlineConfig(
        time: TimeOfDay(hour: 20, minute: 0),
        timezonePolicy: 'UTC',
      );

      final updatedTime = original.copyWith(
        time: const TimeOfDay(hour: 21, minute: 15),
      );
      expect(updatedTime.time.hour, equals(21));
      expect(updatedTime.time.minute, equals(15));
      expect(updatedTime.timezonePolicy, equals('UTC'));

      final updatedTz = original.copyWith(timezonePolicy: 'EAT');
      expect(updatedTz.time.hour, equals(20));
      expect(updatedTz.timezonePolicy, equals('EAT'));
    });

    test('equality and hash code check hour, minute, and timezone', () {
      const a = PlanningDeadlineConfig(
        time: TimeOfDay(hour: 21, minute: 0),
        timezonePolicy: 'UTC',
      );
      const b = PlanningDeadlineConfig(
        time: TimeOfDay(hour: 21, minute: 0),
        timezonePolicy: 'UTC',
      );
      const c = PlanningDeadlineConfig(
        time: TimeOfDay(hour: 22, minute: 0),
        timezonePolicy: 'UTC',
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });

  group('PreferencesRepository Deadline Persistence Tests', () {
    late AppDatabase db;
    late PreferencesRepository repository;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repository = PreferencesRepositoryImpl(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('returns null when deadline has not been configured', () async {
      final saved = await repository.getDailyPlanningDeadline();
      expect(saved, isNull);
    });

    test('saves and restores PlanningDeadlineConfig as JSON string', () async {
      const config = PlanningDeadlineConfig(
        time: TimeOfDay(hour: 21, minute: 45),
        timezonePolicy: 'Africa/Nairobi',
      );

      await repository.setDailyPlanningDeadline(config);

      final loaded = await repository.getDailyPlanningDeadline();
      expect(loaded, isNotNull);
      expect(loaded!.time.hour, equals(21));
      expect(loaded.time.minute, equals(45));
      expect(loaded.timezonePolicy, equals('Africa/Nairobi'));
    });

    test(
      'safely falls back to null on corrupt or invalid JSON in SQLite',
      () async {
        await repository.setString(
          PreferencesRepository.dailyPlanningDeadlineKey,
          '{corrupt-invalid-json',
        );

        final loaded = await repository.getDailyPlanningDeadline();
        expect(loaded, isNull);
      },
    );
  });

  group('DeadlineSettingsController & Section Widget Tests', () {
    late AppDatabase db;
    late PreferencesRepository repository;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repository = PreferencesRepositoryImpl(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('controller enforces fixed 07:00 threshold', () async {
      final container = ProviderContainer(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final initial = await container.read(
        deadlineSettingsControllerProvider.future,
      );
      expect(initial, isNotNull);
      expect(initial!.time.hour, equals(7));
      expect(initial.time.minute, equals(0));
    });

    testWidgets(
      'DeadlineSettingsSection renders fixed 7:00 AM non-editable deadline',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            preferencesRepositoryProvider.overrideWithValue(repository),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(body: DeadlineSettingsSection()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('deadline_settings_card')), findsOneWidget);
        expect(find.byKey(const Key('deadline_time_text')), findsOneWidget);
        expect(find.text('07:00 AM (Fixed)'), findsOneWidget);
        expect(find.byKey(const Key('change_deadline_button')), findsNothing);
      },
    );
  });
}
