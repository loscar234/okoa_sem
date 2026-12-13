import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/config/api_config.dart';

void main() {
  group('validateProductionApiUrl — production validation matrix', () {
    test('missing production API URL fails safely', () {
      final v = validateProductionApiUrl('');
      expect(v.isValid, isFalse);
      expect(v.failureReason, contains('API_BASE_URL is empty'));
    });

    test('whitespace-only production API URL fails safely', () {
      final v = validateProductionApiUrl('   ');
      expect(v.isValid, isFalse);
    });

    test('invalid absolute URL is rejected', () {
      final v = validateProductionApiUrl('not-a-url');
      expect(v.isValid, isFalse);
      expect(v.failureReason, contains('not a valid absolute URL'));
    });

    test('URL without scheme is rejected', () {
      final v = validateProductionApiUrl('api.example.com');
      expect(v.isValid, isFalse);
    });

    test('HTTP endpoint in production is rejected', () {
      final v = validateProductionApiUrl('http://api.example.com');
      expect(v.isValid, isFalse);
      expect(v.failureReason, contains('must use HTTPS'));
    });

    test('production endpoint embedding credentials is rejected', () {
      final v = validateProductionApiUrl('https://user:pass@api.example.com');
      expect(v.isValid, isFalse);
      expect(v.failureReason, contains('must not embed credentials'));
    });

    test('localhost in production is rejected', () {
      final v = validateProductionApiUrl('https://localhost:3000');
      expect(v.isValid, isFalse);
      expect(v.failureReason, contains('localhost'));
    });

    test('subdomain of localhost in production is rejected', () {
      final v = validateProductionApiUrl('https://api.localhost');
      expect(v.isValid, isFalse);
    });

    test('mDNS .local host in production is rejected', () {
      final v = validateProductionApiUrl('https://devbox.local:3000');
      expect(v.isValid, isFalse);
    });

    test('development tunnel host in production is rejected', () {
      for (final host in [
        'abc123.ngrok-free.app',
        'abc123.ngrok.io',
        'tunnel.ngrok-free.dev',
        'my-tunnel.loca.lt',
        'x.localtunnel.me',
        'x.trycloudflare.com',
      ]) {
        final v = validateProductionApiUrl('https://$host');
        expect(v.isValid, isFalse, reason: 'should reject $host');
        expect(v.failureReason, contains('development tunnel'));
      }
    });

    test('private IPv4 endpoints in production are rejected', () {
      for (final ip in [
        '10.0.0.5',
        '10.129.134.153',
        '172.16.0.1',
        '172.20.4.9',
        '172.31.255.255',
        '192.168.1.108',
        '0.0.0.0',
      ]) {
        final v = validateProductionApiUrl('https://$ip:3000');
        expect(v.isValid, isFalse, reason: 'should reject $ip');
        expect(v.failureReason, contains('private IP'));
      }
    });

    test('loopback address in production is rejected', () {
      final v = validateProductionApiUrl('https://127.0.0.1:3000');
      expect(v.isValid, isFalse);
      expect(v.failureReason, contains('loopback'));
    });

    test('Android emulator host-loopback alias in production is rejected', () {
      final v = validateProductionApiUrl('https://10.0.2.2:3000');
      expect(v.isValid, isFalse);
      expect(v.failureReason, contains('private IP'));
    });

    test('link-local address in production is rejected', () {
      final v = validateProductionApiUrl('https://169.254.1.1:3000');
      expect(v.isValid, isFalse);
    });

    test('private IPv6 unique-local endpoints in production are rejected', () {
      final v = validateProductionApiUrl('https://[fd12:3456:789a::1]:3000');
      expect(v.isValid, isFalse);
      expect(v.failureReason, contains('private IPv6'));
    });

    test('valid HTTPS production endpoint is accepted', () {
      final v = validateProductionApiUrl('https://api.okoasem.example.com');
      expect(v.isValid, isTrue, reason: v.failureReason);
    });

    test('valid HTTPS production endpoint with port is accepted', () {
      final v = validateProductionApiUrl(
        'https://api.okoasem.example.com:8443',
      );
      expect(v.isValid, isTrue, reason: v.failureReason);
    });

    test('trailing dot FQDN is normalized and cannot bypass suffix rules', () {
      final v = validateProductionApiUrl('https://abc123.ngrok-free.app.');
      expect(v.isValid, isFalse);
    });

    test('lookalike host that merely contains "localhost" is NOT rejected', () {
      // Suffix-based matching must avoid false positives like
      // "notlocalhost.example.com" — only exact or ".localhost" suffix fails.
      final v = validateProductionApiUrl('https://notlocalhost.example.com');
      expect(v.isValid, isTrue, reason: v.failureReason);
    });
  });

  group('resolveApiBaseUrl — resolution order and fallback', () {
    test('default resolution in a fresh test isolate returns dev fallback', () {
      // In test (debug) mode without a dart-define or initialized dotenv
      // holding API_BASE_URL, the resolver falls back to localhost:3000.
      // This asserts the documented development fallback exists and does
      // not throw.
      final url = resolveApiBaseUrl();
      expect(url, isNotEmpty);
      expect(Uri.tryParse(url), isNotNull);
    });
  });
}
