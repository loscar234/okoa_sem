import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../config/api_config.dart';
import '../platform/auth_interceptor.dart';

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
  final baseUrl = resolveApiBaseUrl();
  final secureStorage = ref.watch(secureStorageProvider);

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

  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      secureStorage: secureStorage,
      onSessionExpired: () {
        ref.read(authControllerProvider.notifier).handleSessionExpired();
      },
    ),
  );

  // Add logging interceptor in debug mode only
  if (!const bool.fromEnvironment('dart.vm.product')) {
    dio.interceptors.add(
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        error: true,
        requestHeader: true,
      ),
    );
  }

  return dio;
});
