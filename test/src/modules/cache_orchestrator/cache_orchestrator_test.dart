import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/cache_orchestrator.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/cache_repository.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
import 'package:flutter_secure_http_cache/src/modules/integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/cache_policy_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/models/cache_policy.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/cryptography_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/data_serializer.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/http_client.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/key_manager.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/models/secret_key_ref.dart';

class FakeKeyManager implements KeyManager {
  final Map<String, String> _credentials = {};

  @override
  Future<SecretKeyRef> generateKey(String alias) async => SecretKeyRef(alias: alias);

  @override
  Future<SecretKeyRef?> getKey(String alias) async => SecretKeyRef(alias: alias);

  @override
  Future<void> rotateKey(String alias) async {}

  @override
  Future<void> deleteKey(String alias) async {}

  @override
  Future<void> saveCredential({required String alias, required String value}) async {
    _credentials[alias] = value;
  }

  @override
  Future<String?> getCredential(String alias) async => _credentials[alias];

  @override
  Future<void> deleteCredential(String alias) async {
    _credentials.remove(alias);
  }
}

class FakeHttpClient implements HttpClient {
  HttpResponse? mockResponse;
  Exception? mockError;
  int callCount = 0;

  @override
  Future<HttpResponse> get({required String endpoint, Map<String, dynamic>? queryParams, Options? options}) async {
    callCount++;
    if (mockError != null) throw mockError!;
    return mockResponse ?? HttpResponse(statusCode: 200, headers: {}, body: {'data': 'network_response'});
  }

  @override
  Future<HttpResponse> post({required String endpoint, required dynamic body, Options? options}) async => throw UnimplementedError();

  @override
  Future<HttpResponse> put({required String endpoint, required dynamic body, Options? options}) async => throw UnimplementedError();

  @override
  Future<HttpResponse> delete({required String endpoint, Options? options}) async => throw UnimplementedError();

  @override
  Future<HttpResponse> patch({required String endpoint, required dynamic body, Options? options}) async => throw UnimplementedError();

  @override
  Future<void> configurePinning(List<dynamic> pins) async {}
}

class FakeCacheRepository implements CacheRepository {
  final Map<String, CacheEntry> store = {};

  @override
  Future<void> save({required String key, required CacheEntry entry}) async {
    store[key] = entry;
  }

  @override
  Future<CacheEntry?> read(String key) async => store[key];

  @override
  Future<void> delete(String key) async {
    store.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    store.clear();
  }

  @override
  Future<int> clearExpired() async {
    final now = DateTime.now();
    final expiredKeys = store.entries
        .where((e) => now.isAfter(e.value.createdAt.add(Duration(seconds: e.value.maxStorageSeconds))))
        .map((e) => e.key)
        .toList();
    for (final k in expiredKeys) {
      store.remove(k);
    }
    return expiredKeys.length;
  }

  @override
  Future<List<CacheEntry>> readAll() async => store.values.toList();
}

