import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Single source of truth for the mobile API base URL.
///
/// Resolution order:
/// 1. Compile-time `--dart-define=API_BASE_URL=...` (required for release).
/// 2. `API_BASE_URL` from the dotenv environment (debug/profile only; the
///    asset is not bundled in release builds).
/// 3. Development-only fallback (`http://localhost:3000`).
///
/// Release builds without a `--dart-define` value resolve to the development
/// fallback, which [validateProductionApiUrl] then rejects at startup, so
/// production can never silently run against a development endpoint.
String resolveApiBaseUrl() {
  const fromDefine = String.fromEnvironment('API_BASE_URL');
  if (fromDefine.isNotEmpty) return fromDefine;

  if (dotenv.isInitialized) {
    final fromEnv = dotenv.env['API_BASE_URL'];
    if (fromEnv != null && fromEnv.trim().isNotEmpty) {
      return fromEnv.trim();
    }
  }

  return 'http://localhost:3000';
}

/// Result of [validateProductionApiUrl].
class ApiUrlValidation {
  final bool isValid;
  final String? failureReason;

  const ApiUrlValidation.valid()
      : isValid = true,
        failureReason = null;

  const ApiUrlValidation.invalid(this.failureReason)
      : isValid = false;
}

/// Development tunnel hostname suffixes that must never be used in release.
const List<String> _devTunnelSuffixes = [
  '.ngrok.io',
  '.ngrok-free.app',
  '.ngrok-free.dev',
  '.loca.lt',
  '.localtunnel.me',
  '.trycloudflare.com',
];

/// Validates an API base URL for production (release) builds using parsed
/// URI semantics and real IP classification — no fragile substring checks.
ApiUrlValidation validateProductionApiUrl(String apiUrl) {
  if (apiUrl.trim().isEmpty) {
    return const ApiUrlValidation.invalid(
      'API_BASE_URL is empty. Provide --dart-define=API_BASE_URL=https://...',
    );
  }

  final uri = Uri.tryParse(apiUrl);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
    return ApiUrlValidation.invalid(
      'API_BASE_URL is not a valid absolute URL: "$apiUrl"',
    );
  }

  if (uri.scheme.toLowerCase() != 'https') {
    return ApiUrlValidation.invalid(
      'Production API_BASE_URL must use HTTPS (got "${uri.scheme}").',
    );
  }

  if (uri.userInfo.isNotEmpty) {
    return const ApiUrlValidation.invalid(
      'API_BASE_URL must not embed credentials (user:password@host).',
    );
  }

  // Normalize: Uri lowercases reg-names already, but strip a trailing dot
  // (FQDN root) so "example.com." cannot bypass suffix rules.
  final host = uri.host.toLowerCase().replaceAll(RegExp(r'\.+$'), '');
  if (host.isEmpty) {
    return const ApiUrlValidation.invalid('API_BASE_URL has an empty host.');
  }

  // Exact/suffix hostname matching — avoids false positives such as
  // "notlocalhost.example.com" while still catching "api.localhost".
  if (host == 'localhost' || host.endsWith('.localhost')) {
    return const ApiUrlValidation.invalid(
      'Production API_BASE_URL must not point at localhost.',
    );
  }

  if (host.endsWith('.local') || host.endsWith('.internal')) {
    return ApiUrlValidation.invalid(
      'Production API_BASE_URL must not use mDNS/internal host "$host".',
    );
  }

  for (final suffix in _devTunnelSuffixes) {
    if (host == suffix.substring(1) || host.endsWith(suffix)) {
      return ApiUrlValidation.invalid(
        'Production API_BASE_URL must not use a development tunnel host "$host".',
      );
    }
  }

  // Real IP classification (IPv4 and IPv6), not string matching.
  final address = InternetAddress.tryParse(host);
  if (address != null) {
    return _classifyIpAddress(address);
  }

  return const ApiUrlValidation.valid();
}

ApiUrlValidation _classifyIpAddress(InternetAddress address) {
  if (address.isLoopback) {
    return const ApiUrlValidation.invalid(
      'Production API_BASE_URL must not point at a loopback address.',
    );
  }
  if (address.isLinkLocal) {
    return const ApiUrlValidation.invalid(
      'Production API_BASE_URL must not point at a link-local address.',
    );
  }

  if (address.type == InternetAddressType.IPv4) {
    final octets = address.rawAddress;
    final a = octets[0];
    final b = octets[1];
    final isPrivate = a == 10 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) ||
        a == 0; // 0.0.0.0/8 "this network"
    if (isPrivate) {
      return const ApiUrlValidation.invalid(
        'Production API_BASE_URL must not point at a private IP address.',
      );
    }
  }

  if (address.type == InternetAddressType.IPv6) {
    final bytes = address.rawAddress;
    // Unique-local addresses: fc00::/7 (first byte fc or fd).
    final isUniqueLocal = (bytes[0] & 0xFE) == 0xFC;
    if (isUniqueLocal) {
      return const ApiUrlValidation.invalid(
        'Production API_BASE_URL must not point at a private IPv6 address.',
      );
    }
  }

  return const ApiUrlValidation.valid();
}
