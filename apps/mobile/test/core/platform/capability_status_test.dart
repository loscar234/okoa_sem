import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/platform/capability_status.dart';

void main() {
  group('CapabilityStatus.fromString Unit Tests', () {
    test(
      'a) "SUPPORTED" correctly maps to CapabilityStatus.supported',
      () {
        expect(
          CapabilityStatus.fromString('SUPPORTED'),
          equals(CapabilityStatus.supported),
        );
      },
    );

    test(
      'b) "MALFUNCTIONING" correctly maps to CapabilityStatus.malfunctioning',
      () {
        expect(
          CapabilityStatus.fromString('MALFUNCTIONING'),
          equals(CapabilityStatus.malfunctioning),
        );
      },
    );

    test(
      'c) "PERMISSION_REQUIRED" correctly maps to CapabilityStatus.permissionRequired',
      () {
        expect(
          CapabilityStatus.fromString('PERMISSION_REQUIRED'),
          equals(CapabilityStatus.permissionRequired),
        );
      },
    );

    test(
      'd) "PERMISSION_DENIED" correctly maps to CapabilityStatus.permissionDenied',
      () {
        expect(
          CapabilityStatus.fromString('PERMISSION_DENIED'),
          equals(CapabilityStatus.permissionDenied),
        );
      },
    );

    test(
      'e) "UNSUPPORTED" correctly maps to CapabilityStatus.unsupported',
      () {
        expect(
          CapabilityStatus.fromString('UNSUPPORTED'),
          equals(CapabilityStatus.unsupported),
        );
      },
    );

    test(
      'f) "FAILED" correctly maps to CapabilityStatus.failed',
      () {
        expect(
          CapabilityStatus.fromString('FAILED'),
          equals(CapabilityStatus.failed),
        );
      },
    );

    test(
      'g) null input maps to CapabilityStatus.unknown',
      () {
        expect(
          CapabilityStatus.fromString(null),
          equals(CapabilityStatus.unknown),
        );
      },
    );

    test(
      'h) Unrecognized string maps to CapabilityStatus.unknown',
      () {
        expect(
          CapabilityStatus.fromString('RANDOM_STRING'),
          equals(CapabilityStatus.unknown),
        );
      },
    );

    test(
      'i) Case-insensitive matching works',
      () {
        expect(
          CapabilityStatus.fromString('supported'),
          equals(CapabilityStatus.supported),
        );
        expect(
          CapabilityStatus.fromString('malfunctioning'),
          equals(CapabilityStatus.malfunctioning),
        );
        expect(
          CapabilityStatus.fromString('Permission_Required'),
          equals(CapabilityStatus.permissionRequired),
        );
      },
    );

    test(
      'j) Whitespace is trimmed',
      () {
        expect(
          CapabilityStatus.fromString('  SUPPORTED  '),
          equals(CapabilityStatus.supported),
        );
      },
    );
  });
}