void main() {
  late FakeHttpClient fakeHttpClient;
  late FakeCacheRepository fakeCacheRepo;
  late CryptographyEngine cryptoEngine;
  late IntegrityAndExpirationValidator validator;
  late CachePolicyEngine policyEngine;
  late DataSerializer serializer;
  late CacheOrchestrator orchestrator;

  setUp(() {
    fakeHttpClient = FakeHttpClient();
    fakeCacheRepo = FakeCacheRepository();
    cryptoEngine = CryptographyEngineImpl(keyManager: FakeKeyManager());
    validator = IntegrityAndExpirationValidatorImpl(cryptographyEngine: cryptoEngine);
    policyEngine = CachePolicyEngineImpl(
      defaultConfig: const CacheDefaultConfig(
        ttlDuration: Duration(minutes: 5),
        maxStorageDuration: Duration(hours: 1),
      ),
    );
    serializer = DataSerializerImpl();

    orchestrator = CacheOrchestratorImpl(
      httpClient: fakeHttpClient,
      cacheRepository: fakeCacheRepo,
      integrityAndExpirationValidator: validator,
      cachePolicyEngine: policyEngine,
      cryptographyEngine: cryptoEngine,
      dataSerializerAndClassifier: serializer,
    );
  });

  group('CacheOrchestrator Strategy Tests & BVA', () {
    const testEndpoint = 'https://api.example.com/test';

    test('cacheFirst returns cached data if valid without calling network', () async {
      await orchestrator.saveCache(
        endpoint: testEndpoint,
        httpResponse: HttpResponse(statusCode: 200, headers: {}, body: {'data': 'cached_response'}),
        policy: const CachePolicy(saveCache: true, hasSensitiveData: true, ttl: Duration(minutes: 5), maxStorage: Duration(hours: 1)),
      );

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.cacheLocal);
      expect(result.body['data'], 'cached_response');
      expect(fakeHttpClient.callCount, 0);
    });

    test('cacheFirst falls back to network on cache miss', () async {
      fakeHttpClient.mockResponse = HttpResponse(statusCode: 200, headers: {}, body: {'data': 'network_data'});

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
      expect(result.body['data'], 'network_data');
      expect(fakeHttpClient.callCount, 1);
    });

    test('cacheFirst invalidates entry exceeding maxStorage and fetches from network', () async {
      final cacheKey = await cryptoEngine.encryptEndpoint(endpoint: testEndpoint);
      fakeCacheRepo.store[cacheKey] = CacheEntry(
        cacheKey: cacheKey,
        cipherText: [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
        ttlSeconds: 60,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      fakeHttpClient.mockResponse = HttpResponse(statusCode: 200, headers: {}, body: {'data': 'fresh_data'});

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
      expect(fakeHttpClient.callCount, 1);
    });

    test('cacheFirst falls back to network on TTL expired without invalidating entry if maxStorage valid', () async {
      final cacheKey = await cryptoEngine.encryptEndpoint(endpoint: testEndpoint);
      fakeCacheRepo.store[cacheKey] = CacheEntry(
        cacheKey: cacheKey,
        cipherText: [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 120)),
        ttlSeconds: 60,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      fakeHttpClient.mockResponse = HttpResponse(statusCode: 200, headers: {}, body: {'data': 'fresh_data'});

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
      expect(fakeHttpClient.callCount, 1);
    });

    test('networkFirstFallbackCache returns network response and saves cache on success', () async {
      fakeHttpClient.mockResponse = HttpResponse(statusCode: 200, headers: {}, body: {'data': 'network_first'});

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
      expect(fakeCacheRepo.store, isNotEmpty);
    });

    test('networkFirstFallbackCache falls back to local cache when network fails', () async {
      await orchestrator.saveCache(
        endpoint: testEndpoint,
        httpResponse: HttpResponse(statusCode: 200, headers: {}, body: {'data': 'fallback_cached'}),
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(minutes: 5), maxStorage: Duration(hours: 1)),
      );

      fakeHttpClient.mockError = Exception('Network connection error');

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );

      expect(result.cacheOrigin, CacheOrigin.cacheFallback);
      expect(result.body['data'], 'fallback_cached');
    });

    test('networkFirstFallbackCache serves stale cache (TTL expired, maxStorage valid) when network fails', () async {
      await orchestrator.saveCache(
        endpoint: testEndpoint,
        httpResponse: HttpResponse(statusCode: 200, headers: {}, body: {'data': 'stale_fallback'}),
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 1), maxStorage: Duration(hours: 1)),
      );

      await Future.delayed(const Duration(milliseconds: 1100));
      fakeHttpClient.mockError = Exception('Network connection error');

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );

      expect(result.cacheOrigin, CacheOrigin.cacheFallback);
      expect(result.body['data'], 'stale_fallback');
    });

    test('networkFirstFallbackCache rethrows network error if cache miss occurs on fallback', () async {
      fakeHttpClient.mockError = Exception('Network connection error');

      expect(
        () async => await orchestrator.resolve(
          endpoint: testEndpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
        ),
        throwsA(anything),
      );
    });

    test('networkOnly executes network call and does not save cache', () async {
      fakeHttpClient.mockResponse = HttpResponse(statusCode: 200, headers: {}, body: {'data': 'network_only'});

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkOnly)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
      expect(fakeCacheRepo.store, isEmpty);
    });

    test('cacheOnly returns cached response if available', () async {
      await orchestrator.saveCache(
        endpoint: testEndpoint,
        httpResponse: HttpResponse(statusCode: 200, headers: {}, body: {'data': 'cache_only_data'}),
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(minutes: 5), maxStorage: Duration(hours: 1)),
      );

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
      );

      expect(result.cacheOrigin, CacheOrigin.cacheLocal);
      expect(result.body['data'], 'cache_only_data');
      expect(fakeHttpClient.callCount, 0);
    });

    test('cacheOnly returns stale cache (TTL expired, maxStorage valid)', () async {
      await orchestrator.saveCache(
        endpoint: testEndpoint,
        httpResponse: HttpResponse(statusCode: 200, headers: {}, body: {'data': 'cache_only_stale'}),
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 1), maxStorage: Duration(hours: 1)),
      );

      await Future.delayed(const Duration(milliseconds: 1100));

      final result = await orchestrator.resolve(
        endpoint: testEndpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
      );

      expect(result.cacheOrigin, CacheOrigin.cacheLocal);
      expect(result.body['data'], 'cache_only_stale');
      expect(fakeHttpClient.callCount, 0);
    });

    test('cacheOnly throws exception on cache miss', () async {
      expect(
        () async => await orchestrator.resolve(
          endpoint: testEndpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
        ),
        throwsA(anything),
      );
    });

    test('validateAll checks entries and returns SweepReport', () async {
      // Add valid entry
      fakeCacheRepo.store['valid_key'] = CacheEntry(
        cacheKey: 'valid_key',
        cipherText: [1, 2, 3],
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      // Add expired entry
      fakeCacheRepo.store['expired_key'] = CacheEntry(
        cacheKey: 'expired_key',
        cipherText: [4, 5, 6],
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        ttlSeconds: 60,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      final report = await orchestrator.validateAll();

      expect(report.checked, 2);
      expect(report.expiredRemoved, 1);
      expect(report.corruptedRemoved, 0);
      expect(fakeCacheRepo.store.containsKey('expired_key'), isFalse);
      expect(fakeCacheRepo.store.containsKey('valid_key'), isTrue);
    });

    test('deleteAllCache clears all entries in repository', () async {
      await orchestrator.saveCache(
        endpoint: testEndpoint,
        httpResponse: HttpResponse(statusCode: 200, headers: {}, body: {'data': 'val'}),
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(minutes: 5), maxStorage: Duration(hours: 1)),
      );

      expect(fakeCacheRepo.store, isNotEmpty);
      await orchestrator.deleteAllCache();
      expect(fakeCacheRepo.store, isEmpty);
    });

    test('invalidate deletes specific endpoint entry by cache key', () async {
      await orchestrator.saveCache(
        endpoint: testEndpoint,
        httpResponse: HttpResponse(statusCode: 200, headers: {}, body: {'data': 'val'}),
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(minutes: 5), maxStorage: Duration(hours: 1)),
      );

      final cacheKey = await cryptoEngine.encryptEndpoint(endpoint: testEndpoint);
      expect(fakeCacheRepo.store, isNotEmpty);
      await orchestrator.invalidate(cacheKey);
      expect(fakeCacheRepo.store, isEmpty);
    });
  });
}
