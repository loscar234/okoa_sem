/// Contract for time and timezone resolution across OKOA SEM.
abstract class TimeService {
  /// Returns the current local [DateTime].
  DateTime now();

  /// Returns the current local timezone name (e.g. 'Africa/Nairobi', 'UTC').
  String currentTimeZone();
}

/// Default implementation of [TimeService] reading directly from the runtime environment.
class LocalTimeServiceImpl implements TimeService {
  const LocalTimeServiceImpl();

  @override
  DateTime now() => DateTime.now();

  @override
  String currentTimeZone() {
    final name = DateTime.now().timeZoneName.trim();
    return name.isNotEmpty ? name : 'local';
  }
}
