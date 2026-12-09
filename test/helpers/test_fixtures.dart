import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';

class TestFixtures {
  static final DateTime t0 = DateTime.parse('2026-01-01T00:00:00Z');
  static const String endpoint = 'https://api.exemplo.com/v1/notas';
  static const Map<String, dynamic> params = {'page': '1'};
  static const String key =
      'c81bf9c07c0ac62f3454daef708ac6f4ae9032fa46b265bbd0608416aab98d23';
  static const int ttlSeconds = 300;
  static const Duration ttl = Duration(seconds: 300);
  static const int maxStorageSeconds = 3600;
  static const Duration maxStorage = Duration(seconds: 3600);
  static const String alias = 'cache_key_v1';
  static const Map<String, dynamic> body = {'id': 1, 'titulo': 'Olá'};
  static const String marcadorSensivel = 'MARCADOR_SENSIVEL_7f3a';

  static const CacheDefaultConfig defaultConfig = CacheDefaultConfig(
    ttlDuration: Duration(seconds: 300),
    maxStorageDuration: Duration(seconds: 3600),
    cacheStrategy: CacheStrategy.networkFirstFallbackCache,
    policyStrategy: CachePolicyStrategy.httpHeadersFirst,
  );

  static CacheEntry get defaultCacheEntry => CacheEntry(
        cacheKey: key,
        cipherText: [10, 20, 30, 40],
        encryptNonce: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: alias,
        createdAt: t0,
        ttlSeconds: ttlSeconds,
        maxStorageSeconds: maxStorageSeconds,
        schemaVersion: 1,
      );

  static HttpResponse get respOk => HttpResponse(
        statusCode: 200,
        headers: const {'Cache-Control': 'max-age=300'},
        body: body,
      );
}
