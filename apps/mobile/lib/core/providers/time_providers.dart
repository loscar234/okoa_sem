import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utilities/time_service.dart';

/// Provider exposing the application-wide [TimeService] contract.
final timeServiceProvider = Provider<TimeService>((ref) {
  return const LocalTimeServiceImpl();
});
