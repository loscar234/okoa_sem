import '../../../../core/utilities/result.dart';
import '../entities/payment_transaction.dart';

enum PaidOverrideType { full, partial }

abstract interface class PaymentRepository {
  Future<Result<PaymentTransaction>> initiate({
    required String occurrenceId,
    required String phoneNumber,
    required String idempotencyKey,
    String? taskId,
  });
  Future<Result<PaymentTransaction?>> activeForOccurrence(String occurrenceId);
  Future<Result<PaymentTransaction>> refresh(String transactionId);
  Future<Result<PaymentTransaction>> get(String transactionId);
  Future<Result<void>> consume({
    required String transactionId,
    required PaidOverrideType type,
    DateTime? newStartTime,
  });
}
