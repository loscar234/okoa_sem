import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/utilities/result.dart';
import '../domain/entities/user_entity.dart';
import '../domain/repositories/auth_repository.dart';

/// Concrete implementation of [AuthRepository] interacting with the OKOA SEM API via [Dio]
/// and securely persisting tokens with [FlutterSecureStorage].
class RemoteAuthRepositoryImpl implements AuthRepository {
  final Dio _dio;
  final FlutterSecureStorage _secureStorage;

  static String get defaultBaseUrl => resolveApiBaseUrl();

  static const String accessTokenKey = 'auth_access_token';
  static const String refreshTokenKey = 'auth_refresh_token';
  static const String userProfileKey = 'auth_user_profile';

  RemoteAuthRepositoryImpl({
    Dio? dio,
    FlutterSecureStorage? secureStorage,
    String? baseUrl,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl ?? defaultBaseUrl,
               connectTimeout: const Duration(seconds: 25),
               receiveTimeout: const Duration(seconds: 30),
               headers: {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           ),
       _secureStorage =
           secureStorage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(resetOnError: true),
           );

  @override
  Future<Result<UserEntity>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'email': email.trim().toLowerCase(), 'password': password},
      );

      final rawData = response.data;
      final data = rawData is Map<String, dynamic> ? rawData : null;
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data != null) {
        return await _saveSessionAndReturnUser(data);
      }

      return const Result.failure(
        PlatformFailure('Unexpected server response during login.'),
      );
    } on DioException catch (e, st) {
      AppLogger.instance.error('Login request failed', e, st);
      return Result.failure(_handleDioError(e));
    } catch (e, st) {
      AppLogger.instance.error('Unexpected error during login', e, st);
      return Result.failure(PlatformFailure(e.toString(), e));
    }
  }

  @override
  Future<Result<UserEntity>> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'email': email.trim().toLowerCase(),
          'password': password,
          'displayName': displayName.trim(),
        },
      );

      final rawData = response.data;
      final data = rawData is Map<String, dynamic> ? rawData : null;
      if ((response.statusCode == 201 || response.statusCode == 200) &&
          data != null) {
        return await _saveSessionAndReturnUser(data);
      }

      return const Result.failure(
        PlatformFailure('Unexpected server response during registration.'),
      );
    } on DioException catch (e, st) {
      AppLogger.instance.error('Registration request failed', e, st);
      return Result.failure(_handleDioError(e));
    } catch (e, st) {
      AppLogger.instance.error('Unexpected error during registration', e, st);
      return Result.failure(PlatformFailure(e.toString(), e));
    }
  }

  @override
  Future<Result<UserEntity?>> getCurrentUser() async {
    try {
      final userJson = await _secureStorage.read(key: userProfileKey);
      final token = await _secureStorage.read(key: accessTokenKey);

      if (userJson != null && token != null) {
        final map = jsonDecode(userJson) as Map<String, dynamic>;
        return Result.success(UserEntity.fromMap(map));
      }
      return const Result.success(null);
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed reading user from secure storage',
        e,
        st,
      );
      return Result.failure(
        PlatformFailure('Failed to retrieve cached user session', e),
      );
    }
  }

  @override
  Future<Result<void>> logout() async {
    try {
      final token = await _secureStorage.read(key: accessTokenKey);
      final refreshToken = await _secureStorage.read(key: refreshTokenKey);

      if (token != null) {
        try {
          await _dio.post<dynamic>(
            '/auth/logout',
            data: refreshToken != null ? {'refreshToken': refreshToken} : null,
            options: Options(headers: {'Authorization': 'Bearer $token'}),
          );
        } catch (_) {
          // Failure to reach server during logout should not block local session purge
        }
      }

      await _secureStorage.delete(key: accessTokenKey);
      await _secureStorage.delete(key: refreshTokenKey);
      await _secureStorage.delete(key: userProfileKey);

      return const Result.success(null);
    } catch (e, st) {
      AppLogger.instance.error('Error during logout', e, st);
      return Result.failure(PlatformFailure('Failed to logout cleanly', e));
    }
  }

  @override
  Future<Result<void>> deleteAccount() async {
    try {
      final token = await _secureStorage.read(key: accessTokenKey);

      if (token != null) {
        try {
          await _dio.delete<dynamic>(
            '/users/me',
            options: Options(headers: {'Authorization': 'Bearer $token'}),
          );
        } catch (e, st) {
          AppLogger.instance.warning(
            'Server error during deleteAccount request: $e',
            e,
            st,
          );
        }
      }

      await _secureStorage.delete(key: accessTokenKey);
      await _secureStorage.delete(key: refreshTokenKey);
      await _secureStorage.delete(key: userProfileKey);

      return const Result.success(null);
    } catch (e, st) {
      AppLogger.instance.error('Error during account deletion', e, st);
      return Result.failure(
        PlatformFailure('Failed to delete account cleanly', e),
      );
    }
  }

  // --- Password Recovery Methods ---

  Future<void> forgotPassword(String email) async {
    try {
      await _dio.post<dynamic>(
        '/auth/forgot-password',
        data: {'email': email.trim().toLowerCase()},
      );
    } on DioException catch (e) {
      throw Exception(
        _extractServerMessage(e) ?? 'Failed to send recovery code.',
      );
    }
  }

  Future<void> resetPassword(
    String email,
    String code,
    String newPassword,
  ) async {
    try {
      await _dio.post<dynamic>(
        '/auth/reset-password',
        data: {
          'email': email.trim().toLowerCase(),
          'code': code.trim(),
          'newPassword': newPassword,
        },
      );
    } on DioException catch (e) {
      throw Exception(
        _extractServerMessage(e) ?? 'Failed to reset password.',
      );
    }
  }

  // ----------------------------------------

  Future<Result<UserEntity>> _saveSessionAndReturnUser(
    Map<String, dynamic> data,
  ) async {
    final accessToken = data['accessToken'] as String?;
    final refreshToken = data['refreshToken'] as String?;
    final userMap = data['user'] as Map<String, dynamic>?;

    if (accessToken == null || userMap == null) {
      return const Result.failure(
        PlatformFailure('Malformed authentication response from server.'),
      );
    }

    final user = UserEntity.fromMap(userMap);

    await _secureStorage.write(key: accessTokenKey, value: accessToken);
    if (refreshToken != null) {
      await _secureStorage.write(key: refreshTokenKey, value: refreshToken);
    }
    await _secureStorage.write(
      key: userProfileKey,
      value: jsonEncode(user.toMap()),
    );

    return Result.success(user);
  }

  String? _extractServerMessage(DioException e) {
    final responseData = e.response?.data;
    if (responseData is Map<String, dynamic>) {
      final msg = responseData['message'];
      if (msg is String) {
        return msg;
      } else if (msg is List) {
        return msg.join(', ');
      }
    }
    return null;
  }

  Failure _handleDioError(DioException e) {
    if (e.type == DioExceptionType.connectionError) {
      return PlatformFailure(
        'Unable to reach the server. Please check your network connection and try again.',
        e,
      );
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return PlatformFailure(
        'The server took too long to respond. Please check your connection or try again in a moment.',
        e,
      );
    }

    if (e.type == DioExceptionType.badCertificate) {
      return PlatformFailure(
        'Secure connection failed. Please verify your device date and time settings.',
        e,
      );
    }

    final statusCode = e.response?.statusCode;
    final serverMessage = _extractServerMessage(e);

    if (statusCode == 400) {
      return ValidationFailure(
        serverMessage ?? 'Invalid request data. Please verify your inputs.',
        e,
      );
    }

    if (statusCode == 401) {
      return ValidationFailure(
        serverMessage ?? 'Invalid email or password.',
        e,
      );
    }

    if (statusCode == 403) {
      return ValidationFailure(
        serverMessage ?? 'Your account is suspended or restricted.',
        e,
      );
    }

    if (statusCode == 409) {
      return ValidationFailure(
        serverMessage ?? 'An account with this email address already exists.',
        e,
      );
    }

    if (statusCode == 429) {
      return ValidationFailure(
        'Too many login attempts. Please wait 1 minute and try again.',
        e,
      );
    }

    if (statusCode != null && statusCode >= 500) {
      return PlatformFailure(
        'The server encountered an error ($statusCode). Please try again later.',
        e,
      );
    }

    return PlatformFailure(
      serverMessage ??
          'Network error while signing in. Please check your connection and try again.',
      e,
    );
  }
}