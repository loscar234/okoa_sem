import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/database/app_database.dart';
import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/settings/presentation/appearance_settings_section.dart';
import 'package:mobile/shared/theme/app_colors.dart';
import 'package:mobile/shared/theme/app_theme.dart';
import 'package:mobile/shared/theme/theme_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase testDb;
  late PreferencesRepository preferencesRepository;

  setUp(() {
    testDb = AppDatabase(NativeDatabase.memory());
    preferencesRepository = PreferencesRepositoryImpl(testDb);
  });

  tearDown(() async {
    await testDb.close();
  });

  ProviderContainer createContainer({PreferencesRepository? repository}) {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(testDb),
        preferencesRepositoryProvider.overrideWithValue(
          repository ?? preferencesRepository,
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  group('PreferencesRepository Drift Tests', () {
    test('getString returns null when key does not exist', () async {
      final value = await preferencesRepository.getString('non_existent');
      expect(value, isNull);
    });

    test(
      'setString persists and updates values correctly in Drift SQLite',
      () async {
        await preferencesRepository.setString('test_key', '#123456');
        expect(
          await preferencesRepository.getString('test_key'),
          equals('#123456'),
        );

        // Update same key
        await preferencesRepository.setString('test_key', '#654321');
        expect(
          await preferencesRepository.getString('test_key'),
          equals('#654321'),
        );
      },
    );

    test(
      'remove deletes specific key and clear removes all preferences',
      () async {
        await preferencesRepository.setString('k1', 'v1');
        await preferencesRepository.setString('k2', 'v2');

        await preferencesRepository.remove('k1');
        expect(await preferencesRepository.getString('k1'), isNull);
        expect(await preferencesRepository.getString('k2'), equals('v2'));

        await preferencesRepository.clear();
        expect(await preferencesRepository.getString('k2'), isNull);
      },
    );

    test(
      'hasCompletedOnboarding defaults to false on uninitialized database',
      () async {
        expect(await preferencesRepository.hasCompletedOnboarding(), isFalse);
      },
    );

    test(
      'setOnboardingCompleted persists true and false correctly in SQLite',
      () async {
        await preferencesRepository.setOnboardingCompleted(true);
        expect(await preferencesRepository.hasCompletedOnboarding(), isTrue);

        await preferencesRepository.setOnboardingCompleted(false);
        expect(await preferencesRepository.hasCompletedOnboarding(), isFalse);
      },
    );
  });

  group('ThemeController Hex Helper Tests', () {
    test('parseHexColor parses 6-digit, 8-digit, 0x and raw hex strings', () {
      expect(
        ThemeController.parseHexColor('#F472B6'),
        equals(const Color(0xFFF472B6)),
      );
      expect(
        ThemeController.parseHexColor('F472B6'),
        equals(const Color(0xFFF472B6)),
      );
      expect(
        ThemeController.parseHexColor('#FFF472B6'),
        equals(const Color(0xFFF472B6)),
      );
      expect(
        ThemeController.parseHexColor('0xFFF472B6'),
        equals(const Color(0xFFF472B6)),
      );
      expect(
        ThemeController.parseHexColor('#3B82F6'),
        equals(const Color(0xFF3B82F6)),
      );
    });

    test('parseHexColor returns null for invalid formats', () {
      expect(ThemeController.parseHexColor(null), isNull);
      expect(ThemeController.parseHexColor(''), isNull);
      expect(ThemeController.parseHexColor('   '), isNull);
      expect(ThemeController.parseHexColor('invalid'), isNull);
      expect(ThemeController.parseHexColor('#123'), isNull);
      expect(ThemeController.parseHexColor('#12345'), isNull);
      expect(ThemeController.parseHexColor('#123456789'), isNull);
      expect(ThemeController.parseHexColor('#ZZZZZZ'), isNull);
    });

    test('colorToHex serializes opaque and transparent colors accurately', () {
      expect(
        ThemeController.colorToHex(const Color(0xFFF472B6)),
        equals('#F472B6'),
      );
      expect(
        ThemeController.colorToHex(const Color(0xFF3B82F6)),
        equals('#3B82F6'),
      );
      expect(
        ThemeController.colorToHex(const Color(0x80F472B6)),
        equals('#80F472B6'),
      );
    });
  });

  group('ThemeController State Management Tests', () {
    test(
      'defaults to AppColors.accent (Neon Pink) when database is empty',
      () async {
        final container = createContainer();

        final initialColor = await container.read(
          themeControllerProvider.future,
        );
        expect(initialColor, equals(AppColors.accent));
        expect(
          container.read(themeControllerProvider).value,
          equals(AppColors.accent),
        );
      },
    );

    test(
      'updating accent color updates state and persists hex to Drift SQLite',
      () async {
        final container = createContainer();
        await container.read(themeControllerProvider.future);

        const newColor = Color(0xFF3B82F6); // Blue
        await container
            .read(themeControllerProvider.notifier)
            .updateAccentColor(newColor);

        expect(container.read(themeControllerProvider).value, equals(newColor));

        // Verify persistence in SQLite
        final persistedHex = await preferencesRepository.getString(
          ThemeController.accentColorKey,
        );
        expect(persistedHex, equals('#3B82F6'));

        // Verify a fresh container reading the database initializes with the new color
        final secondContainer = createContainer();
        final reloadedColor = await secondContainer.read(
          themeControllerProvider.future,
        );
        expect(reloadedColor, equals(newColor));
      },
    );

    test(
      'safely falls back to AppColors.accent if SQLite has an invalid value',
      () async {
        // Pre-seed database with an invalid hex string
        await testDb
            .into(testDb.appPreferences)
            .insert(
              AppPreferencesCompanion.insert(
                key: ThemeController.accentColorKey,
                value: 'CORRUPTED_HEX_STRING',
              ),
            );

        final container = createContainer();
        final color = await container.read(themeControllerProvider.future);

        expect(color, equals(AppColors.accent));
        expect(
          container.read(themeControllerProvider).value,
          equals(AppColors.accent),
        );
      },
    );

    test('safely falls back to AppColors.accent if SQLite has empty string or unsupported length', () async {
      await testDb
          .into(testDb.appPreferences)
          .insert(
            AppPreferencesCompanion.insert(
              key: ThemeController.accentColorKey,
              value: '#123',
            ),
          );

      final container = createContainer();
      final color = await container.read(themeControllerProvider.future);

      expect(color, equals(AppColors.accent));
    });
  });

  group('AppTheme Dynamic Theming Tests', () {
    test('darkTheme incorporates dynamic accentColor while locking backgrounds & text', () {
      const customAccent = Color(0xFF00E5FF); // Cyber Teal
      final theme = AppTheme.darkTheme(customAccent);

      // Accent color derivations
      expect(theme.colorScheme.primary, equals(customAccent));
      expect(
        theme.elevatedButtonTheme.style?.backgroundColor?.resolve({}),
        equals(customAccent),
      );
      expect(
        theme.floatingActionButtonTheme.backgroundColor,
        equals(customAccent),
      );

      // Strict locked Spatial Dark design tokens
      expect(theme.scaffoldBackgroundColor, equals(AppColors.background));
      expect(theme.colorScheme.surface, equals(AppColors.surface));
      expect(theme.colorScheme.onSurface, equals(AppColors.textPrimary));
      expect(theme.colorScheme.error, equals(AppColors.error));
      expect(theme.cardTheme.color, equals(AppColors.surfaceElevated));
    });

    test(
      'darkTheme defaults to AppColors.accent when no parameter is passed',
      () {
        final theme = AppTheme.darkTheme();
        expect(theme.colorScheme.primary, equals(AppColors.accent));
      },
    );
  });

  group('AppearanceSettingsSection Widget Tests', () {
    testWidgets(
      'renders all curated color options and shows checkmark on current accent',
      (tester) async {
        final container = createContainer();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme(AppColors.accent),
              home: const Scaffold(body: AppearanceSettingsSection()),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Check section title and description
        expect(find.text('Appearance & Accent'), findsOneWidget);
        expect(
          find.text('Personalize your academic focus environment'),
          findsOneWidget,
        );

        // Verify all 8 colors exist in the widget tree
        for (final option in curatedAccentColors) {
          final key = Key('accent_color_${option.name.toLowerCase()}');
          expect(find.byKey(key), findsOneWidget);
        }

        // Check that pink has the checkmark initially
        expect(find.byIcon(Icons.check), findsOneWidget);

        // Tap on Blue color option
        const blueKey = Key('accent_color_blue');
        await tester.tap(find.byKey(blueKey));
        await tester.pumpAndSettle();

        // Verify state was updated to blue
        expect(
          container.read(themeControllerProvider).value,
          equals(const Color(0xFF3B82F6)),
        );

        // Check persistence
        final savedInDb = await preferencesRepository.getString(
          ThemeController.accentColorKey,
        );
        expect(savedInDb, equals('#3B82F6'));

        // Check that checkmark is still present (now on Blue)
        expect(find.byIcon(Icons.check), findsOneWidget);
      },
    );
  });
}
