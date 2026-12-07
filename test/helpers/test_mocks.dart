import 'dart:typed_data';
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/cache_policy_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/models/cache_policy.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/cache_repository.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/cryptography_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/models/encrypted_payload.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/data_serializer.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/models/cacheable_data.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/http_client.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'package:flutter_secure_http_cache/src/modules/integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/key_manager.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/models/secret_key_ref.dart';
import 'package:flutter_secure_http_cache/src/modules/root_integrity_validator/root_integrity_validator.dart';

import 'test_fixtures.dart';

class FakeClock {
  DateTime _currentTime;

  FakeClock([DateTime? initialTime]) : _currentTime = initialTime ?? TestFixtures.t0;

  DateTime now() => _currentTime;

  void advance(Duration duration) {
    _currentTime = _currentTime.add(duration);
  }

  void setTime(DateTime time) {
    _currentTime = time;
  }
}

class TestNonceSource {
  List<int>? fixedNonce;
  bool isSequential = false;

  List<int> generateNonce() {
    if (fixedNonce != null) {
      return List<int>.from(fixedNonce!);
    }
    return [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
  }
}

class InMemoryCacheRepository implements CacheRepository {
  final Map<String, CacheEntry> store = {};
  Exception? errorToThrow;

  @override
  Future<void> save({required String key, required CacheEntry entry}) async {
    if (errorToThrow != null) throw errorToThrow!;
    store[key] = entry;
  }

  @override
  Future<CacheEntry?> read(String key) async {
    if (errorToThrow != null) throw errorToThrow!;
    return store[key];
  }

  @override
  Future<void> delete(String key) async {
    if (errorToThrow != null) throw errorToThrow!;
    store.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    if (errorToThrow != null) throw errorToThrow!;
    store.clear();
  }

  @override
  Future<int> clearExpired() async {
    if (errorToThrow != null) throw errorToThrow!;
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
  Future<List<CacheEntry>> readAll() async {
    if (errorToThrow != null) throw errorToThrow!;
    return store.values.toList();
  }
}

class FakeKeyManager implements KeyManager {
  final Map<String, String> credentials = {};
  final Set<String> keys = {};
  Exception? errorToThrow;
  bool isUnsupportedPlatform = false;

  @override
  Future<SecretKeyRef> generateKey(String alias) async {
    if (isUnsupportedPlatform) throw Exception('UnsupportedPlatformError');
    if (errorToThrow != null) throw errorToThrow!;
    keys.add(alias);
    return SecretKeyRef(alias: alias);
  }

  @override
  Future<SecretKeyRef?> getKey(String alias) async {
    if (isUnsupportedPlatform) throw Exception('UnsupportedPlatformError');
    if (errorToThrow != null) throw errorToThrow!;
    if (!keys.contains(alias)) return null;
    return SecretKeyRef(alias: alias);
  }

  @override
  Future<void> saveCredential({required String alias, required String value}) async {
    if (isUnsupportedPlatform) throw Exception('UnsupportedPlatformError');
    if (errorToThrow != null) throw errorToThrow!;
    credentials[alias] = value;
  }

  @override
  Future<String?> getCredential(String alias) async {
    if (isUnsupportedPlatform) throw Exception('UnsupportedPlatformError');
    if (errorToThrow != null) throw errorToThrow!;
    return credentials[alias];
  }
}

class StubHttpClient implements HttpClient {
  HttpResponse? mockResponse;
  Exception? mockError;
  int callCount = 0;
  List<dynamic>? configuredPins;

  String? lastGetEndpoint;
  Map<String, dynamic>? lastGetQueryParams;
  Options? lastGetOptions;

  String? lastPostEndpoint;
  dynamic lastPostBody;

  String? lastPutEndpoint;
  dynamic lastPutBody;

  String? lastDeleteEndpoint;

  String? lastPatchEndpoint;
  dynamic lastPatchBody;

  void _validateEndpoint(String endpoint) {
    final trimmed = endpoint.trim();
    if (trimmed.isEmpty) {
      throw FormatException('Endpoint cannot be empty');
    }
    final uri = Uri.parse(trimmed);
    if (!uri.hasScheme ||
        uri.scheme.toLowerCase() != 'https' ||
        !uri.hasAuthority ||
        uri.host.isEmpty) {
      throw FormatException('Invalid or insecure endpoint URL: $endpoint');
    }
  }

