import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';

/// Configuration service that parses M-Pesa / Safaricom Daraja credentials
/// from the `.env` asset or local file without hardcoding secrets.
///
/// Callback URL access belongs to [MpesaService] so presentation code never
/// receives or displays the endpoint.
class EnvConfig {
  final Map<String, String> _envVars = {};
  bool _initialized = false;

  /// Initializes environment configuration from the bundled `.env` asset or
  /// the local `.env` file used by development tooling.
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      String content = '';
      try {
        content = await rootBundle.loadString('assets/.env');
      } catch (_) {
        final localFile = File('.env');
        if (await localFile.exists()) {
          content = await localFile.readAsString();
        }
      }

      if (content.isNotEmpty) {
        for (final line in const LineSplitter().convert(content)) {
          final trimmed = line.trim();
          if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
          final separatorIndex = trimmed.indexOf('=');
          if (separatorIndex <= 0) continue;

          final key = trimmed.substring(0, separatorIndex).trim();
          var value = trimmed.substring(separatorIndex + 1).trim();
          if ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'"))) {
            value = value.substring(1, value.length - 1);
          }
          _envVars[key] = value;
        }
      }
      _initialized = true;
    } catch (e, st) {
      AppLogger.instance.error('Failed to load .env configuration: $e', e, st);
    }
  }

  String get darajaBaseUrl =>
      _envVars['DARAJA_BASE_URL'] ?? 'https://sandbox.safaricom.co.ke';

  String get consumerKey => _envVars['DARAJA_CONSUMER_KEY'] ?? '';

  String get consumerSecret => _envVars['DARAJA_CONSUMER_SECRET'] ?? '';

  String get shortcode => _envVars['DARAJA_SHORTCODE'] ?? '174379';

  String get passkey => _envVars['DARAJA_PASSKEY'] ?? '';

  double get paidOverrideAmount =>
      double.tryParse(_envVars['PAID_OVERRIDE_AMOUNT_KES'] ?? '20') ?? 20.0;
}

/// Provider exposing the asynchronous [EnvConfig] service.
final envConfigProvider = FutureProvider<EnvConfig>((ref) async {
  final config = EnvConfig();
  await config.initialize();
  return config;
});
