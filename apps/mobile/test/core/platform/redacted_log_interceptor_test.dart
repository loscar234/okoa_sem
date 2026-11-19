import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/platform/redacted_log_interceptor.dart';
import 'package:mocktail/mocktail.dart';

class MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

class MockResponseInterceptorHandler extends Mock
    implements ResponseInterceptorHandler {}

class MockErrorInterceptorHandler extends Mock
    implements ErrorInterceptorHandler {}

void main() {
  late List<String> loggedMessages;
  late RedactedLogInterceptor interceptor;

  setUpAll(() {
    registerFallbackValue(RequestOptions(path: '/test'));
    registerFallbackValue(
      Response<dynamic>(requestOptions: RequestOptions(path: '/test')),
    );
    registerFallbackValue(
      DioException(requestOptions: RequestOptions(path: '/test')),
    );
  });

  setUp(() {
    loggedMessages = [];
    interceptor = RedactedLogInterceptor(
      logPrint: (msg) => loggedMessages.add(msg),
    );
  });

  group('RedactedLogInterceptor Security & Privacy Tests', () {
    test(
      'redacts password and tokens in Map and raw JSON String request bodies',
      () {
        final options = RequestOptions(
          path: '/auth/login',
          method: 'POST',
          data: jsonEncode({
            'email': 'student@university.edu',
            'password': 'SuperSecretPassword123!',
            'token': 'secret-token-abc',
          }),
        );
        final handler = MockRequestInterceptorHandler();
        when(() => handler.next(any())).thenReturn(null);

        interceptor.onRequest(options, handler);

        expect(
          loggedMessages.any((msg) => msg.contains('SuperSecretPassword123!')),
          isFalse,
        );
        expect(
          loggedMessages.any((msg) => msg.contains('secret-token-abc')),
          isFalse,
        );
        expect(loggedMessages.any((msg) => msg.contains('[REDACTED]')), isTrue);
        expect(
          loggedMessages.any((msg) => msg.contains('student@university.edu')),
          isTrue,
        );
        verify(() => handler.next(options)).called(1);
      },
    );

    test('redacts Authorization, Cookie, and CSRF headers in request', () {
      final options = RequestOptions(
        path: '/tasks',
        method: 'GET',
        headers: {
          'Authorization':
              'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.sensitive_token',
          'Cookie': 'session_id=top_secret_cookie_999',
          'X-CSRF-Token': 'csrf_secret_token_888',
          'Accept': 'application/json',
        },
      );
      final handler = MockRequestInterceptorHandler();
      when(() => handler.next(any())).thenReturn(null);

      interceptor.onRequest(options, handler);

      expect(
        loggedMessages.any((msg) => msg.contains('sensitive_token')),
        isFalse,
      );
      expect(
        loggedMessages.any((msg) => msg.contains('top_secret_cookie_999')),
        isFalse,
      );
      expect(
        loggedMessages.any((msg) => msg.contains('csrf_secret_token_888')),
        isFalse,
      );
      expect(
        loggedMessages.any((msg) => msg.contains('Bearer [REDACTED]')),
        isTrue,
      );
      expect(
        loggedMessages.any((msg) => msg.contains('application/json')),
        isTrue,
      );
      verify(() => handler.next(options)).called(1);
    });

    test('redacts accessToken and refreshToken in response body', () {
      final response = Response<dynamic>(
        requestOptions: RequestOptions(path: '/auth/login'),
        statusCode: 200,
        data: {
          'accessToken': 'secret_access_jwt_value_123',
          'refreshToken': 'secret_refresh_random_456',
          'user': {'id': 'user-1', 'email': 'student@university.edu'},
        },
      );
      final handler = MockResponseInterceptorHandler();
      when(() => handler.next(any())).thenReturn(null);

      interceptor.onResponse(response, handler);

      expect(
        loggedMessages.any(
          (msg) => msg.contains('secret_access_jwt_value_123'),
        ),
        isFalse,
      );
      expect(
        loggedMessages.any((msg) => msg.contains('secret_refresh_random_456')),
        isFalse,
      );
      expect(loggedMessages.any((msg) => msg.contains('[REDACTED]')), isTrue);
      expect(
        loggedMessages.any((msg) => msg.contains('student@university.edu')),
        isTrue,
      );
      verify(() => handler.next(response)).called(1);
    });

    test('redacts sensitive fields in nested error response payloads', () {
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/auth/login'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/auth/login'),
          statusCode: 400,
          data: {
            'message': 'Validation failed',
            'details': {
              'password': 'password_failed_rules',
              'field': 'password',
            },
          },
        ),
      );
      final handler = MockErrorInterceptorHandler();
      when(() => handler.next(any())).thenReturn(null);

      interceptor.onError(dioException, handler);

      expect(
        loggedMessages.any((msg) => msg.contains('password_failed_rules')),
        isFalse,
      );
      expect(loggedMessages.any((msg) => msg.contains('[REDACTED]')), isTrue);
      verify(() => handler.next(dioException)).called(1);
    });
  });
}