  @override
  Future<HttpResponse> get({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
    _validateEndpoint(endpoint);
    callCount++;
    lastGetEndpoint = endpoint;
    lastGetQueryParams = queryParams;
    lastGetOptions = options;
    if (mockError != null) throw mockError!;
    return mockResponse ?? TestFixtures.respOk;
  }

  @override
  Future<HttpResponse> post({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    _validateEndpoint(endpoint);
    callCount++;
    lastPostEndpoint = endpoint;
    lastPostBody = body;
    if (mockError != null) throw mockError!;
    return mockResponse ?? HttpResponse(statusCode: 201, headers: {}, body: {'id': 1});
  }

  @override
  Future<HttpResponse> put({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    _validateEndpoint(endpoint);
    callCount++;
    lastPutEndpoint = endpoint;
    lastPutBody = body;
    if (mockError != null) throw mockError!;
    return mockResponse ?? HttpResponse(statusCode: 200, headers: {}, body: {'updated': true});
  }

  @override
  Future<HttpResponse> delete({
    required String endpoint,
    Options? options,
  }) async {
    _validateEndpoint(endpoint);
    callCount++;
    lastDeleteEndpoint = endpoint;
    if (mockError != null) throw mockError!;
    return mockResponse ?? HttpResponse(statusCode: 204, headers: {}, body: null);
  }

  @override
  Future<HttpResponse> patch({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    _validateEndpoint(endpoint);
    callCount++;
    lastPatchEndpoint = endpoint;
    lastPatchBody = body;
    if (mockError != null) throw mockError!;
    return mockResponse ?? HttpResponse(statusCode: 200, headers: {}, body: {'patched': true});
  }

  @override
  Future<void> configurePinning(List<dynamic> pins) async {
    configuredPins = pins;
  }
}

class SpyCryptographyEngine implements CryptographyEngine {
  final CryptographyEngine realEngine;
  int encryptCalls = 0;
  int decryptCalls = 0;
  int encryptEndpointCalls = 0;

  DateTime? lastEncryptCreatedAt;
  int? lastEncryptTtlSeconds;
  int? lastEncryptMaxStorageSeconds;
  String? lastEncryptCacheKey;

  DateTime? lastDecryptCreatedAt;
  int? lastDecryptTtlSeconds;
  int? lastDecryptMaxStorageSeconds;
  String? lastDecryptCacheKey;

  SpyCryptographyEngine(this.realEngine);

  @override
  Future<EncryptedPayload> encrypt({
    required List<int> plainText,
    required DateTime createdAt,
    required int ttlSeconds,
    required int maxStorageSeconds,
    required String cacheKey,
  }) async {
    encryptCalls++;
    lastEncryptCreatedAt = createdAt;
    lastEncryptTtlSeconds = ttlSeconds;
    lastEncryptMaxStorageSeconds = maxStorageSeconds;
    lastEncryptCacheKey = cacheKey;
    return realEngine.encrypt(
      plainText: plainText,
      createdAt: createdAt,
      ttlSeconds: ttlSeconds,
      maxStorageSeconds: maxStorageSeconds,
      cacheKey: cacheKey,
    );
  }

  @override
  Future<List<int>> decrypt({
    required EncryptedPayload payload,
    required DateTime createdAt,
    required int ttlSeconds,
    required int maxStorageSeconds,
    required String cacheKey,
  }) async {
    decryptCalls++;
    lastDecryptCreatedAt = createdAt;
    lastDecryptTtlSeconds = ttlSeconds;
    lastDecryptMaxStorageSeconds = maxStorageSeconds;
    lastDecryptCacheKey = cacheKey;
    return realEngine.decrypt(
      payload: payload,
      createdAt: createdAt,
      ttlSeconds: ttlSeconds,
      maxStorageSeconds: maxStorageSeconds,
      cacheKey: cacheKey,
    );
  }

  @override
  Future<String> encryptEndpoint({
    required String endpoint,
    Map<String, dynamic>? queryParams,
  }) async {
    encryptEndpointCalls++;
    return realEngine.encryptEndpoint(endpoint: endpoint, queryParams: queryParams);
  }

  @override
  Future<List<int>> generateNonce() => realEngine.generateNonce();
}

class StubPolicyEngine implements CachePolicyEngine {
  CachePolicy? mockPolicy;
  bool? mockAllowStale;

  @override
  CachePolicy resolvePolicy({
    CacheOptions? cacheOptions,
    Map<String, String>? responseHeaders,
  }) {
    return mockPolicy ??
        const CachePolicy(
          saveCache: true,
          hasSensitiveData: true,
          ttl: Duration(seconds: 300),
          maxStorage: Duration(seconds: 3600),
        );
  }

  @override
  bool allowStaleCache(CacheStrategy? strategy) {
    return mockAllowStale ?? (strategy == CacheStrategy.networkFirstFallbackCache || strategy == CacheStrategy.cacheOnly);
  }
}

class StubValidator implements IntegrityAndExpirationValidator {
  bool? mockIsExpired;
  bool? mockIsTtlExpired;
  bool? mockIsCorrupted;
  Exception? mockError;

  @override
  Future<bool> isExpired({required CacheEntry entry, DateTime? now}) async {
    if (mockError != null) throw mockError!;
    return mockIsExpired ?? false;
  }

  @override
  Future<bool> isTtlExpired({required CacheEntry entry, DateTime? now}) async {
    if (mockError != null) throw mockError!;
    return mockIsTtlExpired ?? false;
  }

  @override
  Future<bool> isCorrupted(CacheEntry entry) async {
    if (mockError != null) throw mockError!;
    return mockIsCorrupted ?? false;
  }
}

class StubSerializer implements DataSerializer {
  CacheableData? mockData;
  dynamic mockBody;
  Exception? mockError;

  @override
  Future<CacheableData> toCacheable(HttpResponse httpResponse) async {
    if (mockError != null) throw mockError!;
    return mockData ?? CacheableData(rawBytes: Uint8List.fromList([1, 2, 3]), contentType: 'application/json');
  }

  @override
  Future<dynamic> fromCacheable(CacheableData data) async {
    if (mockError != null) throw mockError!;
    return mockBody ?? {'id': 1};
  }
}

class FakeEnvironmentProbe implements RootIntegrityValidator {
  bool isCompromised = false;
  Exception? errorToThrow;

  @override
  Future<bool> isDeviceCompromised() async {
    if (errorToThrow != null) throw errorToThrow!;
    return isCompromised;
  }
}
