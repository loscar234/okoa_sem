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
import 'package:mobile/shared/widgets/spatial_theme_gradient_slider.dart';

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

    test('previewAccentColor updates in-memory state immediately without writing to SQLite until updateAccentColor', () async {
      final container = createContainer();
      await container.read(themeControllerProvider.future);

      const previewColor = Color(0xFF00FFFF);
      container
          .read(themeControllerProvider.notifier)
          .previewAccentColor(previewColor);

      expect(
        container.read(themeControllerProvider).value,
        equals(previewColor),
      );
      // No SQLite write happened during continuous drag preview
      expect(
        await preferencesRepository.getString(ThemeController.accentColorKey),
        isNull,
      );

      // Final commit persists once to SQLite
      await container
          .read(themeControllerProvider.notifier)
          .updateAccentColor(previewColor);
      expect(
        await preferencesRepository.getString(ThemeController.accentColorKey),
        equals('#00FFFF'),
      );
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
      'renders Spatial Theme Color card, glowing indicator, and gradient slider without legacy swatches',
      (tester) async {
        final container = createContainer();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: Consumer(
              builder: (context, ref, _) {
                final accent =
                    ref.watch(themeControllerProvider).value ??
                    AppColors.accent;
                return MaterialApp(
                  theme: AppTheme.darkTheme(accent),
                  home: const Scaffold(body: AppearanceSettingsSection()),
                );
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Check updated card title and subtitle
        expect(find.text('Spatial Theme Color'), findsOneWidget);
        expect(
          find.text('Drag the slider to customize your glowing accent color.'),
          findsOneWidget,
        );
        expect(find.byType(SpatialThemeGradientSlider), findsOneWidget);

        // Confirm legacy discrete swatch controls are removed
        expect(find.byKey(const Key('accent_color_blue')), findsNothing);
        expect(find.byKey(const Key('accent_color_pink')), findsNothing);

        // Verify glowing indicator matches initial provider color
        final indicatorFinder = find.byKey(
          const Key('selected_accent_color_indicator'),
        );
        expect(indicatorFinder, findsOneWidget);
        var indicatorDecoration =
            tester.widget<Container>(indicatorFinder).decoration
                as BoxDecoration;
        expect(indicatorDecoration.color, equals(AppColors.accent));

        // Tap center of gradient track -> Cyan (#00FFFF)
        final sliderArea = find.byKey(
          const Key('spatial_theme_slider_gesture_area'),
        );
        await tester.tapAt(tester.getRect(sliderArea).center);
        await tester.pumpAndSettle();

        // Provider state, glowing indicator, Material theme primary, and SQLite all updated
        const expectedCyan = Color(0xFF00FFFF);
        expect(
          container.read(themeControllerProvider).value,
          equals(expectedCyan),
        );

        indicatorDecoration =
            tester.widget<Container>(indicatorFinder).decoration
                as BoxDecoration;
        expect(indicatorDecoration.color, equals(expectedCyan));

        final sectionContext = tester.element(
          find.byType(AppearanceSettingsSection),
        );
        expect(
          Theme.of(sectionContext).colorScheme.primary,
          equals(expectedCyan),
        );

        final savedInDb = await preferencesRepository.getString(
          ThemeController.accentColorKey,
        );
        expect(savedInDb, equals('#00FFFF'));
      },
    );

    testWidgets(
      'continuous drag updates provider theme in-memory live and persists final color once on release',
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

        final sliderRect = tester.getRect(
          find.byKey(const Key('spatial_theme_slider_gesture_area')),
        );
        final gesture = await tester.startGesture(
          Offset(sliderRect.left + 13, sliderRect.center.dy),
        );
        await tester.pump();
        await gesture.moveTo(sliderRect.center);
        await tester.pump();

        // Provider updates mid-drag without hitting SQLite yet
        expect(
          container.read(themeControllerProvider).value,
          equals(const Color(0xFF00FFFF)),
        );
        expect(
          await preferencesRepository.getString(ThemeController.accentColorKey),
          isNull,
        );

        // Move slightly further right and release
        await gesture.moveBy(const Offset(45, 0));
        await tester.pump();
        final expectedFinal = container.read(themeControllerProvider).value!;
        await gesture.up();
        await tester.pumpAndSettle();

        // Persisted settled color in SQLite matches final provider color
        expect(
          await preferencesRepository.getString(ThemeController.accentColorKey),
          equals(ThemeController.colorToHex(expectedFinal)),
        );
      },
    );
  });
}
