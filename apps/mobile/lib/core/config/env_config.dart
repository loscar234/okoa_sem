import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';

/// Configuration service for OKOA SEM mobile application.
///
/// API Base URL is the primary configuration for backend connectivity.
/// Daraja/M-Pesa credentials are kept on the backend server only.
/// This class does NOT expose any payment gateway secrets to the mobile client.
class EnvConfig {
  final Map<String, String> _envVars = {};
  bool _initialized = false;

  /// Initializes environment configuration from the bundled `.env` asset or
  /// the local `.env` file used by development tooling.
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      if (!dotenv.isInitialized) {
        try {
          await dotenv.load(fileName: 'assets/.env');
        } catch (_) {}
      }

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

  /// Gets the API base URL with validation.
  ///
  /// For production builds, this MUST be a valid HTTPS URL.
  /// Development uses http://localhost or LAN addresses for local testing.
  String get apiBaseUrl {
    final url = dotenv.env['API_BASE_URL'] ?? _envVars['API_BASE_URL'];

    if (url == null || url.isEmpty) {
      // Default fallback for development - should be overridden
      return 'http://localhost:3000';
    }

    return url;
  }

  
  /// Gets the M-Pesa callback URL for local development.
  /// Note: This is used for development/testing only. Production callbacks
  /// are configured via the backend API.
  @Deprecated('Daraja credentials are server-side only')
  String get darajaBaseUrl =>
      dotenv.env['DARAJA_BASE_URL'] ??
      _envVars['DARAJA_BASE_URL'] ??
      'https://sandbox.safaricom.co.ke';

  /// Gets the Daraja consumer key.
  ///
  /// **SECURITY WARNING**: This should be kept server-side and NOT used
  /// in production mobile builds.
  @Deprecated('Daraja authentication is server-side only')
  String get consumerKey =>
      dotenv.env['DARAJA_CONSUMER_KEY'] ??
      _envVars['DARAJA_CONSUMER_KEY'] ??
      '';

  /// Gets the Daraja consumer secret.
  ///
  /// **SECURITY WARNING**: This should be kept server-side and NOT used
  /// in production mobile builds.
  @Deprecated('Daraja authentication is server-side only')
  String get consumerSecret =>
      dotenv.env['DARAJA_CONSUMER_SECRET'] ??
      _envVars['DARAJA_CONSUMER_SECRET'] ??
      '';

  /// Gets the Daraja shortcode.
  ///
  /// **SECURITY WARNING**: This should be kept server-side and NOT used
  /// in production mobile builds.
  @Deprecated('Daraja credentials are server-side only')
  String get shortcode =>
      dotenv.env['DARAJA_SHORTCODE'] ??
      _envVars['DARAJA_SHORTCODE'] ??
      '174379';

  /// Gets the Daraja passkey.
  ///
  /// **SECURITY WARNING**: This should be kept server-side and NOT used
  /// in production mobile builds.
  @Deprecated('Daraja authentication is server-side only')
  String get passkey =>
      dotenv.env['DARAJA_PASSKEY'] ?? _envVars['DARAJA_PASSKEY'] ?? '';

  /// Gets the M-Pesa callback URL for development testing.
  ///
  /// **SECURITY WARNING**: Production callback URLs should be configured
  /// on the backend server only.
  @Deprecated('Daraja callback URL is server-side only')
  String get mpesaCallbackUrl =>
      dotenv.env['MPESA_CALLBACK_URL'] ??
      _envVars['MPESA_CALLBACK_URL'] ??
      'https://example.invalid';

  double get paidOverrideAmount =>
      double.tryParse(
        dotenv.env['PAID_OVERRIDE_AMOUNT_KES'] ??
            _envVars['PAID_OVERRIDE_AMOUNT_KES'] ??
            '20',
      ) ??
      20.0;
}

/// Provider exposing the asynchronous [EnvConfig] service.
final envConfigProvider = FutureProvider<EnvConfig>((ref) async {
  final config = EnvConfig();
  await config.initialize();
  return config;
});
