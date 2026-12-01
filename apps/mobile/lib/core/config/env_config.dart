import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';

/// Configuration service that loads non-sensitive mobile configuration
/// from the `.env` asset or local file.
///
/// Payment operations and Daraja credentials are handled exclusively by the backend.
/// The mobile app does not have access to Daraja credentials.
class EnvConfig {
  final Map<String, String> _envVars = {};
  bool _initialized = false;

  /// Initializes environment configuration from the bundled `.env` asset or
  /// the local `.env` file used by development tooling.
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      if (!dotenv.isInitialized) {
        await dotenv.load(fileName: 'assets/.env', isOptional: true);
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

  String get apiBaseUrl =>
      dotenv.env['API_BASE_URL'] ??
      _envVars['API_BASE_URL'] ??
      'http://192.168.1.108:3000';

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
