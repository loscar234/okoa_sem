enum PaymentStatus {
  dispatching,
  pendingUserInput,
  pendingGatewayVerification,
  pendingPaymentEvidence,
  paidAvailable,
  consumed,
  failed,
  dispatchUncertain,
}

PaymentStatus paymentStatusFromJson(Object? value) => switch (value) {
  'DISPATCHING' => PaymentStatus.dispatching,
  'PENDING_USER_INPUT' => PaymentStatus.pendingUserInput,
  'PENDING_GATEWAY_VERIFICATION' => PaymentStatus.pendingGatewayVerification,
  'PENDING_PAYMENT_EVIDENCE' => PaymentStatus.pendingPaymentEvidence,
  'PAID_AVAILABLE' => PaymentStatus.paidAvailable,
  'CONSUMED' => PaymentStatus.consumed,
  'FAILED' => PaymentStatus.failed,
  'DISPATCH_UNCERTAIN' => PaymentStatus.dispatchUncertain,
  _ => PaymentStatus.dispatchUncertain,
};

class PaymentTransaction {
  final String id;
  final String occurrenceId;
  final double amount;
  final PaymentStatus status;
  final String phoneNumber;
  final String? resultDescription;
  final String? receiptNumber;
  final DateTime? partialStartTime;
  final DateTime? consumedAt;
  const PaymentTransaction({
    required this.id,
    required this.occurrenceId,
    required this.amount,
    required this.status,
    required this.phoneNumber,
    this.resultDescription,
    this.receiptNumber,
    this.partialStartTime,
    this.consumedAt,
  });

  factory PaymentTransaction.fromJson(Map<String, dynamic> json) =>
      PaymentTransaction(
        id: json['id'] as String,
        occurrenceId: json['occurrenceId'] as String,
        amount: (json['amount'] as num).toDouble(),
        status: paymentStatusFromJson(json['status']),
        phoneNumber: json['phoneNumber'] as String? ?? '',
        resultDescription: json['resultDescription'] as String?,
        receiptNumber: json['mpesaReceiptNumber'] as String?,
        partialStartTime: json['partialStartTime'] == null
            ? null
            : DateTime.parse(json['partialStartTime'] as String),
        consumedAt: json['consumedAt'] == null
            ? null
            : DateTime.parse(json['consumedAt'] as String),
      );
}
