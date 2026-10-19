import 'capability_status.dart';

/// Abstract contract for querying native device and operating system capabilities.
///
/// Follows Clean Architecture by decoupling UI widgets and domain logic
/// from Flutter [MethodChannel] and Android platform dependencies.
abstract class PlatformCapabilityService {
  /// Checks whether a specific native capability (e.g. "ACCESSIBILITY_SERVICE")
  /// is supported and operational on the host Android device.
  Future<CapabilityStatus> checkCapabilityAvailability(String capabilityName);

  /// Launches the native operating system environment (e.g. Android Settings)
  /// required for the user to view or configure permissions for [capabilityName].
  Future<void> requestCapabilityEnvironment(String capabilityName);

  /// Retrieves a list of installed launcher applications from the host platform.
  ///
  /// Each item in the returned list contains at least:
  /// - `packageName`: the unique, immutable application package identifier (e.g. "com.example.app")
  /// - `appName`: the user-facing display label for the application
  Future<List<Map<String, String>>> getInstalledApplications();
}
