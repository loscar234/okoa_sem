import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../logging/app_logger.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Dio interceptor responsible for:
/// 1. Attaching `Bearer <accessToken>` headers to outgoing authenticated requests without logging secrets.
/// 2. Intercepting `401 Unauthorized` responses and performing silent token refresh via `/auth/refresh`.
/// 3. Invaliding local sessions and purging secure storage upon refresh failure.
class AuthInterceptor extends QueuedInterceptor {
  final Dio dio;
  final Dio refreshDio;
  final FlutterSecureStorage secureStorage;
  final VoidCallback? onSessionExpired;

  // UPDATED IP ADDRESS HERE
  static String get defaultBaseUrl =>
      dotenv.isInitialized
          ? (dotenv.env['API_BASE_URL'] ?? 'http://10.129.134.153:3000')
          : 'http://10.129.134.153:3000';

  static const String accessTokenKey = 'auth_access_token';
  static const String refreshTokenKey = 'auth_refresh_token';
  static const String userProfileKey = 'auth_user_profile';

  static const List<String> _publicPaths = [
    '/auth/login',
    '/auth/register',
    '/auth/refresh',
  ];

  AuthInterceptor({
    required this.dio,
    Dio? refreshDio,
    FlutterSecureStorage? secureStorage,
    String? baseUrl,
    this.onSessionExpired,
  }) : refreshDio =
           refreshDio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl ?? defaultBaseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 10),
               headers: {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           ),
       secureStorage =
           secureStorage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(resetOnError: true),
           );

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final isPublic = _publicPaths.any((path) => options.path.contains(path));

    if (!isPublic && !options.headers.containsKey('Authorization')) {
      final token = await secureStorage.read(key: accessTokenKey);
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
        // Note: Never log token value to preserve secret confidentiality
        AppLogger.instance.info(
          'AuthInterceptor: Attached Bearer token to ${options.method} ${options.path}',
        );
      }
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final is401 = err.response?.statusCode == 401;
    final isRefreshRoute = err.requestOptions.path.contains('/auth/refresh');
    final isRetry = err.requestOptions.extra['isRetry'] == true;

    if (is401) {
      if (!isRefreshRoute && !isRetry) {
        AppLogger.instance.warning(
          'AuthInterceptor: 401 Unauthorized on ${err.requestOptions.path}. Attempting silent refresh...',
        );

        final refreshToken = await secureStorage.read(key: refreshTokenKey);

        if (refreshToken != null && refreshToken.isNotEmpty) {
          try {
            final refreshResponse = await refreshDio.post<Map<String, dynamic>>(
              '/auth/refresh',
              data: {'refreshToken': refreshToken},
            );

            final data = refreshResponse.data;
            if (refreshResponse.statusCode == 200 && data != null) {
              final newAccessToken = data['accessToken'] as String?;
              final newRefreshToken = data['refreshToken'] as String?;

              if (newAccessToken != null && newAccessToken.isNotEmpty) {
                await secureStorage.write(
                  key: accessTokenKey,
                  value: newAccessToken,
                );
                if (newRefreshToken != null && newRefreshToken.isNotEmpty) {
                  await secureStorage.write(
                    key: refreshTokenKey,
                    value: newRefreshToken,
                  );
                }

                AppLogger.instance.info(
                  'AuthInterceptor: Silent token refresh succeeded. Retrying original request...',
                );

                // Prepare and retry original request
                final retryOptions = err.requestOptions;
                retryOptions.headers['Authorization'] =
                    'Bearer $newAccessToken';
                retryOptions.extra['isRetry'] = true;

                final retryResponse = await refreshDio.fetch<dynamic>(
                  retryOptions,
                );
                return handler.resolve(retryResponse);
              }
            }
          } catch (refreshError, st) {
            AppLogger.instance.error(
              'AuthInterceptor: Silent refresh failed. Purging local credentials.',
              refreshError,
              st,
            );
          }
        }
      }

      // If we reach here, it was an unrecoverable 401:
      // (refresh failed, error on /auth/refresh, or already retried)
      await _purgeCredentials();
      onSessionExpired?.call();
    }

    handler.next(err);
  }

  Future<void> _purgeCredentials() async {
    try {
      await secureStorage.delete(key: accessTokenKey);
      await secureStorage.delete(key: refreshTokenKey);
      await secureStorage.delete(key: userProfileKey);
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed purging credentials in interceptor',
        e,
        st,
      );
    }
  }
}
