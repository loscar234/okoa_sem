import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/preferences_repository.dart';
import '../../core/logging/app_logger.dart';
import '../../core/providers/repository_providers.dart';

/// Configuration service that securely parses M-Pesa / Safaricom Daraja
/// credentials from the `.env` asset or file without hardcoding secrets,
/// and manages user-configurable ngrok callback URLs.
class EnvConfig {
  static const String _prefNgrokKey = 'daraja_ngrok_callback_url';

  final PreferencesRepository _preferencesRepository;
  final Map<String, String> _envVars = {};
  bool _initialized = false;

  EnvConfig(this._preferencesRepository);

  /// Initializes the environment configuration from `.env` asset or filesystem.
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
        final lines = const LineSplitter().convert(content);
        for (final line in lines) {
          final trimmed = line.trim();
          if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
          final separatorIndex = trimmed.indexOf('=');
          if (separatorIndex > 0) {
            final key = trimmed.substring(0, separatorIndex).trim();
            var val = trimmed.substring(separatorIndex + 1).trim();
            if ((val.startsWith('"') && val.endsWith('"')) ||
                (val.startsWith("'") && val.endsWith("'"))) {
              val = val.substring(1, val.length - 1);
            }
            _envVars[key] = val;
          }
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

  /// Returns the current ngrok base URL, checking user preferences first.
  Future<String?> getNgrokUrl() async {
    final custom = await _preferencesRepository.getString(_prefNgrokKey);
    if (custom != null && custom.trim().isNotEmpty) {
      return custom.trim();
    }
    final envCallback = _envVars['DARAJA_CALLBACK_URL'];
    if (envCallback != null && envCallback.isNotEmpty) {
      try {
        final uri = Uri.parse(envCallback);
        return '${uri.scheme}://${uri.host}';
      } catch (_) {}
    }
    return null;
  }

  /// Persists a new ngrok URL configured by the user.
  Future<void> setNgrokUrl(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    await _preferencesRepository.setString(_prefNgrokKey, clean);
  }

  /// Returns the full M-Pesa STK callback URL.
  Future<String> getCallbackUrl() async {
    final ngrok = await getNgrokUrl();
    if (ngrok != null && ngrok.isNotEmpty) {
      return '$ngrok/payments/daraja/callback';
    }
    return _envVars['DARAJA_CALLBACK_URL'] ??
        'https://october-claim-factsheet.ngrok-free.dev/payments/daraja/callback';
  }
}

/// Provider exposing the asynchronous [EnvConfig] service.
final envConfigProvider = FutureProvider<EnvConfig>((ref) async {
  final prefsRepo = ref.watch(preferencesRepositoryProvider);
  final config = EnvConfig(prefsRepo);
  await config.initialize();
  return config;
});
