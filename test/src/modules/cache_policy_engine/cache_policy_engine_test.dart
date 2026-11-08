import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/cache_policy_engine.dart';

void main() {
  group('CachePolicyEngineImpl Tests', () {
    test('defaultConfig fallback when options is null', () {
      final engine = CachePolicyEngineImpl(
        defaultConfig: const CacheDefaultConfig(
          ttlDuration: Duration(minutes: 10),
          maxStorageDuration: Duration(hours: 1),
          cacheStrategy: CacheStrategy.networkFirstFallbackCache,
          policyStrategy: CachePolicyStrategy.configuration,
        ),
      );

      final policy = engine.resolvePolicy(cacheOptions: null);

      expect(policy.saveCache, isTrue);
      expect(policy.ttl, const Duration(minutes: 10));
      expect(policy.maxStorage, const Duration(hours: 1));
      expect(policy.hasSensitiveData, isTrue);
    });

    test('networkOnly strategy sets saveCache to false', () {
      final engine = CachePolicyEngineImpl();

      final policy = engine.resolvePolicy(
        cacheOptions: const CacheOptions(
          strategy: CacheStrategy.networkOnly,
        ),
      );

      expect(policy.saveCache, isFalse);
    });

    test('HTTP Cache-Control max-age applies when httpHeadersFirst is used', () {
      final engine = CachePolicyEngineImpl(
        defaultConfig: const CacheDefaultConfig(
          policyStrategy: CachePolicyStrategy.httpHeadersFirst,
        ),
      );

      final policy = engine.resolvePolicy(
        cacheOptions: null,
        responseHeaders: {'cache-control': 'max-age=600'},
      );

      expect(policy.saveCache, isTrue);
      expect(policy.ttl, const Duration(seconds: 600));
    });

    test('HTTP Cache-Control no-store disables caching when httpHeadersOnly is used', () {
      final engine = CachePolicyEngineImpl(
        defaultConfig: const CacheDefaultConfig(
          policyStrategy: CachePolicyStrategy.httpHeadersOnly,
        ),
      );

      final policy = engine.resolvePolicy(
        cacheOptions: null,
        responseHeaders: {'cache-control': 'no-store'},
      );

      expect(policy.saveCache, isFalse);
    });

    test('local CacheOptions ttlOverride overrides default TTL', () {
      final engine = CachePolicyEngineImpl(
        defaultConfig: const CacheDefaultConfig(
          ttlDuration: Duration(minutes: 5),
        ),
      );

      final policy = engine.resolvePolicy(
        cacheOptions: const CacheOptions(
          ttlOverride: Duration(minutes: 60),
          hasSensitiveData: false,
        ),
      );

      expect(policy.ttl, const Duration(minutes: 60));
      expect(policy.hasSensitiveData, isFalse);
    });

    test('allowStaleCache is true for cacheOnly and networkFirstFallbackCache strategies', () {
      final engine = CachePolicyEngineImpl();

      expect(engine.allowStaleCache(CacheStrategy.cacheOnly), isTrue);
      expect(engine.allowStaleCache(CacheStrategy.networkFirstFallbackCache), isTrue);
      expect(engine.allowStaleCache(CacheStrategy.cacheFirst), isFalse);
      expect(engine.allowStaleCache(CacheStrategy.networkOnly), isFalse);
      expect(engine.allowStaleCache(null), isTrue); // fallback to defaultConfig (networkFirstFallbackCache)
    });
  });
}
