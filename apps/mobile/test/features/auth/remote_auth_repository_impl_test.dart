import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/features/auth/data/remote_auth_repository_impl.dart';
import 'package:mobile/features/auth/domain/entities/user_entity.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late MockDio mockDio;
  late MockFlutterSecureStorage mockSecureStorage;
  late RemoteAuthRepositoryImpl repository;

  const testUser = UserEntity(
    id: 'user-123',
    email: 'student@university.edu',
    displayName: 'Alex Morgan',
  );

  final successLoginData = {
    'accessToken': 'sample-jwt-token',
    'refreshToken': 'sample-refresh-token',
    'tokenType': 'Bearer',
    'expiresIn': 900,
    'user': {
      'id': 'user-123',
      'email': 'student@university.edu',
      'displayName': 'Alex Morgan',
    },
  };

  setUp(() {
    mockDio = MockDio();
    mockSecureStorage = MockFlutterSecureStorage();
    repository = RemoteAuthRepositoryImpl(
      dio: mockDio,
      secureStorage: mockSecureStorage,
    );
  });

  group('RemoteAuthRepositoryImpl Unit Tests', () {
    test('login succeeds and persists tokens into secure storage', () async {
      when(
        () => mockDio.post<Map<String, dynamic>>(
          '/auth/login',
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/auth/login'),
          statusCode: 200,
          data: successLoginData,
        ),
      );

      when(
        () => mockSecureStorage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((_) async {});

      final result = await repository.login(
        email: 'student@university.edu',
        password: 'Password123',
      );

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, equals(testUser));

      verify(
        () => mockSecureStorage.write(
          key: RemoteAuthRepositoryImpl.accessTokenKey,
          value: 'sample-jwt-token',
        ),
      ).called(1);
      verify(
        () => mockSecureStorage.write(
          key: RemoteAuthRepositoryImpl.refreshTokenKey,
          value: 'sample-refresh-token',
        ),
      ).called(1);
    });

    test('login wraps connection error into PlatformFailure', () async {
      when(
        () => mockDio.post<Map<String, dynamic>>(
          '/auth/login',
          data: any(named: 'data'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          type: DioExceptionType.connectionError,
          error: 'Connection refused',
        ),
      );

      final result = await repository.login(
        email: 'student@university.edu',
        password: 'Password123',
      );

      expect(result.isFailure, isTrue);
      expect(result.failureOrNull, isA<PlatformFailure>());
      expect(
        result.failureOrNull!.message,
        contains('check your network connection'),
      );
    });

    test('login wraps HTTP 400 error into ValidationFailure', () async {
      when(
        () => mockDio.post<Map<String, dynamic>>(
          '/auth/login',
          data: any(named: 'data'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          response: Response(
            requestOptions: RequestOptions(path: '/auth/login'),
            statusCode: 400,
            data: {'message': 'Invalid input parameters'},
          ),
          type: DioExceptionType.badResponse,
        ),
      );

      final result = await repository.login(
        email: 'student@university.edu',
        password: 'Password123',
      );

      expect(result.isFailure, isTrue);
      expect(result.failureOrNull, isA<ValidationFailure>());
      expect(result.failureOrNull!.message, equals('Invalid input parameters'));
    });

    test('register succeeds and stores user session', () async {
      when(
        () => mockDio.post<Map<String, dynamic>>(
          '/auth/register',
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/auth/register'),
          statusCode: 201,
          data: successLoginData,
        ),
      );

      when(
        () => mockSecureStorage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((_) async {});

      final result = await repository.register(
        email: 'student@university.edu',
        password: 'Password123',
        displayName: 'Alex Morgan',
      );

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, equals(testUser));
    });

    test('getCurrentUser retrieves cached user profile when present', () async {
      when(
        () => mockSecureStorage.read(
          key: RemoteAuthRepositoryImpl.accessTokenKey,
        ),
      ).thenAnswer((_) async => 'cached-jwt-token');
      when(
        () => mockSecureStorage.read(
          key: RemoteAuthRepositoryImpl.userProfileKey,
        ),
      ).thenAnswer((_) async => jsonEncode(testUser.toMap()));

      final result = await repository.getCurrentUser();

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, equals(testUser));
    });

    test('logout deletes stored tokens from secure storage', () async {
      when(
        () => mockSecureStorage.read(
          key: RemoteAuthRepositoryImpl.accessTokenKey,
        ),
      ).thenAnswer((_) async => 'cached-jwt-token');
      when(
        () => mockSecureStorage.read(
          key: RemoteAuthRepositoryImpl.refreshTokenKey,
        ),
      ).thenAnswer((_) async => 'cached-refresh-token');
      when(() => mockSecureStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});
      when(
        () => mockDio.post<dynamic>(
          '/auth/logout',
          data: any(named: 'data'),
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
  });
}
