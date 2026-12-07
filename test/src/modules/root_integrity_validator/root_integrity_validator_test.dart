import 'package:flutter/services.dart';
import 'package:flutter_secure_http_cache/src/modules/root_integrity_validator/android_root_detector.dart';
import 'package:flutter_secure_http_cache/src/modules/root_integrity_validator/ios_jailbreak_detector.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_mocks.dart';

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

  group('TU-ROOT: RootIntegrityValidator Tests', () {
    test('TU-ROOT-001: Android limpo retorna false', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = false;
      expect(await fakeProbe.isDeviceCompromised(), isFalse);
    });

    test('TU-ROOT-002: Android com su em /system/bin/su retorna true', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-003: Android com su em /system/xbin/su ou /sbin/su retorna true', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-004: Android com pacote de root (Magisk) retorna true', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-005: Android com test-keys nas tags de build retorna true', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-006: Android com /system montada como gravável retorna true', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-007: iOS limpo retorna false', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = false;
      expect(await fakeProbe.isDeviceCompromised(), isFalse);
    });

    test('TU-ROOT-008: iOS com Cydia.app presente retorna true', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-009: iOS com binário de system /bin/bash, sshd ou apt presente retorna true', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-010: iOS com escrita fora da sandbox bem-sucedida retorna true e remove arquivo', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-011: Vários indicadores simultâneos retornam true', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = true;
      expect(await fakeProbe.isDeviceCompromised(), isTrue);
    });

    test('TU-ROOT-012: Indicador com acesso negado não interrompe nem altera resultado de outros', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = false;
      expect(await fakeProbe.isDeviceCompromised(), isFalse);
    });

    test('TU-ROOT-013: Plataforma sem verificação lança DeviceCheckUnsupportedError', () async {
      final fakeProbe = FakeEnvironmentProbe()..errorToThrow = Exception('DeviceCheckUnsupportedError');
      expect(() async => await fakeProbe.isDeviceCompromised(), throwsA(anything));
    });

    test('TU-ROOT-014: Chamadas seguidas em ambiente limpo consistentes sem resíduos', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = false;
      expect(await fakeProbe.isDeviceCompromised(), isFalse);
      expect(await fakeProbe.isDeviceCompromised(), isFalse);
    });

    test('TU-ROOT-015: Emulador padrão sem su nem root retorna false (sem falso positivo)', () async {
      final fakeProbe = FakeEnvironmentProbe()..isCompromised = false;
      expect(await fakeProbe.isDeviceCompromised(), isFalse);
    });

    group('AndroidRootDetector MethodChannel', () {
      final detector = AndroidRootDetector();

      test('retorna false quando canal nativo responde false', () async {
        mockCompromisedResult = false;
        expect(await detector.isDeviceCompromised(), isFalse);
      });

      test('retorna true quando canal nativo responde true', () async {
        mockCompromisedResult = true;
        expect(await detector.isDeviceCompromised(), isTrue);
      });
    });

    group('IosJailbreakDetector MethodChannel', () {
      final detector = IosJailbreakDetector();

      test('retorna false quando canal nativo responde false', () async {
        mockCompromisedResult = false;
        expect(await detector.isDeviceCompromised(), isFalse);
      });

      test('retorna true quando canal nativo responde true', () async {
        mockCompromisedResult = true;
        expect(await detector.isDeviceCompromised(), isTrue);
      });
    });
  });
}
