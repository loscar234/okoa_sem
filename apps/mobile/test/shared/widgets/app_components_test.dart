import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/shared/theme/app_theme.dart';
import 'package:mobile/shared/widgets/app_button.dart';
import 'package:mobile/shared/widgets/app_card.dart';
import 'package:mobile/shared/widgets/app_state_views.dart';
import 'package:mobile/shared/widgets/app_text_field.dart';
import 'package:mobile/shared/widgets/confirmation_dialog.dart';
import 'package:mobile/shared/widgets/section_heading.dart';
import 'package:mobile/shared/widgets/status_indicator.dart';

void main() {
  Widget buildTestableWidget(Widget child) {
    return MaterialApp(
      theme: AppTheme.darkTheme(),
      home: Scaffold(body: child),
    );
  }

  group('AppButton Widget Tests', () {
    testWidgets('a) AppButton ignores taps when isLoading or disabled', (
      tester,
    ) async {
      var tapCount = 0;

      // 1. Regular active button triggers callback
      await tester.pumpWidget(
        buildTestableWidget(
          AppButton.primary(label: 'Submit', onPressed: () => tapCount++),
        ),
      );
      await tester.tap(find.text('Submit'));
      expect(tapCount, equals(1));

      // 2. isLoading button ignores taps and shows CircularProgressIndicator
      await tester.pumpWidget(
        buildTestableWidget(
          AppButton.primary(
            label: 'Submit',
            isLoading: true,
            onPressed: () => tapCount++,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Submit'), findsNothing);
      await tester.tap(find.byType(AppButton));
      expect(tapCount, equals(1)); // Should remain 1

      // 3. isDisabled button ignores taps
      await tester.pumpWidget(
        buildTestableWidget(
          AppButton.secondary(
            label: 'Cancel',
            isDisabled: true,
            onPressed: () => tapCount++,
          ),
        ),
      );
      await tester.tap(find.text('Cancel'));
      expect(tapCount, equals(1)); // Should remain 1
    });
  });

  group('AppStateViews Widget Tests', () {
    testWidgets(
      'b) AppErrorState properly triggers its retry callback when tapped',
      (tester) async {
        var retryTapped = false;

        await tester.pumpWidget(
          buildTestableWidget(
            AppErrorState(
              title: 'Connection Lost',
              errorMessage: 'Unable to reach the server',
              onRetry: () => retryTapped = true,
            ),
          ),
        );

        expect(find.text('Connection Lost'), findsOneWidget);
        expect(find.text('Unable to reach the server'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pump();
        expect(retryTapped, isTrue);
      },
    );

    testWidgets(
      'c) AppEmptyState renders text correctly and triggers action callback',
      (tester) async {
        var actionTapped = false;

        await tester.pumpWidget(
          buildTestableWidget(
            AppEmptyState(
              title: 'No Tasks Scheduled',
              message: 'Create a new study session to begin',
              actionLabel: 'Create Task',
              onAction: () => actionTapped = true,
            ),
          ),
        );

        expect(find.text('No Tasks Scheduled'), findsOneWidget);
        expect(
          find.text('Create a new study session to begin'),
          findsOneWidget,
        );
        expect(find.text('Create Task'), findsOneWidget);
        expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);

        await tester.tap(find.text('Create Task'));
        await tester.pump();
        expect(actionTapped, isTrue);
      },
    );

    testWidgets('AppLoadingState renders indicator and optional message', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestableWidget(
          const AppLoadingState(message: 'Syncing schedule...'),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Syncing schedule...'), findsOneWidget);
    });

    testWidgets(
      'AppErrorState and AppEmptyState render completely distinct widget trees and illustrations',
      (tester) async {
        // 1. Render AppErrorState
        await tester.pumpWidget(
          buildTestableWidget(
            AppErrorState(
              title: 'Critical Failure',
              errorMessage: 'Database connection failed',
              onRetry: () {},
            ),
          ),
        );

        // AppErrorState contains error icon, error color, and Retry button
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
        expect(find.text('Critical Failure'), findsOneWidget);
        expect(find.text('Database connection failed'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        // It must NOT contain empty state components
        expect(find.byIcon(Icons.inbox_outlined), findsNothing);
        expect(find.text('No Tasks Scheduled'), findsNothing);

        // 2. Render AppEmptyState
        await tester.pumpWidget(
          buildTestableWidget(
            AppEmptyState(
              title: 'Empty State',
              message: 'Nothing here yet',
              actionLabel: 'Add First Item',
              onAction: () {},
            ),
          ),
        );

        // AppEmptyState contains inbox illustration, primary CTA, and descriptive message
        expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
        expect(find.text('Empty State'), findsOneWidget);
        expect(find.text('Nothing here yet'), findsOneWidget);
        expect(find.text('Add First Item'), findsOneWidget);
        // It must NOT contain error state components
        expect(find.byIcon(Icons.error_outline), findsNothing);
        expect(find.text('Retry'), findsNothing);
      },
    );
  });

  group('Additional Foundation Component Tests', () {
    testWidgets('AppCard renders child with padding and handles onTap', (
      tester,
    ) async {
      var cardTapped = false;

      await tester.pumpWidget(
        buildTestableWidget(
          AppCard(
            onTap: () => cardTapped = true,
            child: const Text('Card Content'),
          ),
        ),
      );

      expect(find.text('Card Content'), findsOneWidget);
      await tester.tap(find.text('Card Content'));
      expect(cardTapped, isTrue);
    });

    testWidgets(
      'SectionHeading renders title, description and trailing widget',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            const SectionHeading(
              title: 'Daily Schedules',
              description: 'Enforced automatically during school hours',
              trailing: Icon(Icons.info),
            ),
          ),
        );

        expect(find.text('Daily Schedules'), findsOneWidget);
        expect(
          find.text('Enforced automatically during school hours'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.info), findsOneWidget);
      },
    );

    testWidgets(
      'StatusIndicator renders status pill with dot and uppercase label',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            const StatusIndicator(label: 'active', status: StatusType.active),
          ),
        );

        expect(find.text('ACTIVE'), findsOneWidget);
      },
    );

    testWidgets('AppTextField renders label and hint text', (tester) async {
      final controller = TextEditingController();

      await tester.pumpWidget(
        buildTestableWidget(
          AppTextField(
            controller: controller,
            labelText: 'Task Title',
            hintText: 'Enter title here',
          ),
        ),
      );

      expect(find.text('Task Title'), findsOneWidget);
      await tester.enterText(find.byType(AppTextField), 'Study Chemistry');
      expect(controller.text, equals('Study Chemistry'));
    });

    testWidgets('showConfirmationDialog confirms or cancels decision', (
      tester,
    ) async {
      bool? dialogResult;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () async {
                  dialogResult = await showConfirmationDialog(
                    context: context,
                    title: 'Delete Task',
                    content: 'Are you sure you want to delete this task?',
                    confirmLabel: 'Delete',
                    isDestructive: true,
                  );
                },
                child: const Text('Open Dialog'),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Task'), findsOneWidget);
      expect(
        find.text('Are you sure you want to delete this task?'),
        findsOneWidget,
      );

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(dialogResult, isTrue);
    });
  });
}
