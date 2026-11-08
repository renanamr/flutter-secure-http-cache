import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/src/modules/root_integrity_validator/android_root_detector.dart';
import 'package:flutter_secure_http_cache/src/modules/root_integrity_validator/ios_jailbreak_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late bool mockCompromisedResult;

  setUp(() {
    mockCompromisedResult = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_secure_http_cache'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'isDeviceCompromised') {
          return mockCompromisedResult;
        }
        return null;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_secure_http_cache'),
      null,
    );
  });

  group('AndroidRootDetector Tests', () {
    final detector = AndroidRootDetector();

    test('isDeviceCompromised returns false when channel returns false', () async {
      mockCompromisedResult = false;
      final result = await detector.isDeviceCompromised();
      expect(result, isFalse);
    });

    test('isDeviceCompromised returns true when channel returns true', () async {
      mockCompromisedResult = true;
      final result = await detector.isDeviceCompromised();
      expect(result, isTrue);
    });
  });

  group('IosJailbreakDetector Tests', () {
    final detector = IosJailbreakDetector();

    test('isDeviceCompromised returns false when channel returns false', () async {
      mockCompromisedResult = false;
      final result = await detector.isDeviceCompromised();
      expect(result, isFalse);
    });

    test('isDeviceCompromised returns true when channel returns true', () async {
      mockCompromisedResult = true;
      final result = await detector.isDeviceCompromised();
      expect(result, isTrue);
    });
  });
}
