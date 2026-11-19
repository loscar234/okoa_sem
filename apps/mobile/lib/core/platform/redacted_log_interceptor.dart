import 'dart:convert';

import 'package:dio/dio.dart';

import '../logging/app_logger.dart';

/// Dio interceptor providing structured network diagnostic traces while strictly
/// redacting credentials, tokens, passwords, and sensitive authentication payloads.
class RedactedLogInterceptor extends Interceptor {
  static const Set<String> _sensitiveKeys = {
    'password',
    'code',
    'newpassword',
    'new_password',
    'refreshtoken',
    'refresh_token',
    'accesstoken',
    'access_token',
    'token',
    'secret',
  };

  static const Set<String> _sensitiveHeaders = {
    'authorization',
    'proxy-authorization',
    'cookie',
    'set-cookie',
    'x-csrf-token',
  };

  final void Function(String message)? logPrint;

  const RedactedLogInterceptor({this.logPrint});

  void _print(String message) {
    if (logPrint != null) {
      logPrint!(message);
    } else {
      AppLogger.instance.info(message);
    }
  }

  dynamic _sanitize(dynamic data) {
    if (data is Map) {
      final sanitized = <String, dynamic>{};
      for (final entry in data.entries) {
        final keyStr = entry.key.toString().toLowerCase();
        if (_sensitiveKeys.contains(keyStr)) {
          sanitized[entry.key.toString()] = '[REDACTED]';
        } else if (entry.value is Map ||
            entry.value is List ||
            entry.value is String) {
          sanitized[entry.key.toString()] = _sanitize(entry.value);
        } else {
          sanitized[entry.key.toString()] = entry.value;
        }
      }
      return sanitized;
    } else if (data is List) {
      return data.map(_sanitize).toList();
    } else if (data is String) {
      final trimmed = data.trim();
      if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
          (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
        try {
          final decoded = jsonDecode(trimmed);
          return _sanitize(decoded);
        } catch (_) {
          return AppLogger.sanitize(data);
        }
      }
      return AppLogger.sanitize(data);
    }
    return data;
  }

  Map<String, dynamic> _sanitizeHeaders(Map<String, dynamic> headers) {
    final sanitized = <String, dynamic>{};
    for (final entry in headers.entries) {
      final lowerKey = entry.key.toLowerCase();
      if (lowerKey == 'authorization') {
        sanitized[entry.key] = 'Bearer [REDACTED]';
      } else if (_sensitiveHeaders.contains(lowerKey)) {
        sanitized[entry.key] = '[REDACTED]';
      } else {
        sanitized[entry.key] = entry.value;
      }
    }
    return sanitized;
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final sanitizedHeaders = _sanitizeHeaders(options.headers);
    final sanitizedData = _sanitize(options.data);
    _print('--> ${options.method} ${options.uri}');
    _print('Headers: $sanitizedHeaders');
    if (sanitizedData != null) {
      _print('Body: $sanitizedData');
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final sanitizedData = _sanitize(response.data);
    _print('<-- ${response.statusCode} ${response.requestOptions.uri}');
    if (sanitizedData != null) {
      _print('Response: $sanitizedData');
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _print(
      '<-- Error: ${err.type} [${err.response?.statusCode}] ${err.requestOptions.uri}',
    );
    if (err.response?.data != null) {
      final sanitizedData = _sanitize(err.response?.data);
      _print('Error Data: $sanitizedData');
    }
    handler.next(err);
  }
}
