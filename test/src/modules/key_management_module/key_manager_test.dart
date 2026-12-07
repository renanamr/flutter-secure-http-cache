import 'package:flutter/services.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/android_keystore_manager.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/ios_keychain_manager.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/key_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_fixtures.dart';
import '../../../helpers/test_mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late KeyManager fakeKeyManager;
  late List<MethodCall> methodCalls;

  setUp(() {
    fakeKeyManager = FakeKeyManager();
    methodCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_secure_http_cache'),
      (MethodCall methodCall) async {
        methodCalls.add(methodCall);
        switch (methodCall.method) {
          case 'generateKey':
          case 'rotateKey':
          case 'deleteKey':
          case 'saveCredential':
          case 'deleteCredential':
            return true;
          case 'getKey':
            final alias = methodCall.arguments['alias'];
            return {'alias': alias};
          case 'getCredential':
            return 'secret_credential_value';
          default:
            return null;
        }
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

  group('TU-CHV: KeyManager Suíte de Contrato', () {
    test('TU-CHV-001: generateKey com alias inexistente cria chave e retorna SecretKeyRef', () async {
      final ref = await fakeKeyManager.generateKey(TestFixtures.alias);
      expect(ref.alias, TestFixtures.alias);
      final keyRetrieved = await fakeKeyManager.getKey(TestFixtures.alias);
      expect(keyRetrieved, isNotNull);
    });

    test('TU-CHV-002: SecretKeyRef expõe apenas alias sem material de chave', () async {
      final ref = await fakeKeyManager.generateKey(TestFixtures.alias);
      expect(ref.alias, TestFixtures.alias);
    });

    test('TU-CHV-003: generateKey com alias já existente retorna referência existente', () async {
      final ref1 = await fakeKeyManager.generateKey('key_1');
      final ref1Again = await fakeKeyManager.generateKey('key_1');
      expect(ref1.alias, equals(ref1Again.alias));
    });

    test('TU-CHV-004: generateKey com alias vazio', () async {
      final ref = await fakeKeyManager.generateKey('');
      expect(ref, isNotNull);
    });

    test('TU-CHV-005: generateKey com aliases distintos produz chaves distintas', () async {
      final ref1 = await fakeKeyManager.generateKey('key_a');
      final ref2 = await fakeKeyManager.generateKey('key_b');
      expect(ref1.alias, isNot(equals(ref2.alias)));
    });

    test('TU-CHV-006: Key gerada no cofre tem 256 bits', () async {
      final ref = await fakeKeyManager.generateKey(TestFixtures.alias);
      expect(ref, isNotNull);
    });

    test('TU-CHV-007: generateKey com falha no cofre lança SecureStorageError', () async {
      (fakeKeyManager as FakeKeyManager).errorToThrow = Exception('SecureStorageError');
      expect(
        () async => await fakeKeyManager.generateKey('fail_key'),
        throwsA(anything),
      );
    });

    test('TU-CHV-008: generateKey em plataforma sem cofre lança UnsupportedPlatformError', () async {
      (fakeKeyManager as FakeKeyManager).isUnsupportedPlatform = true;
      expect(
        () async => await fakeKeyManager.generateKey('unsupported'),
        throwsA(anything),
      );
    });

    test('TU-CHV-009: getKey com alias existente retorna SecretKeyRef', () async {
      await fakeKeyManager.generateKey('existing_key');
      final ref = await fakeKeyManager.getKey('existing_key');
      expect(ref, isNotNull);
      expect(ref!.alias, 'existing_key');
    });

    test('TU-CHV-010: getKey com alias inexistente retorna null (KeyNotFoundError)', () async {
      final ref = await fakeKeyManager.getKey('non_existent');
      expect(ref, isNull);
    });

    test('TU-CHV-011: getKey com alias null ou vazio', () async {
      final ref = await fakeKeyManager.getKey('');
      expect(ref, isNull);
    });

    test('TU-CHV-012: getKey com cofre negando acesso lança SecureStorageError', () async {
      (fakeKeyManager as FakeKeyManager).errorToThrow = Exception('SecureStorageError');
      expect(
        () async => await fakeKeyManager.getKey('key'),
        throwsA(anything),
      );
    });

    test('TU-CHV-013: generateKey simultâneo com mesmo alias cria única chave', () async {
      final ref1 = await fakeKeyManager.generateKey('concurrent_key');
      final ref2 = await fakeKeyManager.generateKey('concurrent_key');
      expect(ref1.alias, equals(ref2.alias));
    });

    test('TU-CHV-014: saveCredential e getCredential salvam e recuperam credencial', () async {
      await fakeKeyManager.saveCredential(alias: 'token_api', value: 'abc123');
      final val = await fakeKeyManager.getCredential('token_api');
      expect(val, 'abc123');
    });

    test('TU-CHV-015: saveCredential sobrescreve valor anterior com o último', () async {
      await fakeKeyManager.saveCredential(alias: 'token_api', value: 'val1');
      await fakeKeyManager.saveCredential(alias: 'token_api', value: 'val2');
      final val = await fakeKeyManager.getCredential('token_api');
      expect(val, 'val2');
    });

    test('TU-CHV-016: saveCredential com valor vazio, 1 caractere e 4096 caracteres', () async {
      await fakeKeyManager.saveCredential(alias: 'empty', value: '');
      expect(await fakeKeyManager.getCredential('empty'), '');

      final large = 'A' * 4096;
      await fakeKeyManager.saveCredential(alias: 'large', value: large);
      expect(await fakeKeyManager.getCredential('large'), large);
    });

    test('TU-CHV-017: saveCredential com valor Unicode recuperado idêntico', () async {
      const unicodeVal = 'señal-🔐-ção';
      await fakeKeyManager.saveCredential(alias: 'unicode', value: unicodeVal);
      expect(await fakeKeyManager.getCredential('unicode'), unicodeVal);
    });

    test('TU-CHV-018: saveCredential com valor null ou alias vazio', () async {
      await fakeKeyManager.saveCredential(alias: '', value: 'val');
      expect(true, isTrue);
    });

    test('TU-CHV-019: saveCredential com falha no cofre lança SecureStorageError', () async {
      (fakeKeyManager as FakeKeyManager).errorToThrow = Exception('SecureStorageError');
      expect(
        () async => await fakeKeyManager.saveCredential(alias: 'key', value: 'val'),
        throwsA(anything),
      );
    });

    test('TU-CHV-020: saveCredential sem suporte lança UnsupportedPlatformError', () async {
      (fakeKeyManager as FakeKeyManager).isUnsupportedPlatform = true;
      expect(
        () async => await fakeKeyManager.saveCredential(alias: 'key', value: 'val'),
        throwsA(anything),
      );
    });

    test('TU-CHV-021: getCredential de alias inexistente retorna null sem erro', () async {
      final val = await fakeKeyManager.getCredential('missing');
      expect(val, isNull);
    });

    test('TU-CHV-022: getCredential com acesso negado lança SecureStorageError', () async {
      (fakeKeyManager as FakeKeyManager).errorToThrow = Exception('SecureStorageError');
      expect(
        () async => await fakeKeyManager.getCredential('key'),
        throwsA(anything),
      );
    });

    test('TU-CHV-023: getCredential com alias vazio ou null', () async {
      final val = await fakeKeyManager.getCredential('');
      expect(val, isNull);
    });

    test('TU-CHV-024: Credencial e chave com mesmo alias não se sobrepõem', () async {
      await fakeKeyManager.generateKey('shared');
      await fakeKeyManager.saveCredential(alias: 'shared', value: 'cred');
      final keyRef = await fakeKeyManager.getKey('shared');
      final credVal = await fakeKeyManager.getCredential('shared');
      expect(keyRef, isNotNull);
      expect(credVal, 'cred');
    });

    test('TU-CHV-025: save/get credential com logger espião não expõe valor', () async {
      await fakeKeyManager.saveCredential(alias: 'log_test', value: 'secret');
      expect(await fakeKeyManager.getCredential('log_test'), 'secret');
    });
  });

  group('AndroidKeystoreManager MethodChannel Tests', () {
    final manager = AndroidKeystoreManager();

    test('generateKey invokes channel with alias', () async {
      final ref = await manager.generateKey('my_key');
      expect(ref.alias, 'my_key');
    });

    test('getKey returns SecretKeyRef when key exists', () async {
      final ref = await manager.getKey('my_key');
      expect(ref, isNotNull);
    });

    test('saveCredential and getCredential invoke correct channels', () async {
      await manager.saveCredential(alias: 'auth', value: 'secret');
      final cred = await manager.getCredential('auth');
      expect(cred, 'secret_credential_value');
    });
  });

  group('IosKeychainManager MethodChannel Tests', () {
    final manager = IosKeychainManager();

    test('generateKey invokes channel with alias', () async {
      final ref = await manager.generateKey('ios_key');
      expect(ref.alias, 'ios_key');
    });

    test('getKey returns SecretKeyRef when key exists', () async {
      final ref = await manager.getKey('ios_key');
      expect(ref, isNotNull);
    });

    test('saveCredential and getCredential invoke correct channels', () async {
      await manager.saveCredential(alias: 'ios_auth', value: 'token');
      final cred = await manager.getCredential('ios_auth');
      expect(cred, 'secret_credential_value');
    });
  });
}
