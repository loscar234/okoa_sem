import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env_config.dart';
import '../../../core/logging/app_logger.dart';

sealed class MpesaPollResult {
  const MpesaPollResult();

  const factory MpesaPollResult.success({
    required String transactionId,
    String? checkoutRequestId,
    String? receiptNumber,
    String? description,
  }) = MpesaPollSuccess;

  const factory MpesaPollResult.cancelled(String message) = MpesaPollCancelled;

  const factory MpesaPollResult.insufficientFunds(String message) =
      MpesaPollInsufficientFunds;

  const factory MpesaPollResult.timeout(String message) = MpesaPollTimeout;

  const factory MpesaPollResult.failed(String message) = MpesaPollFailed;

  const factory MpesaPollResult.pending(String message) = MpesaPollPending;
}

class MpesaPollSuccess extends MpesaPollResult {
  final String transactionId;
  final String? checkoutRequestId;
  final String? receiptNumber;
  final String? description;

  const MpesaPollSuccess({
    required this.transactionId,
    this.checkoutRequestId,
    this.receiptNumber,
    this.description,
  });
}

class MpesaPollCancelled extends MpesaPollResult {
  final String message;
  const MpesaPollCancelled(this.message);
}

class MpesaPollInsufficientFunds extends MpesaPollResult {
  final String message;
  const MpesaPollInsufficientFunds(this.message);
}

class MpesaPollTimeout extends MpesaPollResult {
  final String message;
  const MpesaPollTimeout(this.message);
}

class MpesaPollFailed extends MpesaPollResult {
  final String message;
  const MpesaPollFailed(this.message);
}

class MpesaPollPending extends MpesaPollResult {
  final String message;
  const MpesaPollPending(this.message);
}

/// M-Pesa payment service - delegates all Daraja operations to the backend.
/// The mobile app never communicates directly with Safaricom Daraja.
/// All payment operations are performed through the backend API.
class MpesaService {
  final Dio _dio;

  MpesaService(EnvConfig config, [Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: config.apiBaseUrl,
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            ),
          );

