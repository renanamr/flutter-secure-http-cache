import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/http_client.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';

import '../cache_policy_engine/models/cache_policy.dart';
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
  Future<void> invalidate(String cacheKey);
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
    final strategy =
        options?.cache.strategy ?? CacheStrategy.networkFirstFallbackCache;

    switch (strategy) {
      case CacheStrategy.cacheFirst:
        return _handleCacheFirst(
          endpoint: endpoint,
          queryParams: queryParams,
          options: options,
        );
      case CacheStrategy.networkFirstFallbackCache:
        return _handleNetworkFirstFallbackCache(
          endpoint: endpoint,
          queryParams: queryParams,
          options: options,
        );
      case CacheStrategy.networkOnly:
        return _handleNetworkOnly(
          endpoint: endpoint,
          queryParams: queryParams,
          options: options,
        );
      case CacheStrategy.cacheOnly:
        return _handleCacheOnly(
          endpoint: endpoint,
          queryParams: queryParams,
          options: options,
        );
    }
  }

  @override
  Future<SweepReport> validateAll() async {
    final expiredRemoved = await cacheRepository.clearExpired();

    final allEntries = await cacheRepository.readAll();
    final totalChecked = allEntries.length + expiredRemoved;
    int corruptedRemoved = 0;

    for (final entry in allEntries) {
      if (await integrityAndExpirationValidator.isCorrupted(entry)) {
        await invalidate(entry.cacheKey);
        corruptedRemoved++;
      }
    }

    return SweepReport(
      checked: totalChecked,
      expiredRemoved: expiredRemoved,
      corruptedRemoved: corruptedRemoved,
    );
  }

  @override
  Future<void> invalidate(String cacheKey) async {
    if (cacheKey.isEmpty) {
      throw ArgumentError('Cache key cannot be empty');
    }
    await cacheRepository.delete(cacheKey);
  }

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
      throw Exception('Cache miss: No cached entry found for endpoint: $endpoint');
    }

    if (await integrityAndExpirationValidator.isTtlExpired(entry: entry)) {
      if (!cachePolicyEngine.allowStaleCache(options?.cache.strategy)) {
        throw Exception('Cache invalid (TTL expired) for endpoint: $endpoint');
      }
    }

    if (await integrityAndExpirationValidator.isExpired(entry: entry)) {
      await invalidate(cacheKey);
      throw Exception('Cache invalid (expired) for endpoint: $endpoint');
    }

    if (await integrityAndExpirationValidator.isCorrupted(entry)) {
      await invalidate(cacheKey);
      throw Exception('Cache invalid (corrupted) for endpoint: $endpoint');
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
        maxStorageSeconds: entry.maxStorageSeconds,
        cacheKey: cacheKey,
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

    final strategy = options?.cache.strategy;
    final origin = strategy == CacheStrategy.networkFirstFallbackCache
        ? CacheOrigin.cacheFallback
        : CacheOrigin.cacheLocal;

    return CacheResult(
      json: body,
      origin: origin,
    );
  }

  @override
  Future<void> saveCache({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    required HttpResponse httpResponse,
    required CachePolicy policy,
  }) async {
    if (!policy.saveCache) return;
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
        maxStorageSeconds: policy.maxStorage.inSeconds,
        cacheKey: cacheKey,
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

  Future<RequestResult> _handleCacheFirst({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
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
        cacheOrigin: CacheOrigin.cacheLocal,
      );
    } catch (_) {
      return _fetchFromNetwork(
        endpoint: endpoint,
        queryParams: queryParams,
        options: options,
      );
    }
  }

  Future<RequestResult> _handleNetworkFirstFallbackCache({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
    try {
      return await _fetchFromNetwork(
        endpoint: endpoint,
        queryParams: queryParams,
        options: options,
      );
    } catch (networkError) {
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

  Future<RequestResult> _handleNetworkOnly({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
    return await _fetchFromNetwork(
      endpoint: endpoint,
      options: options,
      queryParams: queryParams,
    );
  }

  Future<RequestResult> _handleCacheOnly({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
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
        cacheOrigin: CacheOrigin.cacheLocal,
      );
    } catch (e) {
      throw Exception('CacheOnly strategy failed: ${e.toString()}');
    }
  }

  Future<RequestResult> _fetchFromNetwork({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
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
      try {
        await saveCache(
          endpoint: endpoint,
          queryParams: queryParams,
          httpResponse: httpResponse,
          policy: policy,
        );
      } catch (_) {
        // Repository save failure does not prevent delivering network response (DP-08)
      }
    }

    return RequestResult(
      statusCode: httpResponse.statusCode,
      headers: httpResponse.headers,
      body: httpResponse.body,
      cacheOrigin: CacheOrigin.network,
    );
  }
}
