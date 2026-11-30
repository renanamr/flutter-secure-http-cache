import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/cryptography_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/key_manager.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/models/secret_key_ref.dart';

class FakeKeyManager implements KeyManager {
  final Map<String, String> _credentials = {};

  @override
  Future<SecretKeyRef> generateKey(String alias) async => SecretKeyRef(alias: alias);

  @override
  Future<SecretKeyRef?> getKey(String alias) async => SecretKeyRef(alias: alias);

  @override
  Future<void> saveCredential({required String alias, required String value}) async {
    _credentials[alias] = value;
  }

  @override
  Future<String?> getCredential(String alias) async => _credentials[alias];
}

void main() {
  late CryptographyEngine cryptoEngine;

  setUp(() {
    cryptoEngine = CryptographyEngineImpl(keyManager: FakeKeyManager());
  });

  group('CryptographyEngine Tests', () {
    test('generateNonce returns 12 random bytes', () async {
      final nonce = await cryptoEngine.generateNonce();
      expect(nonce.length, 12);
    });

    test('encrypt and decrypt roundtrip matches original plaintext', () async {
      final plainText = [65, 66, 67, 68, 69, 70];
      final now = DateTime.now();
      const ttl = 300;
      const maxStorage = 600;
      const cacheKey = 'test_cache_key';

      final payload = await cryptoEngine.encrypt(
        plainText: plainText,
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      expect(payload.cipherText, isNotEmpty);
      expect(payload.encryptNonce.length, 12);
      expect(payload.authTag, isNotEmpty);
      expect(payload.keyAlias, isNotEmpty);
      expect(payload.algorithmId, 'AES-256-GCM');

      final decrypted = await cryptoEngine.decrypt(
        payload: payload,
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      expect(decrypted, equals(plainText));
    });

    test('decrypt throws when AAD parameters (createdAt, maxStorage, cacheKey) differ', () async {
      final plainText = [1, 2, 3, 4, 5];
      final now = DateTime.now();
      const ttl = 300;
      const maxStorage = 600;
      const cacheKey = 'test_cache_key';

      final payload = await cryptoEngine.encrypt(
        plainText: plainText,
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      final differentTime = now.add(const Duration(seconds: 10));

      expect(
        () async => await cryptoEngine.decrypt(
          payload: payload,
          createdAt: differentTime,
          ttlSeconds: ttl,
          maxStorageSeconds: maxStorage,
          cacheKey: cacheKey,
        ),
        throwsA(anything),
      );

      expect(
        () async => await cryptoEngine.decrypt(
          payload: payload,
          createdAt: now,
          ttlSeconds: ttl,
          maxStorageSeconds: maxStorage,
          cacheKey: 'different_key',
        ),
        throwsA(anything),
      );
    });

    test('encryptEndpoint hashes endpoint and query params deterministically', () async {
      const endpoint = 'https://api.example.com/v1/data/';
      final queryParams1 = {'b': '2', 'a': '1'};
      final queryParams2 = {'a': '1', 'b': '2'};

      final hash1 = await cryptoEngine.encryptEndpoint(
        endpoint: endpoint,
        queryParams: queryParams1,
      );

      final hash2 = await cryptoEngine.encryptEndpoint(
        endpoint: endpoint,
        queryParams: queryParams2,
      );

      expect(hash1.length, 64);
      expect(hash1, equals(hash2));
    });
  });
}
