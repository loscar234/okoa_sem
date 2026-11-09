import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/platform/auth_interceptor.dart';
import 'package:mobile/features/auth/data/remote_auth_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

class MockErrorInterceptorHandler extends Mock
    implements ErrorInterceptorHandler {}

void main() {
  late MockDio mockDio;
  late MockDio mockRefreshDio;
  late MockFlutterSecureStorage mockSecureStorage;
  late AuthInterceptor interceptor;
  late bool sessionExpiredCalled;

  setUpAll(() {
    registerFallbackValue(RequestOptions(path: '/test'));
    registerFallbackValue(
      DioException(requestOptions: RequestOptions(path: '/test')),
    );
    registerFallbackValue(
      Response<dynamic>(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 200,
      ),
    );
  });

  setUp(() {
    mockDio = MockDio();
    mockRefreshDio = MockDio();
    mockSecureStorage = MockFlutterSecureStorage();
    sessionExpiredCalled = false;

    interceptor = AuthInterceptor(
      dio: mockDio,
      refreshDio: mockRefreshDio,
      secureStorage: mockSecureStorage,
      onSessionExpired: () => sessionExpiredCalled = true,
    );
  });

  group('AuthInterceptor onRequest Tests', () {
    test(
      'a) automatically attaches Bearer token when token exists in storage',
      () async {
        when(() => mockSecureStorage.read(key: AuthInterceptor.accessTokenKey))
            .thenAnswer((_) async => 'valid_access_token_123');

        final options = RequestOptions(path: '/tasks');
        final handler = MockRequestInterceptorHandler();
        when(() => handler.next(any())).thenReturn(null);

        await interceptor.onRequest(options, handler);

        expect(
          options.headers['Authorization'],
          equals('Bearer valid_access_token_123'),
        );
        verify(() => handler.next(options)).called(1);
      },
    );

    test(
      'does not attach Bearer token to public authentication routes',
      () async {
        when(() => mockSecureStorage.read(key: AuthInterceptor.accessTokenKey))
            .thenAnswer((_) async => 'valid_access_token_123');

        final loginOptions = RequestOptions(path: '/auth/login');
        final handler = MockRequestInterceptorHandler();
        when(() => handler.next(any())).thenReturn(null);

        await interceptor.onRequest(loginOptions, handler);

        expect(loginOptions.headers['Authorization'], isNull);
        verify(() => handler.next(loginOptions)).called(1);
      },
    );
  });

  group('AuthInterceptor onError & Silent Refresh Tests', () {
    test(
      'b) 401 response triggers /auth/refresh and retries the original request',
      () async {
        final requestOptions = RequestOptions(
          path: '/tasks',
          headers: {'Authorization': 'Bearer expired_token'},
        );
        final dioError = DioException(
          requestOptions: requestOptions,
          response: Response(requestOptions: requestOptions, statusCode: 401),
        );

        when(() => mockSecureStorage.read(key: AuthInterceptor.refreshTokenKey))
            .thenAnswer((_) async => 'stored_refresh_token_abc');

        when(
          () => mockSecureStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((_) async {});

        when(
          () => mockRefreshDio.post<Map<String, dynamic>>(
            '/auth/refresh',
            data: {'refreshToken': 'stored_refresh_token_abc'},
          ),
        ).thenAnswer(
          (_) async => Response(
            requestOptions: RequestOptions(path: '/auth/refresh'),
            statusCode: 200,
            data: {
              'accessToken': 'new_rotated_access_token',
              'refreshToken': 'new_rotated_refresh_token',
            },
          ),
        );

        final retryResponse = Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 200,
          data: {'tasks': <dynamic>[]},
        );

        when(() => mockRefreshDio.fetch<dynamic>(any()))
            .thenAnswer((_) async => retryResponse);

        final handler = MockErrorInterceptorHandler();
        when(() => handler.resolve(any())).thenReturn(null);

        await interceptor.onError(dioError, handler);

        // Verify tokens written to secure storage
        verify(
          () => mockSecureStorage.write(
            key: AuthInterceptor.accessTokenKey,
            value: 'new_rotated_access_token',
          ),
        ).called(1);
        verify(
          () => mockSecureStorage.write(
            key: AuthInterceptor.refreshTokenKey,
            value: 'new_rotated_refresh_token',
          ),
        ).called(1);

        // Verify request retried with new Bearer token
        expect(
          requestOptions.headers['Authorization'],
          equals('Bearer new_rotated_access_token'),
        );
        expect(requestOptions.extra['isRetry'], isTrue);
        verify(() => mockRefreshDio.fetch<dynamic>(requestOptions)).called(1);
        verify(() => handler.resolve(retryResponse)).called(1);
        expect(sessionExpiredCalled, isFalse);
      },
    );

    test(
      'c) failed refresh purges tokens and triggers onSessionExpired',
      () async {
        final requestOptions = RequestOptions(
          path: '/tasks',
          headers: {'Authorization': 'Bearer expired_token'},
        );
        final dioError = DioException(
          requestOptions: requestOptions,
          response: Response(requestOptions: requestOptions, statusCode: 401),
        );

        when(() => mockSecureStorage.read(key: AuthInterceptor.refreshTokenKey))
            .thenAnswer((_) async => 'invalid_refresh_token');

        when(() => mockSecureStorage.delete(key: any(named: 'key')))
            .thenAnswer((_) async {});

        when(
          () => mockRefreshDio.post<Map<String, dynamic>>(
            '/auth/refresh',
            data: {'refreshToken': 'invalid_refresh_token'},
          ),
        ).thenThrow(
          DioException(
            requestOptions: RequestOptions(path: '/auth/refresh'),
            response: Response(
              requestOptions: RequestOptions(path: '/auth/refresh'),
              statusCode: 401,
            ),
          ),
        );

        final handler = MockErrorInterceptorHandler();
        when(() => handler.next(any())).thenReturn(null);

        await interceptor.onError(dioError, handler);

        // Verify all tokens purged from secure storage
        verify(
          () => mockSecureStorage.delete(key: AuthInterceptor.accessTokenKey),
        ).called(1);
        verify(
          () => mockSecureStorage.delete(key: AuthInterceptor.refreshTokenKey),
        ).called(1);
        verify(
          () => mockSecureStorage.delete(key: AuthInterceptor.userProfileKey),
        ).called(1);

        // Verify session expired callback triggered and error passed along
        expect(sessionExpiredCalled, isTrue);
        verify(() => handler.next(dioError)).called(1);
      },
    );

    test('infinite refresh loop prevented when error is from /auth/refresh or isRetry', () async {
      final requestOptions = RequestOptions(
        path: '/tasks',
        extra: {'isRetry': true},
      );
      final retryFailedError = DioException(
        requestOptions: requestOptions,
        response: Response(requestOptions: requestOptions, statusCode: 401),
      );

      when(() => mockSecureStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      final handler = MockErrorInterceptorHandler();
      when(() => handler.next(any())).thenReturn(null);

      await interceptor.onError(retryFailedError, handler);

      // Verify refresh was NOT called again
      verifyNever(
        () => mockRefreshDio.post<Map<String, dynamic>>(
          any(),
          data: any(named: 'data'),
        ),
      );

      // Verify credentials purged and handler.next called
      verify(
        () => mockSecureStorage.delete(key: AuthInterceptor.accessTokenKey),
      ).called(1);
      expect(sessionExpiredCalled, isTrue);
      verify(() => handler.next(retryFailedError)).called(1);
    });
  });

  group('Session Invalidation & Logout Tests', () {
    test('d) logout successfully clears local credentials and attempts server-side invalidation', () async {
      final repository = RemoteAuthRepositoryImpl(
        dio: mockDio,
        secureStorage: mockSecureStorage,
      );

      when(
        () => mockSecureStorage.read(
          key: RemoteAuthRepositoryImpl.accessTokenKey,
        ),
      ).thenAnswer((_) async => 'current_access_token');
      when(
        () => mockSecureStorage.read(
          key: RemoteAuthRepositoryImpl.refreshTokenKey,
        ),
      ).thenAnswer((_) async => 'current_refresh_token');

      when(() => mockSecureStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      when(
        () => mockDio.post<dynamic>(
          '/auth/logout',
          data: {'refreshToken': 'current_refresh_token'},
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/auth/logout'),
          statusCode: 204,
        ),
      );

      final result = await repository.logout();

      expect(result.isSuccess, isTrue);

      // Verifies server-side invalidation was called with Bearer token
      verify(
        () => mockDio.post<dynamic>(
          '/auth/logout',
          data: {'refreshToken': 'current_refresh_token'},
          options: any(named: 'options'),
        ),
      ).called(1);

      // Verifies all secure storage keys deleted
      verify(
        () => mockSecureStorage.delete(
          key: RemoteAuthRepositoryImpl.accessTokenKey,
        ),
      ).called(1);
      verify(
        () => mockSecureStorage.delete(
          key: RemoteAuthRepositoryImpl.refreshTokenKey,
        ),
      ).called(1);
      verify(
        () => mockSecureStorage.delete(
          key: RemoteAuthRepositoryImpl.userProfileKey,
        ),
      ).called(1);
    });

    test(
      'logout still clears local credentials if server network call fails',
      () async {
        final repository = RemoteAuthRepositoryImpl(
          dio: mockDio,
          secureStorage: mockSecureStorage,
        );

        when(
          () => mockSecureStorage.read(
            key: RemoteAuthRepositoryImpl.accessTokenKey,
          ),
        ).thenAnswer((_) async => 'current_access_token');
        when(
          () => mockSecureStorage.read(
            key: RemoteAuthRepositoryImpl.refreshTokenKey,
          ),
        ).thenAnswer((_) async => 'current_refresh_token');

        when(() => mockSecureStorage.delete(key: any(named: 'key')))
            .thenAnswer((_) async {});

        // Simulate network failure on logout
        when(
          () => mockDio.post<dynamic>(
            '/auth/logout',
            data: any(named: 'data'),
            options: any(named: 'options'),
          ),
        ).thenThrow(
          DioException(
            requestOptions: RequestOptions(path: '/auth/logout'),
            type: DioExceptionType.connectionError,
          ),
        );

        final result = await repository.logout();

        expect(result.isSuccess, isTrue);

        // Local credentials must still be purged
        verify(
          () => mockSecureStorage.delete(
            key: RemoteAuthRepositoryImpl.accessTokenKey,
          ),
        ).called(1);
        verify(
          () => mockSecureStorage.delete(
            key: RemoteAuthRepositoryImpl.refreshTokenKey,
          ),
        ).called(1);
        verify(
          () => mockSecureStorage.delete(
            key: RemoteAuthRepositoryImpl.userProfileKey,
          ),
        ).called(1);
      },
    );
  });
}
