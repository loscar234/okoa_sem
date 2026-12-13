import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../../../../core/errors/failures.dart';
import '../../../../core/logging/app_logger.dart';

typedef TimezoneIdentifierResolver = Future<String> Function();

class ScheduleTimezoneService {
  final TimezoneIdentifierResolver _identifierResolver;

  ScheduleTimezoneService({TimezoneIdentifierResolver? identifierResolver})
    : _identifierResolver = identifierResolver ?? _getDeviceTimezoneIdentifier;

  static Future<String> _getDeviceTimezoneIdentifier() async {
    final timezoneInfo = await FlutterTimezone.getLocalTimezone();
    return timezoneInfo.identifier;
  }

  Future<String> getDeviceIanaTimezone() async {
    try {
      final identifier = (await _identifierResolver()).trim();
      timezone_data.initializeTimeZones();
      if (identifier.isEmpty ||
          !timezone.timeZoneDatabase.locations.containsKey(identifier)) {
        throw const FormatException('Invalid IANA timezone identifier.');
      }
      return identifier;
    } catch (error, stackTrace) {
      AppLogger.instance.warning(
        'Could not establish the device IANA timezone for schedule creation.',
        error,
        stackTrace,
      );
      throw ValidationFailure(
        'A valid device timezone could not be determined. Check the device timezone settings and try again.',
        error,
      );
    }
  }
}

final scheduleTimezoneServiceProvider = Provider<ScheduleTimezoneService>(
  (ref) => ScheduleTimezoneService(),
);
