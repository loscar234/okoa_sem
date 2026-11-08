import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/payments/domain/entities/payment_transaction.dart';
import 'package:mobile/features/payments/domain/repositories/payment_repository.dart';
import 'package:mobile/features/payments/presentation/payment_controller.dart';
import 'package:mocktail/mocktail.dart';

class MockPaymentRepository extends Mock implements PaymentRepository {}

void main() {
  late MockPaymentRepository mockPaymentRepository;
  late ProviderContainer container;

  const samplePendingTransaction = PaymentTransaction(
    id: 'tx-123',
    occurrenceId: 'occ-456',
    amount: 20.0,
    status: PaymentStatus.pendingUserInput,
    phoneNumber: '254712345678',
    resultDescription: 'M-Pesa request sent.',
  );

  const samplePaidTransaction = PaymentTransaction(
    id: 'tx-123',
    occurrenceId: 'occ-456',
    amount: 20.0,
    status: PaymentStatus.paidAvailable,
    phoneNumber: '254712345678',
    resultDescription: 'Payment confirmed successfully.',
    receiptNumber: 'QWE123RTY',
  );

  const sampleFailedTransaction = PaymentTransaction(
    id: 'tx-123',
    occurrenceId: 'occ-456',
    amount: 20.0,
    status: PaymentStatus.failed,
    phoneNumber: '254712345678',
    resultDescription: 'Incorrect M-Pesa PIN or invalid initiator information.',
  );

  setUp(() {
    mockPaymentRepository = MockPaymentRepository();
    container = ProviderContainer(
      overrides: [
        paymentRepositoryProvider.overrideWithValue(mockPaymentRepository),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  group('PaymentController Unit Tests', () {
    test('initial state is PaymentIdle', () {
      final state = container.read(paymentControllerProvider);
      expect(state, isA<PaymentIdle>());
    });

    test(
      'initiate updates state to PaymentPending when initiation succeeds',
      () async {
        when(
          () => mockPaymentRepository.initiate(
            occurrenceId: any(named: 'occurrenceId'),
            phoneNumber: any(named: 'phoneNumber'),
            idempotencyKey: any(named: 'idempotencyKey'),
            taskId: any(named: 'taskId'),
          ),
        ).thenAnswer(
          (_) async => const Result.success(samplePendingTransaction),
        );

        await container
            .read(paymentControllerProvider.notifier)
            .initiate(occurrenceId: 'occ-456', phoneNumber: '0712345678');

        final state = container.read(paymentControllerProvider);
        expect(state, isA<PaymentPending>());
        final pendingState = state as PaymentPending;
        expect(pendingState.transaction.id, equals('tx-123'));
        expect(
          pendingState.transaction.status,
          equals(PaymentStatus.pendingUserInput),
        );
      },
    );

    test(
      'initiate updates state to PaymentFailed when initiation fails',
      () async {
        when(
          () => mockPaymentRepository.initiate(
            occurrenceId: any(named: 'occurrenceId'),
            phoneNumber: any(named: 'phoneNumber'),
            idempotencyKey: any(named: 'idempotencyKey'),
            taskId: any(named: 'taskId'),
          ),
        ).thenAnswer(
          (_) async =>
              const Result.failure(NetworkFailure('Service unreachable')),
        );

        await container
            .read(paymentControllerProvider.notifier)
            .initiate(occurrenceId: 'occ-456', phoneNumber: '0712345678');

        final state = container.read(paymentControllerProvider);
        expect(state, isA<PaymentFailed>());
        expect((state as PaymentFailed).message, equals('Service unreachable'));
      },
    );

    test('refreshStatus transitions from PaymentPending to PaymentPaidAvailable upon success', () async {
      when(
        () => mockPaymentRepository.initiate(
          occurrenceId: any(named: 'occurrenceId'),
          phoneNumber: any(named: 'phoneNumber'),
          idempotencyKey: any(named: 'idempotencyKey'),
          taskId: any(named: 'taskId'),
        ),
      ).thenAnswer((_) async => const Result.success(samplePendingTransaction));

      when(() => mockPaymentRepository.refresh('tx-123'))
          .thenAnswer((_) async => const Result.success(samplePaidTransaction));

      await container
          .read(paymentControllerProvider.notifier)
          .initiate(occurrenceId: 'occ-456', phoneNumber: '0712345678');

      await container.read(paymentControllerProvider.notifier).refreshStatus();

      final state = container.read(paymentControllerProvider);
      expect(state, isA<PaymentPaidAvailable>());
      final paidState = state as PaymentPaidAvailable;
      expect(paidState.transaction.receiptNumber, equals('QWE123RTY'));
    });

    test('refreshStatus transitions from PaymentPending to PaymentFailed upon wrong PIN or cancellation', () async {
      when(
        () => mockPaymentRepository.initiate(
          occurrenceId: any(named: 'occurrenceId'),
          phoneNumber: any(named: 'phoneNumber'),
          idempotencyKey: any(named: 'idempotencyKey'),
          taskId: any(named: 'taskId'),
        ),
      ).thenAnswer((_) async => const Result.success(samplePendingTransaction));

      when(
        () => mockPaymentRepository.refresh('tx-123'),
      ).thenAnswer((_) async => const Result.success(sampleFailedTransaction));

      await container
          .read(paymentControllerProvider.notifier)
          .initiate(occurrenceId: 'occ-456', phoneNumber: '0712345678');

      await container.read(paymentControllerProvider.notifier).refreshStatus();

      final state = container.read(paymentControllerProvider);
      expect(state, isA<PaymentFailed>());
      expect(
        (state as PaymentFailed).message,
        contains('Incorrect M-Pesa PIN'),
      );
    });

    test('reset clears transaction and returns to PaymentIdle', () async {
      when(
        () => mockPaymentRepository.initiate(
          occurrenceId: any(named: 'occurrenceId'),
          phoneNumber: any(named: 'phoneNumber'),
          idempotencyKey: any(named: 'idempotencyKey'),
          taskId: any(named: 'taskId'),
        ),
      ).thenAnswer((_) async => const Result.success(samplePendingTransaction));

      await container
          .read(paymentControllerProvider.notifier)
          .initiate(occurrenceId: 'occ-456', phoneNumber: '0712345678');

      expect(container.read(paymentControllerProvider), isA<PaymentPending>());

      container.read(paymentControllerProvider.notifier).reset();
      expect(container.read(paymentControllerProvider), isA<PaymentIdle>());
    });
  });
}
