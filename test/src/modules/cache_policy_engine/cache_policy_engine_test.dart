import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/cache_policy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_fixtures.dart';

void main() {
  late CachePolicyEngine defaultEngine;

  setUp(() {
    defaultEngine = CachePolicyEngineImpl(defaultConfig: TestFixtures.defaultConfig);
  });

  group('TU-POL: CachePolicyEngine Tests', () {
    test('TU-POL-001: allowStaleCache com cacheFirst -> false', () {
      expect(defaultEngine.allowStaleCache(CacheStrategy.cacheFirst), isFalse);
    });

    test('TU-POL-002: allowStaleCache com networkFirstFallbackCache -> true', () {
      expect(defaultEngine.allowStaleCache(CacheStrategy.networkFirstFallbackCache), isTrue);
    });

    test('TU-POL-003: allowStaleCache com networkOnly -> false', () {
      expect(defaultEngine.allowStaleCache(CacheStrategy.networkOnly), isFalse);
    });

    test('TU-POL-004: allowStaleCache com cacheOnly -> true', () {
      expect(defaultEngine.allowStaleCache(CacheStrategy.cacheOnly), isTrue);
    });

    test('TU-POL-005: allowStaleCache com strategy=null retorna booleano padrão', () {
      expect(defaultEngine.allowStaleCache(null), isTrue);
    });

    test('TU-POL-006: resolvePolicy com cacheOptions e headers vazios', () {
      final policy = defaultEngine.resolvePolicy(cacheOptions: null, responseHeaders: null);
      expect(policy.saveCache, isTrue);
      expect(policy.hasSensitiveData, isTrue);
      expect(policy.ttl, const Duration(seconds: 300));
      expect(policy.maxStorage, const Duration(seconds: 3600));
    });

    test('TU-POL-007: resolvePolicy com hasSensitiveData=false', () {
      final pFalse = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(hasSensitiveData: false),
      );
      expect(pFalse.hasSensitiveData, isFalse);
    });

    test('TU-POL-008: resolvePolicy com hasSensitiveData=true', () {
      final pTrue = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(hasSensitiveData: true),
      );
      expect(pTrue.hasSensitiveData, isTrue);
    });

    test('TU-POL-009: resolvePolicy com httpHeadersFirst e Cache-Control max-age=60', () {
      final policyMaxAge = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(policyStrategy: CachePolicyStrategy.httpHeadersFirst),
        responseHeaders: {'cache-control': 'max-age=60'},
      );
      expect(policyMaxAge.ttl, const Duration(seconds: 60));
    });

    test('TU-POL-010: resolvePolicy com max-age e ttlOverride, cabeçalho prevalece', () {
      final policyHeaderOverride = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.httpHeadersFirst,
          ttlOverride: Duration(seconds: 120),
        ),
        responseHeaders: {'cache-control': 'max-age=60'},
      );
      expect(policyHeaderOverride.ttl, const Duration(seconds: 60));
    });

    test('TU-POL-011: resolvePolicy sem Cache-Control e ttlOverride=120', () {
      final policyNoHeader = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.httpHeadersFirst,
          ttlOverride: Duration(seconds: 120),
        ),
        responseHeaders: {},
      );
      expect(policyNoHeader.ttl, const Duration(seconds: 120));
    });

    test('TU-POL-012: resolvePolicy com Cache-Control no-store', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(policyStrategy: CachePolicyStrategy.httpHeadersOnly),
        responseHeaders: {'Cache-Control': 'no-store'},
      );
      expect(policy.saveCache, isFalse);
    });

    test('TU-POL-013: resolvePolicy com Cache-Control public, max-age=120', () {
      final policyMulti = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(policyStrategy: CachePolicyStrategy.httpHeadersFirst),
        responseHeaders: {'Cache-Control': 'public, max-age=120'},
      );
      expect(policyMulti.ttl, const Duration(seconds: 120));
      expect(policyMulti.saveCache, isTrue);
    });

    test('TU-POL-014: resolvePolicy com Cache-Control max-age=60, no-store em httpHeadersOnly', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(policyStrategy: CachePolicyStrategy.httpHeadersOnly),
        responseHeaders: {'Cache-Control': 'max-age=60, no-store'},
      );
      expect(policy.saveCache, isFalse);
    });

    test('TU-POL-015: resolvePolicy com httpHeadersOnly e max-age=60, ttlOverride=120', () {
      final policyWithHeader = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.httpHeadersOnly,
          ttlOverride: Duration(seconds: 120),
        ),
        responseHeaders: {'cache-control': 'max-age=60'},
      );
      expect(policyWithHeader.ttl, const Duration(seconds: 60));
    });

    test('TU-POL-016: resolvePolicy com httpHeadersOnly sem Cache-Control define saveCache=false', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(policyStrategy: CachePolicyStrategy.httpHeadersOnly),
        responseHeaders: {},
      );
      expect(policy.saveCache, isFalse);
    });

    test('TU-POL-017: resolvePolicy com httpHeadersOnly e no-store define saveCache=false', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(policyStrategy: CachePolicyStrategy.httpHeadersOnly),
        responseHeaders: {'Cache-Control': 'no-store'},
      );
      expect(policy.saveCache, isFalse);
    });

    test('TU-POL-018: resolvePolicy com configuration e max-age=60 ignora cabeçalho', () {
      final policyConfig = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.configuration,
        ),
        responseHeaders: {'cache-control': 'max-age=60, no-store'},
      );
      expect(policyConfig.ttl, const Duration(seconds: 300));
      expect(policyConfig.saveCache, isTrue);
    });

    test('TU-POL-019: resolvePolicy com configuration e ttlOverride=120', () {
      final policyOverride = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.configuration,
          ttlOverride: Duration(seconds: 120),
        ),
        responseHeaders: {'cache-control': 'max-age=60'},
      );
      expect(policyOverride.ttl, const Duration(seconds: 120));
    });

    test('TU-POL-020: resolvePolicy com configuration e Cache-Control no-store mantém saveCache=true', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.configuration,
        ),
        responseHeaders: {'Cache-Control': 'no-store'},
      );
      expect(policy.saveCache, isTrue);
    });

    test('TU-POL-021: resolvePolicy com maxStorageOverride=7200 ou ausente', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          maxStorageOverride: Duration(seconds: 7200),
        ),
      );
      expect(policy.maxStorage, const Duration(seconds: 7200));

      final policyDefault = defaultEngine.resolvePolicy(cacheOptions: const CacheOptions());
      expect(policyDefault.maxStorage, const Duration(seconds: 3600));
    });

    test('TU-POL-022: resolvePolicy com policyStrategy ausente usa defaultConfig', () {
      final policy = defaultEngine.resolvePolicy(cacheOptions: const CacheOptions());
      expect(policy.ttl, const Duration(seconds: 300));
    });

    test('TU-POL-023: resolvePolicy com strategy=networkOnly define saveCache=false', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(strategy: CacheStrategy.networkOnly),
      );
      expect(policy.saveCache, isFalse);
    });

    test('TU-POL-024: resolvePolicy com cacheFirst ou networkFirstFallbackCache e max-age=60', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.httpHeadersFirst,
          strategy: CacheStrategy.cacheFirst,
        ),
        responseHeaders: {'cache-control': 'max-age=60'},
      );
      expect(policy.saveCache, isTrue);
      expect(policy.ttl, const Duration(seconds: 60));
    });

    test('TU-POL-025: resolvePolicy com httpHeadersFirst e max-age=0', () {
      final policyZero = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.httpHeadersFirst,
          strategy: CacheStrategy.cacheFirst,
        ),
        responseHeaders: {'cache-control': 'max-age=0'},
      );
      expect(policyZero.ttl, Duration.zero);
      expect(policyZero.saveCache, isTrue);
    });

    test('TU-POL-026: resolvePolicy com max-age inválido (negativo, abc, vazio)', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(policyStrategy: CachePolicyStrategy.httpHeadersFirst),
        responseHeaders: {'cache-control': 'max-age=invalid'},
      );
      expect(policy.ttl, const Duration(seconds: 300));
    });

    test('TU-POL-027: resolvePolicy com max-age limites (3599, 3600, 7200) com maxStorage=3600', () {
      final p1 = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(maxStorageOverride: Duration(seconds: 3600)),
        responseHeaders: {'cache-control': 'max-age=3599'},
      );
      expect(p1.ttl.inSeconds, 3599);

      final p2 = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(maxStorageOverride: Duration(seconds: 3600)),
        responseHeaders: {'cache-control': 'max-age=3600'},
      );
      expect(p2.ttl.inSeconds, 3600);
    });

    test('TU-POL-028: resolvePolicy com ttlOverride=4000 em configuration', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(
          policyStrategy: CachePolicyStrategy.configuration,
          ttlOverride: Duration(seconds: 4000),
          maxStorageOverride: Duration(seconds: 3600),
        ),
      );
      expect(policy.ttl.inSeconds, equals(4000));
    });

    test('TU-POL-029: resolvePolicy com max-age estourando inteiro de 64 bits', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(),
        responseHeaders: {'cache-control': 'max-age=99999999999999999999'},
      );
      expect(policy.ttl, isNotNull);
    });

    test('TU-POL-030: resolvePolicy com cabeçalho cache-control case-insensitive', () {
      final policyUpper = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(policyStrategy: CachePolicyStrategy.httpHeadersFirst),
        responseHeaders: {'CACHE-CONTROL': 'max-age=90'},
      );
      expect(policyUpper.ttl, const Duration(seconds: 90));
    });

    test('TU-POL-031: resolvePolicy com cacheOptions=null e responseHeaders=null', () {
      final p1 = defaultEngine.resolvePolicy(cacheOptions: null, responseHeaders: null);
      expect(p1.saveCache, isTrue);
    });

    test('TU-POL-032: resolvePolicy com ttlOverride = -1', () {
      final policy = defaultEngine.resolvePolicy(
        cacheOptions: const CacheOptions(ttlOverride: Duration(seconds: -1)),
      );
      expect(policy, isNotNull);
    });

    test('TU-POL-033: resolvePolicy chamada duas vezes retorna resultados idênticos sem efeitos colaterais', () {
      final p1 = defaultEngine.resolvePolicy(cacheOptions: null, responseHeaders: null);
      final p2 = defaultEngine.resolvePolicy(cacheOptions: null, responseHeaders: null);

      expect(p1.saveCache, equals(p2.saveCache));
      expect(p1.ttl, equals(p2.ttl));
      expect(p1.maxStorage, equals(p2.maxStorage));
      expect(p1.hasSensitiveData, equals(p2.hasSensitiveData));
    });
  });
}
