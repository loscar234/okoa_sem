import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/config/env_config.dart';
import 'package:mobile/features/payments/data/mpesa_service.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

class TestMpesaService extends MpesaService {
  TestMpesaService(super.config, super.dio);

  @override
  Future<bool> hasInternetConnection() async => true;
}

void main() {
  late MockDio dio;
  late TestMpesaService service;

  setUp(() {
    dio = MockDio();
    service = TestMpesaService(EnvConfig(), dio);
  });

  test('initiates through the backend payment transaction endpoint', () async {
    when(
      () => dio.post<Map<String, dynamic>>(
        '/payments/initiate',
        data: any(named: 'data'),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/payments/initiate'),
        statusCode: 202,
        data: {
          'id': 'transaction-123',
          'occurrenceId': 'occurrence-123',
          'amount': 20,
          'status': 'PENDING_USER_INPUT',
          'phoneNumber': '254712345678',
          'checkoutRequestId': 'checkout-123',
          'merchantRequestId': 'merchant-123',
          'resultDescription': 'STK request sent.',
        },
      ),
    );

    final result = await service.initiateStkPush(
      occurrenceId: 'occurrence-123',
      phoneNumber: '0712345678',
      idempotencyKey: 'attempt-123',
      taskId: 'task-123',
    );

    expect(result.transactionId, 'transaction-123');
    expect(result.checkoutRequestId, 'checkout-123');
    expect(result.merchantRequestId, 'merchant-123');
    final payload =
        verify(
              () => dio.post<Map<String, dynamic>>(
                '/payments/initiate',
                data: captureAny(named: 'data'),
                options: any(named: 'options'),
              ),
            ).captured.single
            as Map<String, dynamic>;
    expect(payload, {
      'phoneNumber': '254712345678',
      'occurrenceId': 'occurrence-123',
      'idempotencyKey': 'attempt-123',
      'taskId': 'task-123',
    });
  });

  test(
    'refreshes by backend transaction ID and maps a confirmed payment',
    () async {
      when(
        () =>
            dio.post<Map<String, dynamic>>('/payments/transaction-123/refresh'),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(
            path: '/payments/transaction-123/refresh',
          ),
          statusCode: 200,
          data: {
            'id': 'transaction-123',
            'status': 'PAID_AVAILABLE',
            'checkoutRequestId': 'checkout-123',
            'mpesaReceiptNumber': 'receipt-123',
            'resultDescription': 'Payment confirmed successfully.',
          },
        ),
      );

      final result = await service.queryStkStatus('transaction-123');

      expect(result, isA<MpesaPollSuccess>());
      final success = result as MpesaPollSuccess;
      expect(success.transactionId, 'transaction-123');
      expect(success.checkoutRequestId, 'checkout-123');
      expect(success.receiptNumber, 'receipt-123');
    },
  );
}
