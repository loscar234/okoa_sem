import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/providers/platform_providers.dart';
import 'package:mobile/features/enforcement/data/enforcement_platform_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(
    MethodChannelEnforcementPlatformService.defaultChannelName,
  );
  late MethodChannelEnforcementPlatformService service;
  late List<MethodCall> log;

  setUp(() {
    log = <MethodCall>[];
    service = MethodChannelEnforcementPlatformService(channel);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('MethodChannelEnforcementPlatformService Unit Tests', () {
    test(
      '1. updateRestrictedPackages calls channel with correct payload',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              log.add(call);
              return null;
            });

        final testPackages = [
          'com.instagram.android',
          'com.whatsapp',
          'com.tiktok',
        ];
        await service.updateRestrictedPackages(testPackages);

        expect(log.length, equals(1));
        expect(log.first.method, equals('updateRestrictedPackages'));
        expect(
          log.first.arguments,
          equals(<String, dynamic>{'packages': testPackages}),
        );
      },
    );

    test(
      '2. updateRestrictedPackages gracefully handles PlatformException',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              throw PlatformException(code: 'ERROR', message: 'Channel failed');
            });

        // Should complete without throwing
        await expectLater(
          service.updateRestrictedPackages(['com.instagram.android']),
          completes,
        );
      },
    );

    test(
      '3. isAccessibilityServiceActive correctly parses true and false',
      () async {
        bool mockReturn = true;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              log.add(call);
              return mockReturn;
            });

        var active = await service.isAccessibilityServiceActive();
        expect(active, isTrue);
        expect(log.last.method, equals('isAccessibilityServiceActive'));

        mockReturn = false;
        active = await service.isAccessibilityServiceActive();
        expect(active, isFalse);
      },
    );

    test(
      '4. isAccessibilityServiceActive returns false on PlatformException',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              throw PlatformException(code: 'UNAVAILABLE');
            });

        final active = await service.isAccessibilityServiceActive();
        expect(active, isFalse);
      },
    );

    test('4b. isAccessibilityServiceEnabled correctly parses true, false, and handles PlatformException', () async {
      bool mockReturn = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            log.add(call);
            return mockReturn;
          });

      var enabled = await service.isAccessibilityServiceEnabled();
      expect(enabled, isTrue);
      expect(log.last.method, equals('isAccessibilityServiceEnabled'));

      mockReturn = false;
      enabled = await service.isAccessibilityServiceEnabled();
      expect(enabled, isFalse);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            throw PlatformException(code: 'ERROR');
          });

      enabled = await service.isAccessibilityServiceEnabled();
      expect(enabled, isFalse);
    });

    test(
      '5. requestAccessibilitySettings invokes channel without arguments',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              log.add(call);
              return null;
            });

        await service.requestAccessibilitySettings();

        expect(log.length, equals(1));
        expect(log.first.method, equals('requestAccessibilitySettings'));
        expect(log.first.arguments, isNull);
      },
    );

    test('6. setEnforcementActive passes boolean and returns result', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            log.add(call);
            return (call.arguments as Map<dynamic, dynamic>)['active'] as bool;
          });

      final activeTrue = await service.setEnforcementActive(true);
      expect(activeTrue, isTrue);
      expect(log.last.method, equals('setEnforcementActive'));
      expect(log.last.arguments, equals(<String, dynamic>{'active': true}));

      final activeFalse = await service.setEnforcementActive(false);
      expect(activeFalse, isFalse);
      expect(log.last.arguments, equals(<String, dynamic>{'active': false}));
    });

    test(
      '7. isEnforcementActive queries channel and returns boolean',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              log.add(call);
              return true;
            });

        final isActive = await service.isEnforcementActive();
        expect(isActive, isTrue);
        expect(log.first.method, equals('isEnforcementActive'));
      },
    );

    test('8. getRestrictedPackages returns list from channel', () async {
      final samplePackages = ['com.twitter.android', 'com.reddit.frontpage'];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            log.add(call);
            return samplePackages;
          });

      final packages = await service.getRestrictedPackages();
      expect(packages, equals(samplePackages));
      expect(log.first.method, equals('getRestrictedPackages'));
    });

    test('9. enforcementPlatformServiceProvider provides MethodChannel implementation', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final providedService = container.read(
        enforcementPlatformServiceProvider,
      );
      expect(providedService, isA<MethodChannelEnforcementPlatformService>());
    });
  });
}
