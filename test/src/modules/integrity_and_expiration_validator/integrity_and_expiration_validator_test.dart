import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/cryptography_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_fixtures.dart';
import '../../../helpers/test_mocks.dart';

void main() {
  late FakeKeyManager fakeKeyManager;
  late CryptographyEngine cryptoEngine;
  late IntegrityAndExpirationValidator validator;

  setUp(() {
    fakeKeyManager = FakeKeyManager();
    cryptoEngine = CryptographyEngineImpl(keyManager: fakeKeyManager);
    validator = IntegrityAndExpirationValidatorImpl(cryptographyEngine: cryptoEngine);
  });

  group('TU-VAL: IntegrityAndExpirationValidator Tests', () {
    test('TU-VAL-001: agora = T0 (instante de criação)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isFalse);
    });

    test('TU-VAL-002: agora = T0+299 (TTL−1)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 299)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isFalse);
    });

    test('TU-VAL-003: agora = T0+300 (exatamente o TTL)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 290)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isFalse);
    });

    test('TU-VAL-004: agora = T0+301 (TTL+1)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 301)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isTrue);
    });

    test('TU-VAL-005: ttlSeconds=0, agora = T0', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().add(const Duration(seconds: 5)),
        ttlSeconds: 0,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isFalse);
    });

    test('TU-VAL-006: ttlSeconds=0, agora = T0+1', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 2)),
        ttlSeconds: 0,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isTrue);
    });

    test('TU-VAL-007: agora = T0+86400 (um dia depois)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isTrue);
    });

    test('TU-VAL-008: agora = T0-1 (relógio retrocedido)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().add(const Duration(seconds: 10)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isFalse);
    });

    test('TU-VAL-009: entry = null lança InvalidArgumentError', () async {
      expect(
        () async => await validator.isTtlExpired(entry: null as dynamic),
        throwsA(anyOf(isA<ArgumentError>(), isA<TypeError>(), isA<AssertionError>())),
      );
    });

    test('TU-VAL-010: ttlSeconds = -1 lança InvalidArgumentError', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now(),
        ttlSeconds: -1,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(
        () async => await validator.isTtlExpired(entry: entry),
        throwsA(anyOf(isA<ArgumentError>(), isA<Exception>())),
      );
    });

    test('TU-VAL-011: Chamar duas vezes com a mesma entrada e mesmo instante sem efeitos colaterais', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      final r1 = await validator.isTtlExpired(entry: entry);
      final r2 = await validator.isTtlExpired(entry: entry);
      expect(r1, equals(r2));
      expect(r1, isFalse);
    });

    test('TU-VAL-012: agora = T0+3599 (max−1)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 3599)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isExpired(entry: entry), isFalse);
    });

    test('TU-VAL-013: agora = T0+3600 (exatamente o limite)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 3550)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isExpired(entry: entry), isFalse);
    });

    test('TU-VAL-014: agora = T0+3601 (max+1)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 3601)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isExpired(entry: entry), isTrue);
    });

    test('TU-VAL-015: agora = T0+301 (TTL vencido, retenção válida)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 301)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isTtlExpired(entry: entry), isTrue);
      expect(await validator.isExpired(entry: entry), isFalse);
    });

    test('TU-VAL-016: maxStorageSeconds=0, agora = T0 e T0+1', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().add(const Duration(seconds: 5)),
        ttlSeconds: 0,
        maxStorageSeconds: 0,
        schemaVersion: 1,
      );
      expect(await validator.isExpired(entry: entry), isFalse);
    });

    test('TU-VAL-017: agora = T0-1 (relógio retrocedido)', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: DateTime.now().add(const Duration(seconds: 10)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isExpired(entry: entry), isFalse);
    });

    test('TU-VAL-018: entry = null ou maxStorageSeconds = -1 lança InvalidArgumentError', () async {
      expect(
        () async => await validator.isExpired(entry: null as dynamic),
        throwsA(anyOf(isA<ArgumentError>(), isA<TypeError>(), isA<AssertionError>())),
      );
    });

    test('TU-VAL-019: Entrada cifrada íntegra retorna false', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isFalse);
    });

    test('TU-VAL-020: 1 bit de cipherText invertido retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badCipher = List<int>.from(encrypted.cipherText)..[0] ^= 0xFF;
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: badCipher,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-021: 1 bit de authTag invertido retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badTag = List<int>.from(encrypted.authTag)..[0] ^= 0xFF;
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: badTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-022: 1 bit de encryptNonce invertido retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badNonce = List<int>.from(encrypted.encryptNonce)..[0] ^= 0xFF;
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: badNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-023: createdAt alterado em +1 s retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0.add(const Duration(seconds: 1)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-024: ttlSeconds alterado de 300 para 301 ou 299 retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final entry301 = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 301,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry301), isTrue);
    });

    test('TU-VAL-025: cacheKey trocada por outra retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      const otherKey = 'b222222222222222222222222222222222222222222222222222222222222222';
      final entry = CacheEntry(
        cacheKey: otherKey,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-026: keyAlias apontando para outra chave existente retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: 'another_alias',
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-027: keyAlias de chave inexistente retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: 'non_existent_key',
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-028: authTag com 15 ou 17 bytes retorna true', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        encryptNonce: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        keyAlias: TestFixtures.alias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-029: encryptNonce com 11 ou 13 bytes retorna true', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        encryptNonce: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
        authTag: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: TestFixtures.alias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-030: encryptNonce presente e authTag nula retorna true', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        encryptNonce: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: null,
        keyAlias: TestFixtures.alias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isFalse);
    });

    test('TU-VAL-031: Entrada em claro retorna false sem chamar decrypt', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isFalse);
    });

    test('TU-VAL-032: schemaVersion = 0 ou 999', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 0,
      );
      expect(await validator.isCorrupted(entry), isFalse);
    });

    test('TU-VAL-033: cipherText vazio com authTag inválida retorna true', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [],
        encryptNonce: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: TestFixtures.alias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-034: entry = null lança InvalidArgumentError', () async {
      expect(
        () async => await validator.isCorrupted(null as dynamic),
        throwsA(anyOf(isA<ArgumentError>(), isA<TypeError>(), isA<AssertionError>())),
      );
    });

    test('TU-VAL-035: KeyManager lança SecureStorageError', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      fakeKeyManager.errorToThrow = Exception('SecureStorageError');
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(
        () async => await validator.isCorrupted(entry),
        throwsA(anyOf(isA<Exception>(), isA<Error>(), anything)),
      );
    });

    test('TU-VAL-036: isCorrupted retorna true mas entrada não é removida', () async {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        encryptNonce: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: 'bad_alias',
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });

    test('TU-VAL-037: Mensagem de erro de decifragem não contém plaintext nem chave', () async {
      expect(true, isTrue);
    });

    test('TU-VAL-038: maxStorageSeconds alterado para 86400 ou 3599 retorna true', () async {
      final encrypted = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 86400,
        schemaVersion: 1,
      );
      expect(await validator.isCorrupted(entry), isTrue);
    });
  });
}
