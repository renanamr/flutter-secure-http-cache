import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/src/modules/integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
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
  late IntegrityAndExpirationValidator validator;

  setUp(() {
    cryptoEngine = CryptographyEngineImpl(keyManager: FakeKeyManager());
    validator = IntegrityAndExpirationValidatorImpl(cryptographyEngine: cryptoEngine);
  });

  group('IntegrityAndExpirationValidator Tests - Comprehensive Coverage', () {
    test('isExpired returns false when maxStorageSeconds has not been exceeded', () async {
      final entry = CacheEntry(
        cacheKey: 'test_key',
        cipherText: [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 100)),
        ttlSeconds: 30,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      final expired = await validator.isExpired(entry: entry);
      expect(expired, isFalse);
    });

    test('isExpired returns true when maxStorageSeconds has been exceeded', () async {
      final entry = CacheEntry(
        cacheKey: 'test_key',
        cipherText: [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 700)),
        ttlSeconds: 30,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      final expired = await validator.isExpired(entry: entry);
      expect(expired, isTrue);
    });

    test('isTtlExpired returns false when ttlSeconds has not been exceeded', () async {
      final entry = CacheEntry(
        cacheKey: 'test_key',
        cipherText: [1, 2, 3],
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      final ttlExpired = await validator.isTtlExpired(entry: entry);
      expect(ttlExpired, isFalse);
    });

    test('isTtlExpired returns true when ttlSeconds has been exceeded', () async {
      final entry = CacheEntry(
        cacheKey: 'test_key',
        cipherText: [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 100)),
        ttlSeconds: 30,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      final ttlExpired = await validator.isTtlExpired(entry: entry);
      expect(ttlExpired, isTrue);
    });

    test('isCorrupted returns false for valid unencrypted CacheEntry', () async {
      final entry = CacheEntry(
        cacheKey: 'test_key',
        cipherText: [10, 20, 30],
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      final corrupted = await validator.isCorrupted(entry);
      expect(corrupted, isFalse);
    });

    test('isCorrupted returns true for unencrypted CacheEntry with empty cipherText and ttl > 0', () async {
      final entry = CacheEntry(
        cacheKey: 'test_key',
        cipherText: [],
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      final corrupted = await validator.isCorrupted(entry);
      expect(corrupted, isTrue);
    });

    test('isCorrupted returns false for valid encrypted CacheEntry', () async {
      final now = DateTime.now();
      const ttl = 300;
      const maxStorage = 600;
      const cacheKey = 'test_key';
      final encryptedPayload = await cryptoEngine.encrypt(
        plainText: [72, 101, 108, 108, 111],
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      final entry = CacheEntry(
        cacheKey: cacheKey,
        cipherText: encryptedPayload.cipherText,
        encryptNonce: encryptedPayload.encryptNonce,
        authTag: encryptedPayload.authTag,
        keyAlias: encryptedPayload.keyAlias,
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        schemaVersion: 1,
      );

      final corrupted = await validator.isCorrupted(entry);
      expect(corrupted, isFalse);
    });

    test('isCorrupted returns true when encrypted payload cipherText is tampered', () async {
      final now = DateTime.now();
      const ttl = 300;
      const maxStorage = 600;
      const cacheKey = 'test_key';
      final encryptedPayload = await cryptoEngine.encrypt(
        plainText: [72, 101, 108, 108, 111],
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      final tamperedBytes = List<int>.from(encryptedPayload.cipherText);
      if (tamperedBytes.isNotEmpty) {
        tamperedBytes[0] ^= 0xFF;
      }

      final entry = CacheEntry(
        cacheKey: cacheKey,
        cipherText: tamperedBytes,
        encryptNonce: encryptedPayload.encryptNonce,
        authTag: encryptedPayload.authTag,
        keyAlias: encryptedPayload.keyAlias,
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        schemaVersion: 1,
      );

      final corrupted = await validator.isCorrupted(entry);
      expect(corrupted, isTrue);
    });

    test('isCorrupted returns true when authTag is tampered', () async {
      final now = DateTime.now();
      const ttl = 300;
      const maxStorage = 600;
      const cacheKey = 'test_key';
      final encryptedPayload = await cryptoEngine.encrypt(
        plainText: [72, 101, 108, 108, 111],
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      final tamperedTag = List<int>.from(encryptedPayload.authTag);
      if (tamperedTag.isNotEmpty) {
        tamperedTag[0] ^= 0xFF;
      }

      final entry = CacheEntry(
        cacheKey: cacheKey,
        cipherText: encryptedPayload.cipherText,
        encryptNonce: encryptedPayload.encryptNonce,
        authTag: tamperedTag,
        keyAlias: encryptedPayload.keyAlias,
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        schemaVersion: 1,
      );

      final corrupted = await validator.isCorrupted(entry);
      expect(corrupted, isTrue);
    });

    test('isCorrupted returns true when encryptNonce is tampered', () async {
      final now = DateTime.now();
      const ttl = 300;
      const maxStorage = 600;
      const cacheKey = 'test_key';
      final encryptedPayload = await cryptoEngine.encrypt(
        plainText: [72, 101, 108, 108, 111],
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      final tamperedNonce = List<int>.from(encryptedPayload.encryptNonce);
      if (tamperedNonce.isNotEmpty) {
        tamperedNonce[0] ^= 0xFF;
      }

      final entry = CacheEntry(
        cacheKey: cacheKey,
        cipherText: encryptedPayload.cipherText,
        encryptNonce: tamperedNonce,
        authTag: encryptedPayload.authTag,
        keyAlias: encryptedPayload.keyAlias,
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        schemaVersion: 1,
      );

      final corrupted = await validator.isCorrupted(entry);
      expect(corrupted, isTrue);
    });

    test('isCorrupted returns true when keyAlias is missing from KeyManager', () async {
      final now = DateTime.now();
      const ttl = 300;
      const maxStorage = 600;
      const cacheKey = 'test_key';
      final encryptedPayload = await cryptoEngine.encrypt(
        plainText: [72, 101, 108, 108, 111],
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      final entry = CacheEntry(
        cacheKey: cacheKey,
        cipherText: encryptedPayload.cipherText,
        encryptNonce: encryptedPayload.encryptNonce,
        authTag: encryptedPayload.authTag,
        keyAlias: 'non_existent_key_alias',
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        schemaVersion: 1,
      );

      final corrupted = await validator.isCorrupted(entry);
      expect(corrupted, isTrue);
    });

    test('isCorrupted returns true when createdAt (AAD) is modified', () async {
      final now = DateTime.now();
      const ttl = 300;
      const maxStorage = 600;
      const cacheKey = 'test_key';
      final encryptedPayload = await cryptoEngine.encrypt(
        plainText: [72, 101, 108, 108, 111],
        createdAt: now,
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        cacheKey: cacheKey,
      );

      final entry = CacheEntry(
        cacheKey: cacheKey,
        cipherText: encryptedPayload.cipherText,
        encryptNonce: encryptedPayload.encryptNonce,
        authTag: encryptedPayload.authTag,
        keyAlias: encryptedPayload.keyAlias,
        createdAt: now.subtract(const Duration(seconds: 10)),
        ttlSeconds: ttl,
        maxStorageSeconds: maxStorage,
        schemaVersion: 1,
      );

      final corrupted = await validator.isCorrupted(entry);
      expect(corrupted, isTrue);
    });
  });
}
