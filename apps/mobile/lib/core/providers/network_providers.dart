import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../platform/auth_interceptor.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Provider for the encrypted [FlutterSecureStorage] instance configured with
/// device-agnostic encrypted shared preferences for robust Android compatibility.
final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
  );
});

/// Provider for the application's configured [Dio] client with [AuthInterceptor]
/// and detailed [LogInterceptor] for deep network diagnostic traces.
final dioProvider = Provider<Dio>((ref) {
  final baseUrl = dotenv.isInitialized
      ? (dotenv.env['API_BASE_URL'] ?? AuthInterceptor.defaultBaseUrl)
      : AuthInterceptor.defaultBaseUrl;

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  final secureStorage = ref.watch(secureStorageProvider);

  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      secureStorage: secureStorage,
      baseUrl: baseUrl,
      onSessionExpired: () {
        ref.read(authControllerProvider.notifier).handleSessionExpired();
      },
    ),
  );

  dio.interceptors.add(
    LogInterceptor(
      requestBody: true,
      responseBody: true,
      error: true,
      requestHeader: true,
    ),
  );

  return dio;
});
