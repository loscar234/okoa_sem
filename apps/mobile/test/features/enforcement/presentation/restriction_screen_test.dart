import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/enforcement/presentation/screens/restriction_screen.dart';

void main() {
  group('RestrictionScreen Widget Tests', () {
    testWidgets(
      'renders restriction warning, package name, active task context, and action buttons',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: RestrictionScreen(
                blockedPackage: 'com.instagram.android',
                activeTaskTitle: 'Deep Study Phase',
              ),
            ),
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
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: RestrictionScreen(blockedPackage: 'com.tiktok'),
            ),
          ),
        );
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
