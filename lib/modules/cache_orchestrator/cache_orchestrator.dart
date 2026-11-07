import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/modules/http_client_module/http_client.dart';
import 'package:flutter_secure_http_cache/modules/http_client_module/models/http_response.dart';

import 'models/cache_orchestrator_models.dart';
import '../cache_repository/cache_repository.dart';
import '../cache_repository/models/cache_entry.dart';
import '../integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import '../cache_policy_engine/cache_policy_engine.dart';
import '../cryptography_engine/cryptography_engine.dart';
import '../cryptography_engine/models/encrypted_payload.dart';
import '../data_serializer/data_serializer.dart';
import '../data_serializer/models/cacheable_data.dart';

abstract interface class CacheOrchestrator {
  Future<RequestResult> resolve({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  });
  Future<SweepReport> validateAll();
  Future<void> invalidate(String endpoint);
  Future<void> deleteAllCache();
  Future<CacheResult> getCache({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  });
  Future<void> saveCache({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    required HttpResponse httpResponse,
    required CachePolicy policy,
  });
}

class CacheOrchestratorImpl implements CacheOrchestrator {
  final CacheRepository cacheRepository;
  final IntegrityAndExpirationValidator integrityAndExpirationValidator;
  final CachePolicyEngine cachePolicyEngine;
  final CryptographyEngine cryptographyEngine;
  final DataSerializer dataSerializerAndClassifier;
  final HttpClient httpClient;

  CacheOrchestratorImpl({
    required this.httpClient,
    required this.cacheRepository,
    required this.integrityAndExpirationValidator,
    required this.cachePolicyEngine,
    required this.cryptographyEngine,
    required this.dataSerializerAndClassifier,
  });

  @override
  Future<RequestResult> resolve({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
    try {
      final httpResponse = await httpClient.get(
        endpoint: endpoint,
        queryParams: queryParams,
        options: options,
      );

      final policy = cachePolicyEngine.resolvePolicy(
        cacheOptions: options?.cache,
        responseHeaders: httpResponse.headers,
      );

      if (policy.saveCache) {
        await saveCache(
          endpoint: endpoint,
          queryParams: queryParams,
          httpResponse: httpResponse,
          policy: policy,
        );
      }

      return RequestResult(
        statusCode: httpResponse.statusCode,
        headers: httpResponse.headers,
        body: httpResponse.body,
        cacheOrigin: CacheOrigin.network,
      );
    } catch (e) {
      try {
        final cacheResult = await getCache(
          endpoint: endpoint,
          queryParams: queryParams,
          options: options,
        );
        return RequestResult(
          statusCode: 200,
          headers: {},
          body: cacheResult.json,
          cacheOrigin: CacheOrigin.cacheFallback,
        );
      } catch (_) {
        rethrow;
      }
    }
  }

  @override
  Future<SweepReport> validateAll() => throw UnimplementedError();

  @override
  Future<void> invalidate(String endpoint) => throw UnimplementedError();

  @override
  Future<void> deleteAllCache() => cacheRepository.deleteAll();

  @override
  Future<CacheResult> getCache({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
    final cacheKey = await cryptographyEngine.encryptEndpoint(
      endpoint: endpoint,
      queryParams: queryParams,
    );

    final entry = await cacheRepository.read(cacheKey);
    if (entry == null) {
      throw Exception('Cache miss for endpoint: $endpoint');
    }

    List<int> rawBytes;

    if (entry.keyAlias != null) {
      final encryptedPayload = EncryptedPayload(
        cipherText: entry.cipherText,
        encryptNonce: entry.encryptNonce!,
        authTag: entry.authTag!,
        keyAlias: entry.keyAlias!,
        algorithmId: 'AES-256-GCM',
      );

      rawBytes = await cryptographyEngine.decrypt(
        payload: encryptedPayload,
        createdAt: entry.createdAt,
        ttlSeconds: entry.ttlSeconds,
      );
    } else {
      rawBytes = entry.cipherText;
    }

    final body = await dataSerializerAndClassifier.fromCacheable(
      CacheableData(
        rawBytes: rawBytes,
        contentType: 'application/json',
      ),
    );

    return CacheResult(
      json: body,
      origin: CacheOrigin.cacheLocal,
    );
  }

  @override
  Future<void> saveCache({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    required HttpResponse httpResponse,
    required CachePolicy policy,
  }) async {
    final cacheKey = await cryptographyEngine.encryptEndpoint(
      endpoint: endpoint,
      queryParams: queryParams,
    );

    final cacheableData =
        await dataSerializerAndClassifier.toCacheable(httpResponse);

    final now = DateTime.now();
    CacheEntry entry;

    if (policy.hasSensitiveData) {
      final encryptedPayload = await cryptographyEngine.encrypt(
        plainText: cacheableData.rawBytes,
        createdAt: now,
        ttlSeconds: policy.ttl.inSeconds,
      );

      entry = CacheEntry(
        cacheKey: cacheKey,
        cipherText: encryptedPayload.cipherText,
        encryptNonce: encryptedPayload.encryptNonce,
        authTag: encryptedPayload.authTag,
        keyAlias: encryptedPayload.keyAlias,
        createdAt: now,
        ttlSeconds: policy.ttl.inSeconds,
        maxStorageSeconds: policy.maxStorage.inSeconds,
        schemaVersion: 1,
      );
    } else {
      entry = CacheEntry(
        cacheKey: cacheKey,
        cipherText: cacheableData.rawBytes,
        createdAt: now,
        ttlSeconds: policy.ttl.inSeconds,
        maxStorageSeconds: policy.maxStorage.inSeconds,
        schemaVersion: 1,
      );
    }

    await cacheRepository.save(key: cacheKey, entry: entry);
  }
}
