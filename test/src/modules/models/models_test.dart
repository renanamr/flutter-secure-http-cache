import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_facade/models/sweep_report.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/models/cache_result.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/models/cache_policy.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/models/encrypted_payload.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/models/cacheable_data.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/pin_config.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/models/secret_key_ref.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_fixtures.dart';

void main() {
  group('TU-MOD: Modelos e Enumerações', () {
    test('TU-MOD-001: Listar valores de CacheOrigin', () {
      expect(CacheOrigin.values, hasLength(3));
      expect(CacheOrigin.values, containsAll([
        CacheOrigin.network,
        CacheOrigin.cacheLocal,
        CacheOrigin.cacheFallback,
      ]));
    });

    test('TU-MOD-002: Listar valores de CacheStrategy', () {
      expect(CacheStrategy.values, hasLength(4));
      expect(CacheStrategy.values, containsAll([
        CacheStrategy.cacheFirst,
        CacheStrategy.networkFirstFallbackCache,
        CacheStrategy.networkOnly,
        CacheStrategy.cacheOnly,
      ]));
    });

    test('TU-MOD-003: Listar valores de CachePolicyStrategy', () {
      expect(CachePolicyStrategy.values, hasLength(3));
      expect(CachePolicyStrategy.values, containsAll([
        CachePolicyStrategy.httpHeadersFirst,
        CachePolicyStrategy.httpHeadersOnly,
        CachePolicyStrategy.configuration,
      ]));
    });

    test('TU-MOD-004: CacheDefaultConfig com ttl=300s, maxStorage=3600s, cacheStrategy, policyStrategy', () {
      const config = CacheDefaultConfig(
        ttlDuration: Duration(seconds: 300),
        maxStorageDuration: Duration(seconds: 3600),
        cacheStrategy: CacheStrategy.networkFirstFallbackCache,
        policyStrategy: CachePolicyStrategy.httpHeadersFirst,
      );
      expect(config.ttlDuration, const Duration(seconds: 300));
      expect(config.maxStorageDuration, const Duration(seconds: 3600));
      expect(config.cacheStrategy, CacheStrategy.networkFirstFallbackCache);
      expect(config.policyStrategy, CachePolicyStrategy.httpHeadersFirst);
    });

    test('TU-MOD-005: CacheDefaultConfig com ttl=-1s', () {
      const negativeTtl = CacheDefaultConfig(ttlDuration: Duration(seconds: -1));
      expect(negativeTtl.ttlDuration.isNegative, isTrue);
    });

    test('TU-MOD-006: CacheDefaultConfig com ttl=0s, maxStorage=3600s aceito', () {
      const validZero = CacheDefaultConfig(
        ttlDuration: Duration.zero,
        maxStorageDuration: Duration(seconds: 3600),
      );
      expect(validZero.ttlDuration, Duration.zero);
      expect(validZero.ttlDuration.isNegative, isFalse);
    });

    test('TU-MOD-007: CacheOptions sem nenhum campo opcionais ausentes e hasSensitiveData true', () {
      const options = CacheOptions();
      expect(options.strategy, isNull);
      expect(options.policyStrategy, isNull);
      expect(options.ttlOverride, isNull);
      expect(options.maxStorageOverride, isNull);
      expect(options.hasSensitiveData, isTrue);
    });

    test('TU-MOD-008: CacheOptions ttlOverride com -1, 0, 1', () {
      const optNeg = CacheOptions(ttlOverride: Duration(seconds: -1));
      const optZero = CacheOptions(ttlOverride: Duration.zero);
      const optOne = CacheOptions(ttlOverride: Duration(seconds: 1));

      expect(optNeg.ttlOverride!.isNegative, isTrue);
      expect(optZero.ttlOverride, Duration.zero);
      expect(optOne.ttlOverride, const Duration(seconds: 1));
    });

    test('TU-MOD-009: CacheOptions maxStorageOverride com -1 e 0', () {
      const optNeg = CacheOptions(maxStorageOverride: Duration(seconds: -1));
      const optZero = CacheOptions(maxStorageOverride: Duration(seconds: 0));

      expect(optNeg.maxStorageOverride!.isNegative, isTrue);
      expect(optZero.maxStorageOverride, Duration.zero);
    });

    test('TU-MOD-010: Options sendTimeout e receiveTimeout com -1, 0, 1', () {
      const optNeg = Options(sendTimeout: -1, receiveTimeout: -1);
      const optValid = Options(sendTimeout: 0, receiveTimeout: 1000);

      expect(optNeg.sendTimeout, -1);
      expect(optNeg.receiveTimeout, -1);
      expect(optValid.sendTimeout, 0);
      expect(optValid.receiveTimeout, 1000);
    });

    test('TU-MOD-011: RequestResult expõe campos sem alteração', () {
      final result = RequestResult(
        statusCode: 200,
        headers: const {'a': 'b'},
        body: TestFixtures.body,
        cacheOrigin: CacheOrigin.network,
      );
      expect(result.statusCode, 200);
      expect(result.headers['a'], 'b');
      expect(result.body, TestFixtures.body);
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-MOD-012: RequestResult com cacheOrigin', () {
      final result = RequestResult(
        statusCode: 200,
        headers: const {},
        body: TestFixtures.body,
        cacheOrigin: CacheOrigin.network,
      );
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-MOD-013: CacheResult com cacheLocal ou cacheFallback aceitos', () {
      final resLocal = CacheResult(json: TestFixtures.body, origin: CacheOrigin.cacheLocal);
      final resFallback = CacheResult(json: TestFixtures.body, origin: CacheOrigin.cacheFallback);

      expect(resLocal.origin, CacheOrigin.cacheLocal);
      expect(resFallback.origin, CacheOrigin.cacheFallback);
    });

    test('TU-MOD-014: CacheResult com network origin', () {
      final resNetwork = CacheResult(json: TestFixtures.body, origin: CacheOrigin.network);
      expect(resNetwork.origin, CacheOrigin.network);
    });

    test('TU-MOD-015: SweepReport validação de contadores e soma', () {
      final reportValid = SweepReport(checked: 5, expiredRemoved: 1, corruptedRemoved: 1);
      expect(reportValid.checked, 5);
      expect(reportValid.expiredRemoved, 1);
      expect(reportValid.corruptedRemoved, 1);
    });

    test('TU-MOD-016: SweepReport com contador negativo ou zero', () {
      final reportZero = SweepReport(checked: 0, expiredRemoved: 0, corruptedRemoved: 0);
      expect(reportZero.checked, 0);
    });

    test('TU-MOD-017: CachePolicy validação de ttl e maxStorage', () {
      const policy1 = CachePolicy(
        saveCache: true,
        hasSensitiveData: true,
        ttl: Duration(seconds: 300),
        maxStorage: Duration(seconds: 300),
      );
      expect(policy1.maxStorage.inSeconds, equals(policy1.ttl.inSeconds));
    });

    test('TU-MOD-018: CacheEntry cacheKey com 64 caracteres hexadecimais', () {
      final validKeyEntry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(validKeyEntry.cacheKey.length, equals(64));
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(validKeyEntry.cacheKey), isTrue);
    });

    test('TU-MOD-019: CacheEntry cacheKey length', () {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(entry.cacheKey.length, equals(64));
    });

    test('TU-MOD-020: EncryptNonce com 12 bytes aceito', () {
      final entry = TestFixtures.defaultCacheEntry;
      expect(entry.encryptNonce?.length, 12);
    });

    test('TU-MOD-021: AuthTag com 16 bytes aceito', () {
      final entry = TestFixtures.defaultCacheEntry;
      expect(entry.authTag?.length, 16);
    });

    test('TU-MOD-022: EncryptNonce e authTag combinados', () {
      final clearEntry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(clearEntry.encryptNonce, isNull);
      expect(clearEntry.authTag, isNull);
    });

    test('TU-MOD-023: TtlSeconds e maxStorageSeconds', () {
      final entry = CacheEntry(
        cacheKey: TestFixtures.key,
        cipherText: const [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(entry.ttlSeconds, 300);
      expect(entry.maxStorageSeconds, 3600);
    });

    test('TU-MOD-024: SchemaVersion=1 aceito', () {
      final entry = TestFixtures.defaultCacheEntry;
      expect(entry.schemaVersion, 1);
    });

    test('TU-MOD-025: Entrada cifrada com keyAlias', () {
      final entry = TestFixtures.defaultCacheEntry;
      expect(entry.keyAlias, TestFixtures.alias);
    });

    test('TU-MOD-026: EncryptedPayload com 12B nonce, 16B tag, AES-256-GCM aceito', () {
      final payload = EncryptedPayload(
        cipherText: const [1, 2, 3],
        encryptNonce: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: TestFixtures.alias,
        algorithmId: 'AES-256-GCM',
      );
      expect(payload.algorithmId, 'AES-256-GCM');
      expect(payload.keyAlias, TestFixtures.alias);
    });

    test('TU-MOD-027: EncryptedPayload algorithmId', () {
      final payload = EncryptedPayload(
        cipherText: const [1],
        encryptNonce: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: TestFixtures.alias,
        algorithmId: 'AES-256-GCM',
      );
      expect(payload.algorithmId, isNotEmpty);
    });

    test('TU-MOD-028: SecretKeyRef expõe apenas alias sem material de chave', () {
      final ref = SecretKeyRef(alias: TestFixtures.alias);
      expect(ref.alias, TestFixtures.alias);
    });

    test('TU-MOD-029: SecretKeyRef com alias', () {
      final ref = SecretKeyRef(alias: TestFixtures.alias);
      expect(ref.alias, isNotEmpty);
    });

    test('TU-MOD-030: CacheableData com rawBytes e contentType aceito', () {
      final data = CacheableData(rawBytes: const [1, 2, 3], contentType: 'application/json');
      expect(data.rawBytes, const [1, 2, 3]);
      expect(data.contentType, 'application/json');
    });

    test('TU-MOD-031: CacheableData rawBytes', () {
      final data = CacheableData(rawBytes: const [1], contentType: 'application/json');
      expect(data.rawBytes, isNotEmpty);
    });

    test('TU-MOD-032: HttpResponse com status 404 e body null aceito', () {
      final resp = HttpResponse(statusCode: 404, headers: const {}, body: null);
      expect(resp.statusCode, 404);
      expect(resp.body, isNull);
    });

    test('TU-MOD-033: HttpResponse busca de cabeçalho cache-control case-insensitive', () {
      final resp = HttpResponse(
        statusCode: 200,
        headers: const {'Cache-Control': 'max-age=300'},
        body: null,
      );
      final val = resp.headers.entries.firstWhere((e) => e.key.toLowerCase() == 'cache-control').value;
      expect(val, 'max-age=300');
    });

    test('TU-MOD-034: PinConfig hostname', () {
      final pinConfig = PinConfig(
        hostname: 'api.exemplo.com',
        pins: const ['sha256/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='],
        enforceOnSubdomains: false,
      );
      expect(pinConfig.hostname, 'api.exemplo.com');
    });

    test('TU-MOD-035: PinConfig pins', () {
      final pinConfig = PinConfig(
        hostname: 'api.exemplo.com',
        pins: const ['sha256/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='],
        enforceOnSubdomains: false,
      );
      expect(pinConfig.pins, hasLength(1));
    });

    test('TU-MOD-036: PinConfig com enforceOnSubdomains=false aceito', () {
      final pinConfig = PinConfig(
        hostname: 'api.exemplo.com',
        pins: const ['sha256/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='],
        enforceOnSubdomains: false,
      );
      expect(pinConfig.enforceOnSubdomains, isFalse);
    });

    test('TU-MOD-037: PinConfig criado com sucesso', () {
      final pinConfig = PinConfig(
        hostname: 'api.exemplo.com',
        pins: const ['sha256/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='],
        enforceOnSubdomains: false,
      );
      expect(pinConfig, isNotNull);
    });
  });
}
