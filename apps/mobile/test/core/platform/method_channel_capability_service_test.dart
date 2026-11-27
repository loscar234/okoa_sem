import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/platform/capability_status.dart';
import 'package:mobile/core/platform/method_channel_capability_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(
    MethodChannelCapabilityService.defaultChannelName,
  );
  late MethodChannelCapabilityService service;
  late List<MethodCall> log;

  setUp(() {
    log = <MethodCall>[];
    service = MethodChannelCapabilityService(channel);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('MethodChannelCapabilityService Unit Tests', () {
    test(
      'a) "SUPPORTED" correctly maps to CapabilityStatus.supported',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              log.add(call);
              if (call.method == 'checkCapabilityAvailability') {
                return 'SUPPORTED';
              }
              return null;
            });

        final status = await service.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        );

        expect(status, equals(CapabilityStatus.supported));
        expect(log.length, equals(1));
        expect(log.first.method, equals('checkCapabilityAvailability'));
        expect(
          log.first.arguments,
          equals(<String, dynamic>{'capabilityName': 'ACCESSIBILITY_SERVICE'}),
        );
      },
    );

    test(
      'b) "UNSUPPORTED" correctly maps to CapabilityStatus.unsupported',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              log.add(call);
              return 'UNSUPPORTED';
            });

        final status = await service.checkCapabilityAvailability(
          'UNKNOWN_CAPABILITY',
        );

        expect(status, equals(CapabilityStatus.unsupported));
      },
    );

    test(
      'c) A thrown PlatformException maps to CapabilityStatus.failed',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              log.add(call);
              throw PlatformException(
                code: 'CHANNEL_ERROR',
                message: 'Failed to access capability',
              );
            });

        final status = await service.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        );

        expect(status, equals(CapabilityStatus.failed));
      },
    );

    test(
      'd) "PERMISSION_REQUIRED" and "PERMISSION_DENIED" map correctly',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              final args = call.arguments as Map?;
              if (args?['capabilityName'] == 'NEEDS_PERM') {
                return 'PERMISSION_REQUIRED';
              } else if (args?['capabilityName'] == 'DENIED_PERM') {
                return 'PERMISSION_DENIED';
              }
              return null;
            });

        expect(
          await service.checkCapabilityAvailability('NEEDS_PERM'),
          equals(CapabilityStatus.permissionRequired),
        );
        expect(
          await service.checkCapabilityAvailability('DENIED_PERM'),
          equals(CapabilityStatus.permissionDenied),
        );
      },
    );

    test(
      'e2) "MALFUNCTIONING" correctly maps to CapabilityStatus.malfunctioning',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              return 'MALFUNCTIONING';
            });

        final status = await service.checkCapabilityAvailability(
          'ACCESSIBILITY_SERVICE',
        );

        expect(status, equals(CapabilityStatus.malfunctioning));
      },
    );

    test('e) Unrecognized responses map to CapabilityStatus.unknown', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            return 'RANDOM_STATUS_STRING';
          });

      expect(
        await service.checkCapabilityAvailability('SOMETHING'),
        equals(CapabilityStatus.unknown),
      );
    });

    test('f) requestCapabilityEnvironment invokes native method with capabilityName', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            log.add(call);
            return null;
          });

      await service.requestCapabilityEnvironment('ACCESSIBILITY_SERVICE');

      expect(log.length, equals(1));
      expect(log.first.method, equals('requestCapabilityEnvironment'));
      expect(
        log.first.arguments,
        equals(<String, dynamic>{'capabilityName': 'ACCESSIBILITY_SERVICE'}),
      );
    });

    test(
      'g) requestCapabilityEnvironment handles PlatformException gracefully',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              throw PlatformException(code: 'SETTINGS_UNAVAILABLE');
            });

        // Should not throw
        await service.requestCapabilityEnvironment('USAGE_STATS');
      },
    );
  });
}
