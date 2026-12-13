// DEPRECATED: This file contains legacy mobile-to-Daraja direct integration.
//
// SECURITY NOTICE:
// As of Phase 4A security hardening, Daraja credentials are kept server-side only.
// The active payment flow uses the backend API (/payments/initiate) via PaymentRepositoryImpl.
//
// This file is preserved for reference and potential future backend-proxy implementation.
// Production builds should NOT include this code path.
//
// Migration status:
// - Mobile payment initiation now goes through authenticated backend API
// - Daraja credentials read from .env are no longer used in production flows
// - Remove this file in a future cleanup phase after confirming no dependencies

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../../../core/config/env_config.dart';
import '../../../core/logging/app_logger.dart';

/// RESULT CODES NOTATION:
/// This sealed hierarchy maps M-Pesa Daraja response codes to user-friendly states.
sealed class MpesaPollResult {
  const MpesaPollResult();

  const factory MpesaPollResult.success({
    required String checkoutRequestId,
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

/// Successful payment with receipt details.
class MpesaPollSuccess extends MpesaPollResult {
  final String checkoutRequestId;
  final String? receiptNumber;
  final String? description;

  const MpesaPollSuccess({
    required this.checkoutRequestId,
    this.receiptNumber,
    this.description,
  });
}

/// User cancelled the M-Pesa prompt.
class MpesaPollCancelled extends MpesaPollResult {
  final String message;
  const MpesaPollCancelled(this.message);
}

/// Insufficient funds in M-Pesa account.
class MpesaPollInsufficientFunds extends MpesaPollResult {
  final String message;
  const MpesaPollInsufficientFunds(this.message);
}

/// STK push prompt timed out.
class MpesaPollTimeout extends MpesaPollResult {
  final String message;
  const MpesaPollTimeout(this.message);
}

/// Payment failed for technical reasons.
class MpesaPollFailed extends MpesaPollResult {
  final String message;
  const MpesaPollFailed(this.message);
}

/// Transaction is still being processed.
class MpesaPollPending extends MpesaPollResult {
  final String message;
  const MpesaPollPending(this.message);
}

/// @deprecated Use PaymentRepositoryImpl which calls the backend API.
/// Daraja credentials are server-side only for security.
class MpesaService {
  final EnvConfig _config;
  final Dio _dio;

  /// @deprecated Creates an MpesaService with deprecated direct Daraja integration.
  /// SECURITY: Do not use in production builds.
  MpesaService(this._config, [Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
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

  String _formatTimestamp(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final h = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    final s = date.second.toString().padLeft(2, '0');
    return '$y$m$d$h$min$s';
  }

  /// @deprecated Uses Daraja credentials from .env - SECURITY RISK for production.
  /// Use the backend /payments/initiate endpoint instead.
  Future<String> _getAccessToken() async {
    final consumerKey = _config.consumerKey;
    final consumerSecret = _config.consumerSecret;
    if (consumerKey.isEmpty || consumerSecret.isEmpty) {
      throw Exception(
        'M-Pesa credentials not configured in environment (.env).',
      );
    }

    final basicAuth = base64Encode(utf8.encode('$consumerKey:$consumerSecret'));
    final url =
        '${_config.darajaBaseUrl}/oauth/v1/generate?grant_type=client_credentials';

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        url,
        options: Options(
          headers: {'Authorization': 'Basic $basicAuth'},
          responseType: ResponseType.json,
        ),
      );

      final token = response.data?['access_token']?.toString();
      if (token == null || token.isEmpty) {
        throw Exception('Daraja OAuth response missing access_token.');
      }
      return token;
    } catch (e, st) {
      AppLogger.instance.error('Daraja OAuth authentication failed: $e', e, st);
      throw Exception('Failed to authenticate with Safaricom Daraja: $e');
    }
  }

  /// @deprecated Initiates STK Push directly to Daraja - USE BACKEND API INSTEAD.
  /// Payment initiation should go through the backend for security.
  Future<({String checkoutRequestId, String merchantRequestId, String message})>
  initiateStkPush({
    required String phoneNumber,
    required String taskId,
    double? amount,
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

    final token = await _getAccessToken();
    final now = DateTime.now();
    final timestamp = _formatTimestamp(now);
    final shortcode = _config.shortcode;
    final passkey = _config.passkey;
    var callbackUrl =
        (dotenv.env['MPESA_CALLBACK_URL'] ?? _config.mpesaCallbackUrl).trim();
    final callbackUri = Uri.tryParse(callbackUrl);
    if (callbackUrl.isEmpty ||
        callbackUri == null ||
        callbackUri.scheme != 'https' ||
        callbackUri.host.isEmpty) {
      throw StateError(
        'MPESA_CALLBACK_URL is missing or is not a valid HTTPS URL in .env.',
      );
    }
    if (!callbackUrl.endsWith('/payments/daraja/callback')) {
      final clean = callbackUrl.replaceAll(RegExp(r'/+$'), '');
      callbackUrl = '$clean/payments/daraja/callback';
    }
    final payAmount = (amount ?? _config.paidOverrideAmount).toInt();

    final password = base64Encode(utf8.encode('$shortcode$passkey$timestamp'));

    final cleanTaskId = taskId.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final accountRef = cleanTaskId.length > 10
        ? cleanTaskId.substring(0, 10)
        : cleanTaskId;

    final payload = {
      'BusinessShortCode': shortcode,
      'Password': password,
      'Timestamp': timestamp,
      'TransactionType': 'CustomerPayBillOnline',
      'Amount': payAmount,
      'PartyA': normalizedPhone,
      'PartyB': shortcode,
      'PhoneNumber': normalizedPhone,
      'CallBackURL': callbackUrl,
      'AccountReference': 'OKOA-$accountRef',
      'TransactionDesc': 'OKOA SEM Task Override',
    };

    final url = '${_config.darajaBaseUrl}/mpesa/stkpush/v1/processrequest';

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        url,
        data: payload,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );

      final data = response.data ?? {};
      final checkoutId = data['CheckoutRequestID']?.toString();
      final merchantId = data['MerchantRequestID']?.toString();
      final responseDesc =
          data['ResponseDescription']?.toString() ??
          'STK push sent successfully.';

      if (checkoutId == null || checkoutId.isEmpty) {
        throw Exception(
          data['CustomerMessage']?.toString() ??
              data['errorMessage']?.toString() ??
              'Failed to initiate STK push.',
        );
      }

      return (
        checkoutRequestId: checkoutId,
        merchantRequestId: merchantId ?? '',
        message: responseDesc,
      );
    } catch (e, st) {
      AppLogger.instance.error('STK push dispatch error: $e', e, st);
      if (e is DioException) {
        final errData = e.response?.data;
        if (errData is Map) {
          final desc =
              errData['errorMessage'] ??
              errData['ResponseDescription'] ??
              errData['message'];
          if (desc != null) throw Exception(desc.toString());
        }
      }
      rethrow;
    }
  }

  /// @deprecated Queries Daraja directly - USE BACKEND API INSTEAD.
  Future<MpesaPollResult> queryStkStatus(String checkoutRequestId) async {
    final token = await _getAccessToken();
    final now = DateTime.now();
    final timestamp = _formatTimestamp(now);
    final shortcode = _config.shortcode;
    final passkey = _config.passkey;

    final password = base64Encode(utf8.encode('$shortcode$passkey$timestamp'));

    final url = '${_config.darajaBaseUrl}/mpesa/stkpushquery/v1/query';

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        url,
        data: {
          'BusinessShortCode': shortcode,
          'Password': password,
          'Timestamp': timestamp,
          'CheckoutRequestID': checkoutRequestId,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );

      final data = response.data ?? {};
      final rawResultCode = data['ResultCode'];
      final resultCode = rawResultCode != null
          ? int.tryParse(rawResultCode.toString())
          : null;
      final desc = data['ResultDesc']?.toString() ?? '';

      if (resultCode == 0) {
        return MpesaPollResult.success(
          checkoutRequestId: checkoutRequestId,
          description: desc,
        );
      }

      // Map specific M-Pesa error codes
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
      if (resultCode == 2001) {
        return const MpesaPollResult.failed(
          'Incorrect M-Pesa PIN or invalid initiator information.',
        );
      }
      if (resultCode == 1037) {
        return const MpesaPollResult.failed(
          'M-Pesa prompt timed out. Could not reach user phone.',
        );
      }

      return MpesaPollResult.failed(
        desc.isNotEmpty ? desc : 'Payment failed with code $resultCode.',
      );
    } catch (e) {
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map) {
          final errCode = data['errorCode']?.toString();
          final errMsg = data['errorMessage']?.toString() ?? '';
          if (errCode == '500.001.1001' ||
              errMsg.toLowerCase().contains('transaction is being processed')) {
            return const MpesaPollResult.pending('Waiting for M-Pesa PIN...');
          }
        }
      }
      return const MpesaPollResult.pending('Waiting for M-Pesa PIN...');
    }
  }
}

/// Provider for [MpesaService].
/// DEPRECATED: Use paymentRepositoryProvider instead, which calls the backend API.
final mpesaServiceProvider = FutureProvider<MpesaService>((ref) async {
  final config = await ref.watch(envConfigProvider.future);
  AppLogger.instance.warning(
    'mpesaServiceProvider is deprecated. Use paymentRepositoryProvider instead.',
  );
  return MpesaService(config);
});
