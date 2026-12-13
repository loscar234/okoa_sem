import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../logging/app_logger.dart';

/// Dio interceptor responsible for:
/// 1. Attaching `Bearer <accessToken>` headers to outgoing authenticated requests without logging secrets.
/// 2. Intercepting `401 Unauthorized` responses and performing silent token refresh via `/auth/refresh`.
/// 3. Invalidating local sessions and purging secure storage upon refresh failure.
///
/// Single-flight refresh coordination:
/// - A shared [Completer] caches the in-flight refresh operation.
/// - Multiple concurrent 401s await the same refresh Future.
/// - On success, all waiters retry with the newly persisted access token.
/// - On failure, all waiters receive the error; credentials purged once.
class AuthInterceptor extends QueuedInterceptor {
  final Dio dio;
  final Dio refreshDio;
  final FlutterSecureStorage secureStorage;
  final VoidCallback? onSessionExpired;

  static const String accessTokenKey = 'auth_access_token';
  static const String refreshTokenKey = 'auth_refresh_token';
  static const String userProfileKey = 'auth_user_profile';

  static const List<String> _publicPaths = [
    '/auth/login',
    '/auth/register',
    '/auth/refresh',
  ];

  // Shared single-flight refresh state
  Completer<Map<String, String>>? _refreshCompleter;
  bool _refreshInProgress = false;

  AuthInterceptor({
    required this.dio,
    required this.secureStorage,
    Dio? refreshDio,
    VoidCallback? onSessionExpired,
  }) : refreshDio =
           refreshDio ??
           Dio(
             BaseOptions(
               baseUrl: dio.options.baseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 10),
               headers: {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           ),
       onSessionExpired = onSessionExpired;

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

    if (is401 && !isRefreshRoute && !isRetry) {
      AppLogger.instance.warning(
        'AuthInterceptor: 401 Unauthorized on ${err.requestOptions.path}. Attempting silent refresh...',
      );

      // Single-flight coordination: get or create the shared refresh future
      final refreshFuture = _getOrCreateRefreshFuture();

      try {
        final tokens = await refreshFuture;
        final newAccessToken = tokens['accessToken']!;
        final newRefreshToken = tokens['refreshToken'];

        // Retry the original request with the fresh token
        final retryOptions = err.requestOptions;
        retryOptions.headers['Authorization'] = 'Bearer $newAccessToken';
        retryOptions.extra['isRetry'] = true;

        final retryResponse = await refreshDio.fetch<dynamic>(retryOptions);
        return handler.resolve(retryResponse);
      } catch (refreshError, st) {
        // Refresh failed - error already handled in _executeRefresh
        AppLogger.instance.error(
          'AuthInterceptor: Silent refresh failed. Original request will fail.',
          refreshError,
          st,
        );
        // The refresh future already purged credentials and called onSessionExpired
        // Just pass the original error through
      }
    }

    handler.next(err);
  }

  /// Gets or creates the shared single-flight refresh future.
  /// Multiple concurrent callers will await the same refresh operation.
  /// Uses a lock-free atomic check-and-set pattern to prevent race conditions.
  Future<Map<String, String>> _getOrCreateRefreshFuture() {
    // Fast path: if refresh already in progress, return existing future
    if (_refreshInProgress && _refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    // Slow path: atomically claim the refresh slot
    // Only the first caller sets _refreshInProgress = true and creates the completer
    if (!_refreshInProgress) {
      _refreshInProgress = true;
      _refreshCompleter = Completer<Map<String, String>>();
      _executeRefresh();
    }

    // If another caller raced us, they'll have set _refreshInProgress and created completer
    // Wait for their completer (this handles the tiny race window)
    return _refreshCompleter!.future;
  }

  /// Executes the actual refresh HTTP request and completes the shared completer.
  /// Ensures credentials are persisted before completing, and cleans up state.
  Future<void> _executeRefresh() async {
    try {
      final refreshToken = await secureStorage.read(key: refreshTokenKey);

      if (refreshToken == null || refreshToken.isEmpty) {
        throw StateError('No refresh token available');
      }

      final refreshResponse = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );

      final data = refreshResponse.data;
      if (refreshResponse.statusCode != 200 || data == null) {
        throw DioException(
          requestOptions: RequestOptions(path: '/auth/refresh'),
          response: refreshResponse,
        );
      }

      final newAccessToken = data['accessToken'] as String?;
      final newRefreshToken = data['refreshToken'] as String?;

      if (newAccessToken == null || newAccessToken.isEmpty) {
        throw StateError('Empty access token in refresh response');
      }

      // Persist both tokens before completing the future
      await secureStorage.write(key: accessTokenKey, value: newAccessToken);
      if (newRefreshToken != null && newRefreshToken.isNotEmpty) {
        await secureStorage.write(key: refreshTokenKey, value: newRefreshToken);
      }

      AppLogger.instance.info(
        'AuthInterceptor: Silent token refresh succeeded. Completing waiters...',
      );

      // Complete all waiters with the new tokens
      _refreshCompleter?.complete({
        'accessToken': newAccessToken,
        'refreshToken': newRefreshToken ?? '',
      });
    } catch (refreshError, st) {
      AppLogger.instance.error(
        'AuthInterceptor: Silent refresh failed. Purging local credentials.',
        refreshError,
        st,
      );

      // Purge credentials on failure
      await _purgeCredentials();
      onSessionExpired?.call();

      // Complete all waiters with the error
      _refreshCompleter?.completeError(refreshError, st);
    } finally {
      // Clear shared state for next refresh cycle
      _refreshInProgress = false;
      _refreshCompleter = null;
    }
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
