import 'package:dio/dio.dart';

import '../../../core/errors/failures.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/utilities/result.dart';
import '../domain/entities/payment_transaction.dart';
import '../domain/repositories/payment_repository.dart';

class PaymentRepositoryImpl implements PaymentRepository {
  final Dio _dio;
  const PaymentRepositoryImpl(this._dio);

  @override
  Future<Result<PaymentTransaction>> initiate({
    required String occurrenceId,
    required String phoneNumber,
    required String idempotencyKey,
    String? taskId,
  }) => _request(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/payments/initiate',
      data: {
        'occurrenceId': occurrenceId,
        'phoneNumber': phoneNumber,
        'idempotencyKey': idempotencyKey,
        'taskId': ?taskId,
      },
    );
    return PaymentTransaction.fromJson(response.data!);
  });

  @override
  Future<Result<PaymentTransaction?>> activeForOccurrence(
    String occurrenceId,
  ) => _request(() async {
    final response = await _dio.get<Map<String, dynamic>?>(
      '/payments/occurrences/$occurrenceId/active',
    );
    return response.data == null
        ? null
        : PaymentTransaction.fromJson(response.data!);
  });

  @override
  Future<Result<PaymentTransaction>> refresh(String transactionId) =>
      _request(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/payments/$transactionId/refresh',
        );
        return PaymentTransaction.fromJson(response.data!);
      });

  @override
  Future<Result<PaymentTransaction>> get(String transactionId) =>
      _request(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/payments/$transactionId',
        );
        return PaymentTransaction.fromJson(response.data!);
      });

  @override
  Future<Result<void>> consume({
    required String transactionId,
    required PaidOverrideType type,
    DateTime? newStartTime,
  }) => _request<void>(() async {
    await _dio.post<Map<String, dynamic>>(
      '/payments/$transactionId/consume',
      data: {
        'overrideType': type == PaidOverrideType.full ? 'FULL' : 'PARTIAL',
        if (newStartTime != null)
          'newStartTime': newStartTime.toUtc().toIso8601String(),
      },
    );
    return;
  });

  Future<Result<T>> _request<T>(Future<T> Function() action) async {
    try {
      return Result.success(await action());
    } on DioException catch (error, stack) {
      AppLogger.instance.error('Payment request failed', error, stack);
      final status = error.response?.statusCode;
      final body = error.response?.data;
      final message = body is Map<String, dynamic> && body['message'] is String
          ? body['message'] as String
          : null;
      if (status == 401) {
        return Result.failure(
          AuthFailure(message ?? 'Your session has expired.', error),
        );
      }
      if (status == 409) {
        return Result.failure(
          ValidationFailure(
            message ?? 'This payment action conflicts with the current transaction state.',
            error,
          ),
        );
      }
      if (status == 400) {
        return Result.failure(
          ValidationFailure(
            message ?? 'Payment details were not accepted.',
            error,
          ),
        );
      }
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          (status != null && status >= 500)) {
        return Result.failure(
          NetworkFailure(
            message ?? 'Payment service is temporarily unavailable.',
            error,
          ),
        );
      }
      return Result.failure(
        UnexpectedFailure(message ?? 'Payment request failed.', error),
      );
    } catch (error, stack) {
      AppLogger.instance.error('Unexpected payment error', error, stack);
      return Result.failure(
        UnexpectedFailure('Payment request failed.', error),
      );
    }
  }
}
