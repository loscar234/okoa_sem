import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/features/schedules/data/services/schedule_timezone_service.dart';

void main() {
  group('ScheduleTimezoneService', () {
    test('returns a valid IANA identifier from the device resolver', () async {
      final service = ScheduleTimezoneService(
        identifierResolver: () async => 'Africa/Nairobi',
      );

      expect(await service.getDeviceIanaTimezone(), 'Africa/Nairobi');
    });

    test('rejects an invalid device timezone instead of substituting UTC', () {
      final service = ScheduleTimezoneService(
        identifierResolver: () async => 'Not/AZone',
      );

      expect(
        service.getDeviceIanaTimezone(),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('returns a controlled failure when device timezone lookup fails', () {
      final service = ScheduleTimezoneService(
        identifierResolver: () async =>
            throw StateError('platform unavailable'),
      );

      expect(
        service.getDeviceIanaTimezone(),
        throwsA(
          isA<ValidationFailure>().having(
            (failure) => failure.message,
            'message',
            contains('device timezone could not be determined'),
          ),
        ),
      );
    });
  });
}
