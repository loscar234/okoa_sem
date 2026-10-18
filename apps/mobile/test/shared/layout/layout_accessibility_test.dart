import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/shared/layout/keyboard_dismiss_wrapper.dart';
import 'package:mobile/shared/layout/responsive_layout.dart';
import 'package:mobile/shared/theme/app_colors.dart';
import 'package:mobile/shared/theme/app_theme.dart';
import 'package:mobile/shared/widgets/app_button.dart';
import 'package:mobile/shared/widgets/app_card.dart';
import 'package:mobile/shared/widgets/app_text_field.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('KeyboardDismissWrapper Widget Tests', () {
    testWidgets(
      'a) KeyboardDismissWrapper removes focus when tapped outside input',
      (tester) async {
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme(),
            home: Scaffold(
              body: KeyboardDismissWrapper(
                child: SizedBox.expand(
                  child: Column(
                    children: [
                      TextField(
                        focusNode: focusNode,
                        key: const Key('test_input_field'),
                      ),
                      const SizedBox(height: 100),
                      const Text('Outside Area', key: Key('outside_area')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        // Focus the text field
        focusNode.requestFocus();
        await tester.pump();
        expect(focusNode.hasFocus, isTrue);

        // Tap outside the text field
        await tester.tap(find.byKey(const Key('outside_area')));
        await tester.pump();

        // Verify that focus was successfully removed
        expect(focusNode.hasFocus, isFalse);
      },
    );
  });

  group('ResponsiveLayout Widget Tests', () {
    testWidgets(
      'b) ResponsiveLayout correctly applies a MaxWidth constraint and SafeArea',
      (tester) async {
        // Simulate a wide tablet/desktop screen (1200 x 800)
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme(),
            home: const Scaffold(
              body: ResponsiveLayout(
                maxWidth: 600.0,
                child: SizedBox(
                  key: Key('responsive_content'),
                  height: 200,
                  child: Text('Constrained Content'),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Verify SafeArea is included in the tree
        expect(find.byType(SafeArea), findsOneWidget);

        // Verify content is constrained to <= 600 width
        final contentSize = tester.getSize(
          find.byKey(const Key('responsive_content')),
        );
        expect(contentSize.width, lessThanOrEqualTo(600.0));

        // Verify ConstrainedBox enforces the 600 maxWidth
        final constrainedBox = tester.widget<ConstrainedBox>(
          find
              .ancestor(
                of: find.byKey(const Key('responsive_content')),
                matching: find.byType(ConstrainedBox),
              )
              .first,
        );
        expect(constrainedBox.constraints.maxWidth, equals(600.0));
      },
    );

    testWidgets('ResponsiveLayout defaults to 600px max width when omitted', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: const Scaffold(
            body: ResponsiveLayout(
              child: SizedBox(
                key: Key('default_responsive_content'),
                height: 100,
                child: Text('Default Width Content'),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final constrainedBox = tester.widget<ConstrainedBox>(
        find
            .ancestor(
              of: find.byKey(const Key('default_responsive_content')),
              matching: find.byType(ConstrainedBox),
            )
            .first,
      );
      expect(constrainedBox.constraints.maxWidth, equals(600.0));
      expect(ResponsiveLayout.defaultMaxWidth, equals(600.0));
    });
  });

  group('Accessibility & Text Scaling Tests', () {
    testWidgets(
      'c) Text scaling with high textScaler does not cause layout overflow exceptions on AppCard or AppButton',
      (tester) async {
        // Simulate extreme accessibility text scaling (3.0x magnification)
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme(),
            home: MediaQuery(
              data: const MediaQueryData(
                textScaler: TextScaler.linear(3.0),
                size: Size(360, 800),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        // Test scalable AppButton
                        AppButton.primary(
                          key: const Key('scaled_button'),
                          label: 'Accessible Long Action Button With Scaled Typography',
                          onPressed: () {},
                        ),
                        const SizedBox(height: 24),
                        // Test scalable AppCard
                        const AppCard(
                          key: Key('scaled_card'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Card Title With Very High Text Scaling For Accessibility',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Detailed description text ensuring multi-line wrapping and no vertical or horizontal RenderFlex clipping.',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Test scalable AppTextField
                        const AppTextField(
                          key: Key('scaled_text_field'),
                          labelText: 'Extremely Large Scaled Label Text',
                          hintText: 'Accessible hint text with ellipsis safety',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        // Verify rendering settles without throwing any layout or assertion errors
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('scaled_button')), findsOneWidget);
        expect(find.byKey(const Key('scaled_card')), findsOneWidget);
        expect(find.byKey(const Key('scaled_text_field')), findsOneWidget);
      },
    );

    testWidgets('Minimum 48dp touch target protection is actively enforced', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: Scaffold(
            body: Column(
              children: [
                AppButton.primary(
                  key: const Key('target_button'),
                  label: 'Touch Target',
                  onPressed: () {},
                ),
                const SizedBox(height: 16),
                const AppTextField(
                  key: Key('target_field'),
                  labelText: 'Target Input',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final buttonSize = tester.getSize(find.byKey(const Key('target_button')));
      expect(buttonSize.height, greaterThanOrEqualTo(48.0));

      final fieldSize = tester.getSize(find.byKey(const Key('target_field')));
      expect(fieldSize.height, greaterThanOrEqualTo(48.0));
    });
  });
}
