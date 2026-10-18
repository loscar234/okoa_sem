import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:mobile/features/auth/presentation/screens/register_screen.dart';
import 'package:mobile/shared/theme/app_theme.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository mockAuthRepository;

  const testUser = UserEntity(
    id: 'user-abc-123',
    email: 'student@university.edu',
    displayName: 'Alex Morgan',
  );

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    when(() => mockAuthRepository.getCurrentUser())
        .thenAnswer((_) async => const Result.success(null));
  });

  Widget createTestWidget(Widget child) {
    return ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(mockAuthRepository)],
      child: MaterialApp(theme: AppTheme.darkTheme(), home: child),
    );
  }

  group('LoginScreen Widget Tests', () {
    testWidgets('renders all input fields and submit button', (tester) async {
      await tester.pumpWidget(createTestWidget(const LoginScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_email_input')), findsOneWidget);
      expect(find.byKey(const Key('login_password_input')), findsOneWidget);
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
      expect(find.byKey(const Key('login_to_register_button')), findsOneWidget);
    });

    testWidgets('empty submission triggers field validation errors', (
      tester,
    ) async {
      await tester.pumpWidget(createTestWidget(const LoginScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);
      verifyNever(
        () => mockAuthRepository.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    testWidgets('invalid email format displays validation error', (
      tester,
    ) async {
      await tester.pumpWidget(createTestWidget(const LoginScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_input')),
        'not-an-email',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_input')),
        'ValidPassword123',
      );

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a valid email address'), findsOneWidget);
      verifyNever(
        () => mockAuthRepository.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    testWidgets(
      'mocked network failure safely displays error message and SnackBar',
      (tester) async {
        when(
          () => mockAuthRepository.login(
            email: 'student@university.edu',
            password: 'Password123',
          ),
        ).thenAnswer(
          (_) async => const Result.failure(
            PlatformFailure('Unable to connect to the authentication server.'),
          ),
        );

        await tester.pumpWidget(createTestWidget(const LoginScreen()));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_email_input')),
          'student@university.edu',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_input')),
          'Password123',
        );

        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(
          find.text('Unable to connect to the authentication server.'),
          findsAtLeastNWidgets(1),
        );
      },
    );

    testWidgets('successful login triggers onLoginSuccess callback', (
      tester,
    ) async {
      when(
        () => mockAuthRepository.login(
          email: 'student@university.edu',
          password: 'Password123',
        ),
      ).thenAnswer((_) async => const Result.success(testUser));

      var callbackInvoked = false;

      await tester.pumpWidget(
        createTestWidget(
          LoginScreen(onLoginSuccess: () => callbackInvoked = true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_input')),
        'student@university.edu',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_input')),
        'Password123',
      );

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(callbackInvoked, isTrue);
      expect(find.text('Login successful!'), findsOneWidget);
    });
  });

  group('RegisterScreen Widget & Validation Tests', () {
    testWidgets('renders all registration fields and submit button', (
      tester,
    ) async {
      await tester.pumpWidget(createTestWidget(const RegisterScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('register_name_input')), findsOneWidget);
      expect(find.byKey(const Key('register_email_input')), findsOneWidget);
      expect(find.byKey(const Key('register_password_input')), findsOneWidget);
      expect(
        find.byKey(const Key('register_confirm_password_input')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('register_submit_button')), findsOneWidget);
    });

    testWidgets(
      'password mismatch triggers validation failure without calling API',
      (tester) async {
        await tester.pumpWidget(createTestWidget(const RegisterScreen()));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('register_name_input')),
          'Alex Morgan',
        );
        await tester.enterText(
          find.byKey(const Key('register_email_input')),
          'student@university.edu',
        );
        await tester.enterText(
          find.byKey(const Key('register_password_input')),
          'SecurePassword123',
        );
        await tester.enterText(
          find.byKey(const Key('register_confirm_password_input')),
          'DifferentPassword456',
        );

        await tester.tap(find.byKey(const Key('register_submit_button')));
        await tester.pumpAndSettle();

        // Verification: Error banner or validation message displayed
        expect(find.text('Passwords do not match'), findsAtLeastNWidgets(1));

        // Verification: Repository was NEVER called with mismatched passwords
        verifyNever(
          () => mockAuthRepository.register(
            email: any(named: 'email'),
            password: any(named: 'password'),
            displayName: any(named: 'displayName'),
          ),
        );
      },
    );

    testWidgets('password shorter than 8 characters is rejected', (
      tester,
    ) async {
      await tester.pumpWidget(createTestWidget(const RegisterScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('register_name_input')),
        'Alex Morgan',
      );
      await tester.enterText(
        find.byKey(const Key('register_email_input')),
        'student@university.edu',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_input')),
        'short',
      );
      await tester.enterText(
        find.byKey(const Key('register_confirm_password_input')),
        'short',
      );

      await tester.tap(find.byKey(const Key('register_submit_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Password must be at least 8 characters'),
        findsOneWidget,
      );
      verifyNever(
        () => mockAuthRepository.register(
          email: any(named: 'email'),
          password: any(named: 'password'),
          displayName: any(named: 'displayName'),
        ),
      );
    });

    testWidgets(
      'valid registration with matching passwords calls API and invokes callback',
      (tester) async {
        when(
          () => mockAuthRepository.register(
            email: 'student@university.edu',
            password: 'SecurePassword123',
            displayName: 'Alex Morgan',
          ),
        ).thenAnswer((_) async => const Result.success(testUser));

        var callbackInvoked = false;

        await tester.pumpWidget(
          createTestWidget(
            RegisterScreen(onRegisterSuccess: () => callbackInvoked = true),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('register_name_input')),
          'Alex Morgan',
        );
        await tester.enterText(
          find.byKey(const Key('register_email_input')),
          'student@university.edu',
        );
        await tester.enterText(
          find.byKey(const Key('register_password_input')),
          'SecurePassword123',
        );
        await tester.enterText(
          find.byKey(const Key('register_confirm_password_input')),
          'SecurePassword123',
        );

        await tester.tap(find.byKey(const Key('register_submit_button')));
        await tester.pumpAndSettle();

        verify(
          () => mockAuthRepository.register(
            email: 'student@university.edu',
            password: 'SecurePassword123',
            displayName: 'Alex Morgan',
          ),
        ).called(1);

        expect(callbackInvoked, isTrue);
        expect(find.text('Account registered successfully!'), findsOneWidget);
      },
    );
  });
}
