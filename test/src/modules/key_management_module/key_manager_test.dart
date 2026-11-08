import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/android_keystore_manager.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/ios_keychain_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> methodCalls;

  setUp(() {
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

  group('AndroidKeystoreManager MethodChannel Tests', () {
    final manager = AndroidKeystoreManager();

    test('generateKey invokes channel with alias', () async {
      final ref = await manager.generateKey('my_key');
      expect(ref.alias, 'my_key');
      expect(methodCalls.last.method, 'generateKey');
      expect(methodCalls.last.arguments['alias'], 'my_key');
    });

    test('getKey returns SecretKeyRef when key exists', () async {
      final ref = await manager.getKey('my_key');
      expect(ref, isNotNull);
      expect(ref!.alias, 'my_key');
    });

    test('saveCredential and getCredential invoke correct channels', () async {
      await manager.saveCredential(alias: 'auth', value: 'secret');
      expect(methodCalls.last.method, 'saveCredential');
      expect(methodCalls.last.arguments['value'], 'secret');

      final cred = await manager.getCredential('auth');
      expect(cred, 'secret_credential_value');
    });

    test('deleteKey and deleteCredential invoke correct channels', () async {
      await manager.deleteKey('my_key');
      expect(methodCalls.last.method, 'deleteKey');

      await manager.deleteCredential('auth');
      expect(methodCalls.last.method, 'deleteCredential');
    });
  });

  group('IosKeychainManager MethodChannel Tests', () {
    final manager = IosKeychainManager();

    test('generateKey invokes channel with alias', () async {
      final ref = await manager.generateKey('ios_key');
      expect(ref.alias, 'ios_key');
      expect(methodCalls.last.method, 'generateKey');
      expect(methodCalls.last.arguments['alias'], 'ios_key');
    });

    test('getKey returns SecretKeyRef when key exists', () async {
      final ref = await manager.getKey('ios_key');
      expect(ref, isNotNull);
      expect(ref!.alias, 'ios_key');
    });

    test('saveCredential and getCredential invoke correct channels', () async {
      await manager.saveCredential(alias: 'ios_auth', value: 'token');
      expect(methodCalls.last.method, 'saveCredential');

      final cred = await manager.getCredential('ios_auth');
      expect(cred, 'secret_credential_value');
    });
  });
}