  /// Checks if the physical device currently has an active internet connection.
  Future<bool> hasInternetConnection() async {
    try {
      final lookup = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 4));
      return lookup.isNotEmpty && lookup[0].rawAddress.isNotEmpty;
    } catch (_) {
      try {
        final lookupBackup = await InternetAddress.lookup('safaricom.co.ke')
            .timeout(const Duration(seconds: 4));
        return lookupBackup.isNotEmpty && lookupBackup[0].rawAddress.isNotEmpty;
      } catch (_) {
        return false;
      }
    }
  }

  /// Normalizes any valid Kenyan phone number to 254XXXXXXXXX format.
  String normalizePhoneNumber(String phone) {
    var cleaned = phone.trim().replaceAll(RegExp(r'[\s\-\+]'), '');
    if (cleaned.startsWith('07') || cleaned.startsWith('01')) {
      cleaned = '254${cleaned.substring(1)}';
    } else if (cleaned.startsWith('7') || cleaned.startsWith('1')) {
      if (cleaned.length == 9) {
        cleaned = '254$cleaned';
      }
    }
    return cleaned;
  }

  /// Validates whether the string matches a valid Kenyan mobile number.
  bool isValidKenyanPhoneNumber(String phone) {
    final normalized = normalizePhoneNumber(phone);
    return RegExp(r'^254[17]\d{8}$').hasMatch(normalized);
  }

  /// Initiates an M-Pesa Express (STK Push) prompt via the backend API.
  /// The backend handles all Daraja communication and credential management.
  Future<
    ({
      String transactionId,
      String? checkoutRequestId,
      String? merchantRequestId,
      String message,
    })
  >
  initiateStkPush({
    required String occurrenceId,
    required String phoneNumber,
    required String idempotencyKey,
    String? taskId,
  }) async {
    final isOnline = await hasInternetConnection();
    if (!isOnline) {
      throw const SocketException(
        'No internet connection. Active internet is required for M-Pesa.',
      );
    }

    final normalizedPhone = normalizePhoneNumber(phoneNumber);
    if (!isValidKenyanPhoneNumber(normalizedPhone)) {
      throw const FormatException(
        'Invalid Kenyan mobile number. Expected format: 2547XXXXXXXX or 07XXXXXXXX',
      );
    }

    try {
      final payload = {
        'phoneNumber': normalizePhoneNumber(phoneNumber),
        'occurrenceId': occurrenceId,
        'idempotencyKey': idempotencyKey,
        'taskId': ?taskId,
      };

      final response = await _dio.post<Map<String, dynamic>>(
        '/payments/initiate',
        data: payload,
        options: Options(headers: {'Content-Type': 'application/json'}),
      );

      final data = response.data ?? {};
      final transactionId = data['id']?.toString();
      final checkoutId = data['checkoutRequestId']?.toString();
      final merchantId = data['merchantRequestId']?.toString();
      final responseDesc =
          data['resultDescription']?.toString() ??
          'Payment request sent to the backend.';

      if (transactionId == null || transactionId.isEmpty) {
        throw Exception(
          data['error']?.toString() ??
              data['message']?.toString() ??
              'Payment backend returned no transaction ID.',
        );
      }

      return (
        transactionId: transactionId,
        checkoutRequestId: checkoutId?.isEmpty == true ? null : checkoutId,
        merchantRequestId: merchantId?.isEmpty == true ? null : merchantId,
        message: responseDesc,
      );
    } catch (e, st) {
      AppLogger.instance.error('STK push dispatch error: $e', e, st);
      if (e is DioException) {
        final errData = e.response?.data;
        if (errData is Map) {
          final desc =
              errData['error']?.toString() ??
              errData['message']?.toString() ??
              errData['errorMessage']?.toString();
          if (desc != null) throw Exception(desc.toString());
        }
      }
      rethrow;
    }
  }

  /// Refreshes the payment transaction through the backend.
  Future<MpesaPollResult> queryStkStatus(String transactionId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/payments/${Uri.encodeComponent(transactionId)}/refresh',
      );

      final data = response.data ?? {};
      final status = data['status']?.toString() ?? '';
      final description = data['resultDescription']?.toString() ?? '';
      final resultCode = int.tryParse(data['resultCode']?.toString() ?? '');

      switch (status) {
        case 'PAID_AVAILABLE':
        case 'CONSUMED':
          return MpesaPollResult.success(
            transactionId: transactionId,
            checkoutRequestId: data['checkoutRequestId']?.toString(),
            receiptNumber: data['mpesaReceiptNumber']?.toString(),
            description: description,
          );
        case 'FAILED':
          if (resultCode == 1032) {
            return const MpesaPollResult.cancelled(
              'Transaction cancelled: You cancelled the M-Pesa prompt.',
            );
          }
          if (resultCode == 1) {
            return const MpesaPollResult.insufficientFunds(
              'Insufficient funds: Your M-Pesa account balance is too low for KES 20.',
            );
          }
          if (resultCode == 1037) {
            return const MpesaPollResult.timeout(
              'M-Pesa prompt timed out. Could not reach user phone.',
            );
          }
          return MpesaPollResult.failed(
            description.isEmpty ? 'Payment failed.' : description,
          );
        case 'DISPATCHING':
        case 'PENDING_USER_INPUT':
        case 'PENDING_GATEWAY_VERIFICATION':
        case 'PENDING_PAYMENT_EVIDENCE':
          return MpesaPollResult.pending(
            description.isEmpty ? 'Waiting for M-Pesa PIN...' : description,
          );
        case 'DISPATCH_UNCERTAIN':
          return MpesaPollResult.pending(
            description.isEmpty
                ? 'Payment status is uncertain. Check the transaction before retrying.'
                : description,
          );
        default:
          return MpesaPollResult.failed(
            description.isEmpty
                ? 'Payment status could not be verified.'
                : description,
          );
      }
    } catch (e, st) {
      AppLogger.instance.error('STK status query error: $e', e, st);
      rethrow;
    }
  }
}

/// Provider for [MpesaService].
final mpesaServiceProvider = FutureProvider<MpesaService>((ref) async {
  final config = await ref.watch(envConfigProvider.future);
  return MpesaService(config);
});
