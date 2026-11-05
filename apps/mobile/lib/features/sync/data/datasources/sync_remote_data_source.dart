import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/config/env_config.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/utilities/result.dart';
import '../../../auth/data/remote_auth_repository_impl.dart';
import '../models/sync_request_dto.dart';
import '../models/sync_response_dto.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Contract for communicating with the OKOA SEM backend synchronization API.
abstract class SyncRemoteDataSource {
  Future<Result<SyncResponseDto>> sync(SyncRequestDto request);
}

/// Concrete implementation of [SyncRemoteDataSource] using [Dio] and [FlutterSecureStorage].
class SyncRemoteDataSourceImpl implements SyncRemoteDataSource {
  final Dio _dio;
  final FlutterSecureStorage _secureStorage;

  SyncRemoteDataSourceImpl({
    Dio? dio,
    FlutterSecureStorage? secureStorage,
    String? baseUrl,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl:
                   baseUrl ??
                   dotenv.env['API_BASE_URL'] ??
                   RemoteAuthRepositoryImpl.defaultBaseUrl,
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 15),
               headers: {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           ),
       _secureStorage = secureStorage ?? const FlutterSecureStorage();

  @override
  Future<Result<SyncResponseDto>> sync(SyncRequestDto request) async {
    try {
      final token = await _secureStorage.read(
        key: RemoteAuthRepositoryImpl.accessTokenKey,
      );

      if (token == null || token.isEmpty) {
        return const Result.failure(
          AuthFailure('Authentication token not found. Please log in.'),
        );
      }

      final response = await _dio.post<Map<String, dynamic>>(
        '/sync',
        data: request.toJson(),
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      final data = response.data;
      if (response.statusCode == 200 && data != null) {
        final dto = SyncResponseDto.fromJson(data);
        return Result.success(dto);
      }

      return const Result.failure(
        PlatformFailure('Unexpected server response during synchronization.'),
      );
    } on DioException catch (e, st) {
      AppLogger.instance.error('Sync request failed', e, st);
      return Result.failure(_mapDioError(e));
    } catch (e, st) {
      AppLogger.instance.error('Unexpected error during sync request', e, st);
      return Result.failure(PlatformFailure(e.toString(), e));
    }
  }

  Failure _mapDioError(DioException e) {
    final statusCode = e.response?.statusCode;
    final responseData = e.response?.data;

    String? serverMessage;
    if (responseData is Map<String, dynamic>) {
      final msg = responseData['message'];
      if (msg is String) {
        serverMessage = msg;
      } else if (msg is List) {
        serverMessage = msg.join(', ');
      }
    }

    if (statusCode == 401) {
      return AuthFailure(
        serverMessage ?? 'Session expired or invalid credentials.',
        e,
      );
    }

    if (statusCode == 400) {
      return ValidationFailure(
        serverMessage ?? 'Malformed sync mutation payload.',
        e,
      );
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError ||
        (statusCode != null && statusCode >= 500)) {
      return NetworkFailure(
        serverMessage ??
            'Unable to reach synchronization service. Server may be offline.',
        e,
      );
    }

    return PlatformFailure(
      serverMessage ?? e.message ?? 'An unexpected network failure occurred.',
      e,
    );
  }
}
