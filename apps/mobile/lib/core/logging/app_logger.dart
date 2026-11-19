import 'package:flutter/foundation.dart';

/// Logging severity levels for OKOA SEM.
enum LogLevel { debug, info, warning, error }

/// Production-ready, secure application logger for OKOA SEM.
///
/// Features:
/// - Enforces automatic redaction of sensitive credentials, tokens, and precise coordinates.
/// - Cleanly formats error stack traces without dumping unformatted raw outputs.
/// - Supports custom [logPrinter] injection for unit and integration testing.
class AppLogger {
  final void Function(String message) _printer;

  /// Creates an [AppLogger] with an optional custom printer (defaults to [debugPrint]).
  AppLogger({void Function(String message)? printer})
    : _printer = printer ?? debugPrint;

  /// Default singleton instance for application-wide logging.
  static final AppLogger instance = AppLogger();

  // Regex patterns to detect and redact sensitive data.
  static final _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-\._~\+\/]+=*',
    caseSensitive: false,
  );
  static final _jwtRegex = RegExp(
    r'ey[A-Za-z0-9-_=]{10,}\.[A-Za-z0-9-_=]{10,}\.?[A-Za-z0-9-_.+/=]*',
  );
  static final _sensitiveKeyValRegex = RegExp(
    r'''["']?(password|newPassword|new_password|secret|token|api_key|apiKey|access_token|accessToken|refresh_token|refreshToken)["']?\s*[:=]\s*["']?([^"'\s,;\}]+)["']?''',
    caseSensitive: false,
  );
  static final _namedCoordRegex = RegExp(
    r'(lat|latitude|lon|lng|longitude)\s*[:=]\s*[-+]?\d+\.\d+',
    caseSensitive: false,
  );
  static final _exactCoordPairRegex = RegExp(
    r'[-+]?([1-8]?\d\.\d{3,}|90\.0+)\s*,\s*[-+]?(180\.0+|((1[0-7]\d)|\d{1,2})\.\d{3,})',
  );

  /// Sanitizes [raw] by redacting tokens, passwords, secrets, and GPS coordinates.
  static String sanitize(String raw) {
    var sanitized = raw;

    sanitized = sanitized.replaceAllMapped(
      _bearerRegex,
      (_) => 'Bearer [REDACTED]',
    );
    sanitized = sanitized.replaceAllMapped(_jwtRegex, (_) => '[REDACTED_JWT]');
    sanitized = sanitized.replaceAllMapped(
      _sensitiveKeyValRegex,
      (match) => '${match.group(1)}: [REDACTED]',
    );
    sanitized = sanitized.replaceAllMapped(
      _namedCoordRegex,
      (match) => '${match.group(1)}: [REDACTED_COORD]',
    );
    sanitized = sanitized.replaceAllMapped(
      _exactCoordPairRegex,
      (_) => '[REDACTED_COORDS]',
    );

    return sanitized;
  }

  /// Formats a [StackTrace] cleanly to the top [maxFrames] lines.
  static String formatStackTrace(StackTrace? stackTrace, {int maxFrames = 5}) {
    if (stackTrace == null) return '';
    final lines = stackTrace.toString().split('\n');
    final cleanLines = lines
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .take(maxFrames)
        .toList();
    if (cleanLines.isEmpty) return '';
    return '\n  Stack Trace (top $maxFrames frames):\n    ${cleanLines.join('\n    ')}';
  }

  /// Logs a debug-level message.
  void debug(String message, [dynamic error, StackTrace? stackTrace]) {
    _log(LogLevel.debug, message, error, stackTrace);
  }

  /// Logs an info-level message.
  void info(String message, [dynamic error, StackTrace? stackTrace]) {
    _log(LogLevel.info, message, error, stackTrace);
  }

  /// Logs a warning-level message.
  void warning(String message, [dynamic error, StackTrace? stackTrace]) {
    _log(LogLevel.warning, message, error, stackTrace);
  }

  /// Logs an error-level message with sanitized error and clean stack trace.
  void error(String message, [dynamic error, StackTrace? stackTrace]) {
    _log(LogLevel.error, message, error, stackTrace);
  }

  void _log(
    LogLevel level,
    String message,
    dynamic error,
    StackTrace? stackTrace,
  ) {
    final sanitizedMessage = sanitize(message);
    final errorPart = error != null
        ? ' | Error: ${sanitize(error.toString())}'
        : '';
    final stackPart = level == LogLevel.error
        ? formatStackTrace(stackTrace)
        : '';

    final tag = '[${level.name.toUpperCase()}]';
    _printer('$tag $sanitizedMessage$errorPart$stackPart');
  }
}
