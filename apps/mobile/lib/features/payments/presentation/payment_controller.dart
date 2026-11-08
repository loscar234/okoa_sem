import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/failures.dart';
import '../../../core/providers/network_providers.dart';
import '../data/payment_repository_impl.dart';
import '../domain/entities/payment_transaction.dart';
import '../domain/repositories/payment_repository.dart';

final paymentRepositoryProvider = Provider<PaymentRepository>(
  (ref) => PaymentRepositoryImpl(ref.watch(dioProvider)),
);

sealed class PaymentState {
  const PaymentState();
}

final class PaymentIdle extends PaymentState {
  const PaymentIdle();
}

final class PaymentBusy extends PaymentState {
  const PaymentBusy();
}

final class PaymentPending extends PaymentState {
  final PaymentTransaction transaction;
  const PaymentPending(this.transaction);
}

final class PaymentPaidAvailable extends PaymentState {
  final PaymentTransaction transaction;
  const PaymentPaidAvailable(this.transaction);
}

final class PaymentStillChecking extends PaymentState {
  final PaymentTransaction transaction;
  const PaymentStillChecking(this.transaction);
}

final class PaymentUncertain extends PaymentState {
  final PaymentTransaction transaction;
  const PaymentUncertain(this.transaction);
}

final class PaymentConsumed extends PaymentState {
  const PaymentConsumed();
}

final class PaymentFailed extends PaymentState {
  final String message;
  const PaymentFailed(this.message);
}

final paymentControllerProvider =
    NotifierProvider<PaymentController, PaymentState>(PaymentController.new);

class PaymentController extends Notifier<PaymentState> {
  Timer? _timer;
  PaymentRepository get _repository => ref.read(paymentRepositoryProvider);
  String? _transactionId;
  String? _idempotencyKey;
  int _generation = 0;
  bool _requestInFlight = false;
  DateTime? _pollingStartedAt;

  @override
  PaymentState build() {
    ref.onDispose(() {
      _generation++;
      _timer?.cancel();
    });
    return const PaymentIdle();
  }

  void reset() {
    _generation++;
    _timer?.cancel();
    _pollingStartedAt = null;
    _idempotencyKey = null;
    _transactionId = null;
    state = const PaymentIdle();
  }

  Future<void> recover(String occurrenceId) async {
    final generation = ++_generation;
    _timer?.cancel();
    _pollingStartedAt = null;
    state = const PaymentBusy();
    final result = await _repository.activeForOccurrence(occurrenceId);
    if (generation != _generation) return;
    result.when(
      onSuccess: (PaymentTransaction? transaction) {
        if (transaction == null) {
          state = const PaymentIdle();
          return;
        }
        _transactionId = transaction.id;
        _evaluate(transaction, generation);
      },
      onFailure: (Failure failure) => state = PaymentFailed(failure.message),
    );
  }

  Future<void> initiate({
    required String occurrenceId,
    required String phoneNumber,
  }) async {
    if (state is PaymentBusy || state is PaymentPending) return;
    final generation = ++_generation;
    _timer?.cancel();
    _pollingStartedAt = null;
    _idempotencyKey ??= const Uuid().v4();
    state = const PaymentBusy();
    final result = await _repository.initiate(
      occurrenceId: occurrenceId,
      phoneNumber: phoneNumber.trim(),
      idempotencyKey: _idempotencyKey!,
    );
    if (generation != _generation) return;
    result.when(
      onSuccess: (PaymentTransaction transaction) {
        _transactionId = transaction.id;
        _evaluate(transaction, generation);
      },
      onFailure: (Failure failure) => state = PaymentFailed(failure.message),
    );
  }

  Future<void> refreshStatus() async {
    final transactionId = _transactionId;
    if (transactionId == null || _requestInFlight) return;
    final generation = _generation;
    _requestInFlight = true;
    final result = await _repository.refresh(transactionId);
    _requestInFlight = false;
    if (generation != _generation) return;
    result.when(
      onSuccess: (PaymentTransaction transaction) =>
          _evaluate(transaction, generation),
      onFailure: (Failure failure) {
        if (state is! PaymentStillChecking && state is! PaymentPending) {
          state = PaymentFailed(failure.message);
        }
      },
    );
  }

  Future<void> consumeFull() => _consume(PaidOverrideType.full);

  Future<void> consumePartial(DateTime startTime) =>
      _consume(PaidOverrideType.partial, startTime);

  Future<void> _consume(PaidOverrideType type, [DateTime? startTime]) async {
    final transactionId = _transactionId;
    if (transactionId == null ||
        state is! PaymentPaidAvailable ||
        _requestInFlight) {
      return;
    }
    final generation = _generation;
    _requestInFlight = true;
    state = const PaymentBusy();
    final result = await _repository.consume(
      transactionId: transactionId,
      type: type,
      newStartTime: startTime,
    );
    _requestInFlight = false;
    if (generation != _generation) return;
    result.when(
      onSuccess: (_) {
        _timer?.cancel();
        _idempotencyKey = null;
        state = const PaymentConsumed();
      },
      onFailure: (Failure failure) => state = PaymentFailed(failure.message),
    );
  }

  void _evaluate(PaymentTransaction transaction, int generation) {
    if (generation != _generation) return;
    _transactionId = transaction.id;
    switch (transaction.status) {
      case PaymentStatus.paidAvailable:
        _timer?.cancel();
        state = PaymentPaidAvailable(transaction);
      case PaymentStatus.failed:
        _timer?.cancel();
        _idempotencyKey = null;
        state = PaymentFailed(
          transaction.resultDescription ?? 'Payment failed.',
        );
      case PaymentStatus.dispatchUncertain:
        _timer?.cancel();
        state = PaymentUncertain(transaction);
      case PaymentStatus.consumed:
        _timer?.cancel();
        _idempotencyKey = null;
        state = const PaymentConsumed();
      case PaymentStatus.dispatching ||
          PaymentStatus.pendingUserInput ||
          PaymentStatus.pendingGatewayVerification ||
          PaymentStatus.pendingPaymentEvidence:
        state = PaymentPending(transaction);
        _startPolling(generation);
    }
  }

  void _startPolling(int generation) {
    if (_timer?.isActive ?? false) return;
    _pollingStartedAt ??= DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (generation != _generation || _requestInFlight) return;
      if (DateTime.now().difference(_pollingStartedAt!).inSeconds >= 60) {
        _timer?.cancel();
        final current = state;
        if (current is PaymentPending) {
          state = PaymentStillChecking(current.transaction);
        }
        return;
      }
      await refreshStatus();
    });
  }
}
