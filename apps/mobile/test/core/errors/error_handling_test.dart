import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/logging/app_logger.dart';
import 'package:mobile/core/utilities/result.dart';

void main() {
  group('1. Domain Failure Subclasses Tests', () {
    test('ValidationFailure correctly stores message and error', () {
      const failure = ValidationFailure('Invalid input format', 'FormatError');
      expect(failure.message, equals('Invalid input format'));
      expect(failure.error, equals('FormatError'));
      expect(failure.toString(), contains('ValidationFailure'));
      expect(
        failure,
        equals(const ValidationFailure('Invalid input format', 'FormatError')),
      );
    });

    test('DatabaseFailure correctly stores message and internal cause', () {
      final cause = Exception('Disk full');
      final failure = DatabaseFailure('Database write failed', cause);
      expect(failure.message, equals('Database write failed'));
      expect(failure.error, equals(cause));
      expect(failure.toString(), contains('DatabaseFailure'));
    });

    test('PlatformFailure correctly stores native channel failure context', () {
      const failure = PlatformFailure('Kotlin accessibility check timed out');
      expect(failure.message, equals('Kotlin accessibility check timed out'));
      expect(failure.error, isNull);
      expect(failure.toString(), contains('PlatformFailure'));
    });

    test('PermissionFailure captures permission denial reasons', () {
      const failure = PermissionFailure('Accessibility permission was denied');
      expect(failure.message, equals('Accessibility permission was denied'));
      expect(failure.error, isNull);
    });

    test('UnexpectedFailure provides fallback default message', () {
      const failureWithDefault = UnexpectedFailure();
      expect(
        failureWithDefault.message,
        equals('An unexpected error occurred. Please try again.'),
      );

      const customFailure = UnexpectedFailure('Kernel error', 500);
      expect(customFailure.message, equals('Kernel error'));
      expect(customFailure.error, equals(500));
    });

    test('Sealed Failure exhaustiveness check using Dart 3 switch', () {
      const Failure failure = DatabaseFailure('DB error');
      final category = switch (failure) {
        ValidationFailure() => 'validation',
        DatabaseFailure() => 'database',
        PlatformFailure() => 'platform',
        PermissionFailure() => 'permission',
        AuthFailure() => 'auth',
        NetworkFailure() => 'network',
        SyncBusyFailure() => 'sync_busy',
        UnexpectedFailure() => 'unexpected',
      };
      expect(category, equals('database'));
    });
  });

  group('2. Secure AppLogger Tests', () {
    late List<String> logMessages;
    late AppLogger logger;

    setUp(() {
      logMessages = [];
      logger = AppLogger(printer: (msg) => logMessages.add(msg));
    });

    test(
      'Outputs debug, info, warning, and error messages with level tags',
      () {
        logger.debug('Debug tracing');
        logger.info('System initialized');
        logger.warning('Resource quota near limit');
        logger.error('Critical failure');

        expect(logMessages.length, equals(4));
        expect(logMessages[0], startsWith('[DEBUG] Debug tracing'));
        expect(logMessages[1], startsWith('[INFO] System initialized'));
        expect(
          logMessages[2],
          startsWith('[WARNING] Resource quota near limit'),
        );
        expect(logMessages[3], startsWith('[ERROR] Critical failure'));
      },
    );

    test('Redacts Bearer authorization tokens', () {
      logger.info('Auth header: Bearer abc123XYZ.SecretToken.PartThree');
      expect(logMessages.single, contains('Bearer [REDACTED]'));
      expect(logMessages.single, isNot(contains('abc123XYZ')));
    });

    test('Redacts passwords and secrets in key-value format', () {
      logger.debug('Connecting with password: "super_secret_password_123"');
      logger.info('API call with api_key=top_secret_key_456');

      expect(logMessages[0], contains('password: [REDACTED]'));
      expect(logMessages[0], isNot(contains('super_secret_password_123')));
      expect(logMessages[1], contains('api_key: [REDACTED]'));
      expect(logMessages[1], isNot(contains('top_secret_key_456')));
    });

    test('Redacts exact GPS coordinates and latitude/longitude parameters', () {
      logger.info('Device location at -1.286389, 36.817223 in Nairobi');
      logger.debug(
        'Received update with latitude: -1.2921 and longitude: 36.8219',
      );

      expect(logMessages[0], contains('[REDACTED_COORDS]'));
      expect(logMessages[0], isNot(contains('-1.286389')));
      expect(logMessages[1], contains('latitude: [REDACTED_COORD]'));
      expect(logMessages[1], contains('longitude: [REDACTED_COORD]'));
      expect(logMessages[1], isNot(contains('-1.2921')));
    });

    test('Error logging formats stack trace cleanly without crashing', () {
      try {
        throw Exception('Simulated test crash');
      } catch (e, st) {
        logger.error('Caught error during operation', e, st);
      }

      expect(
        logMessages.single,
        contains('[ERROR] Caught error during operation'),
      );
      expect(
        logMessages.single,
        contains('| Error: Exception: Simulated test crash'),
      );
      expect(logMessages.single, contains('Stack Trace (top 5 frames):'));
    });
  });

  group('3. Result Type Wrapper Tests', () {
    test('Success result exposes value and executes onSuccess branch', () {
      const Result<int> result = Result.success(42);

      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.dataOrNull, equals(42));
      expect(result.failureOrNull, isNull);

      final dispatched = result.when(
        onSuccess: (data) => 'Value is $data',
        onFailure: (failure) => 'Failed: ${failure.message}',
      );
      expect(dispatched, equals('Value is 42'));

      final mapped = result.map((v) => v * 2);
      expect(mapped.dataOrNull, equals(84));

      final value = result.getOrElse((_) => 0);
      expect(value, equals(42));
    });

    test('FailureResult exposes failure and executes onFailure branch', () {
      const failure = ValidationFailure('Invalid title');
      const Result<String> result = Result.failure(failure);

      expect(result.isSuccess, isFalse);
      expect(result.isFailure, isTrue);
      expect(result.dataOrNull, isNull);
      expect(result.failureOrNull, equals(failure));

      final dispatched = result.when(
        onSuccess: (data) => 'Received $data',
        onFailure: (err) => 'Handled: ${err.message}',
      );
      expect(dispatched, equals('Handled: Invalid title'));

      final mapped = result.map((v) => v.length);
      expect(mapped.isFailure, isTrue);
      expect(mapped.failureOrNull, equals(failure));

      final fallback = result.getOrElse((err) => 'DefaultFallback');
      expect(fallback, equals('DefaultFallback'));
    });

    test('Dart 3 pattern matching on Result subclasses', () {
      const Result<String> successResult = Result.success('OK');
      const Result<String> failureResult = Result.failure(
        DatabaseFailure('DB Lock'),
      );

      String evaluate(Result<String> res) => switch (res) {
        Success(:final value) => 'SUCCESS: $value',
        FailureResult(:final failure) => 'FAILURE: ${failure.message}',
      };

      expect(evaluate(successResult), equals('SUCCESS: OK'));
      expect(evaluate(failureResult), equals('FAILURE: DB Lock'));
    });
  });
}
