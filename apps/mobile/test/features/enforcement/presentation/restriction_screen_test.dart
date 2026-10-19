import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/providers/time_providers.dart';
import 'package:mobile/core/utilities/time_service.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';
import 'package:mobile/features/enforcement/domain/repositories/override_repository.dart';
import 'package:mobile/features/enforcement/presentation/screens/restriction_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockOverrideRepository extends Mock implements OverrideRepository {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

class MockEnforcementPlatformService extends Mock
    implements EnforcementPlatformService {}

class MockTimeService extends Mock implements TimeService {}

void main() {
  group('RestrictionScreen Widget Tests', () {
    late MockOverrideRepository mockOverrideRepo;
    late MockPreferencesRepository mockPrefs;
    late MockEnforcementPlatformService mockPlatformService;
    late MockTimeService mockTimeService;

    setUp(() {
      mockOverrideRepo = MockOverrideRepository();
      mockPrefs = MockPreferencesRepository();
      mockPlatformService = MockEnforcementPlatformService();
      mockTimeService = MockTimeService();

      when(() => mockTimeService.now())
          .thenReturn(DateTime(2026, 10, 19, 14, 0));
      when(
        () => mockOverrideRepo.getActiveOverride(
          currentTime: any(named: 'currentTime'),
        ),
      ).thenAnswer((_) async => null);
      when(() => mockOverrideRepo.getOverridesForDay(any()))
          .thenAnswer((_) async => []);
      when(() => mockPrefs.getString(any())).thenAnswer((_) async => null);
      when(() => mockPrefs.setString(any(), any()))
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isEnforcementActive())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.isAccessibilityServiceActive())
          .thenAnswer((_) async => true);
      when(() => mockPlatformService.appBlockedStream)
          .thenAnswer((_) => const Stream.empty());
    });

    Widget createTestWidget({
      required String blockedPackage,
      String? activeTaskTitle,
    }) {
      return ProviderScope(
        overrides: [
          overrideRepositoryProvider.overrideWithValue(mockOverrideRepo),
          preferencesRepositoryProvider.overrideWithValue(mockPrefs),
          enforcementPlatformServiceProvider.overrideWithValue(
            mockPlatformService,
          ),
          timeServiceProvider.overrideWithValue(mockTimeService),
        ],
        child: MaterialApp(
          home: RestrictionScreen(
            blockedPackage: blockedPackage,
            activeTaskTitle: activeTaskTitle,
          ),
        ),
      );
    }

    testWidgets(
      'renders restriction warning, package name, active task context, and action buttons',
      (tester) async {
        await tester.pumpWidget(
          createTestWidget(
            blockedPackage: 'com.instagram.android',
            activeTaskTitle: 'Deep Study Phase',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Application Restricted'), findsOneWidget);
        expect(
          find.byKey(const Key('restricted_package_name_text')),
          findsOneWidget,
        );
        expect(find.text('com.instagram.android'), findsOneWidget);

        expect(
          find.byKey(const Key('restricted_task_context_text')),
          findsOneWidget,
        );
        expect(
          find.text('Restricted during active session: Deep Study Phase'),
          findsOneWidget,
        );

        expect(
          find.byKey(const Key('restriction_return_home_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('restriction_view_agenda_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders fallback message when no active task title is passed',
      (tester) async {
        await tester.pumpWidget(createTestWidget(blockedPackage: 'com.tiktok'));
        await tester.pumpAndSettle();

        expect(find.text('com.tiktok'), findsOneWidget);
        expect(
          find.text(
            'Restricted during active session: Scheduled Focus Session',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
