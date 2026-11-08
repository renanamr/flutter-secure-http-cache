import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/models/cache_policy.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/models/encrypted_payload.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/models/cacheable_data.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/pin_config.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/models/secret_key_ref.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/models/cache_result.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/models/sweep_report.dart';

void main() {
  group('Models Serialization & Initialization Tests', () {
    test('CacheEntry toJson and fromJson roundtrip for unencrypted entry', () {
      final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      final entry = CacheEntry(
        cacheKey: 'key_123',
        cipherText: [10, 20, 30, 40],
        createdAt: now,
        ttlSeconds: 300,
        maxStorageSeconds: 600,
        schemaVersion: 1,
      );

      final json = entry.toJson();
      expect(json['cache_key'], 'key_123');
      expect(json['cipher_text'], isA<Uint8List>());
      expect(json['encrypt_nonce'], isNull);
      expect(json['auth_tag'], isNull);
      expect(json['key_alias'], isNull);
      expect(json['created_at'], 1700000000000);

      final reconstructed = CacheEntry.fromJson(json);
      expect(reconstructed.cacheKey, 'key_123');
      expect(reconstructed.cipherText, equals([10, 20, 30, 40]));
      expect(reconstructed.createdAt, equals(now));
      expect(reconstructed.ttlSeconds, 300);
      expect(reconstructed.maxStorageSeconds, 600);
    });

    test('CacheEntry toJson and fromJson roundtrip for encrypted entry', () {
      final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      final entry = CacheEntry(
        cacheKey: 'enc_key_123',
        cipherText: [1, 2, 3],
        encryptNonce: [4, 5, 6],
        authTag: [7, 8, 9],
        keyAlias: 'alias_abc',
        createdAt: now,
        ttlSeconds: 120,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );

      final json = entry.toJson();
      expect(json['key_alias'], 'alias_abc');
      expect(json['encrypt_nonce'], isNotNull);
      expect(json['auth_tag'], isNotNull);

      final reconstructed = CacheEntry.fromJson(json);
      expect(reconstructed.keyAlias, 'alias_abc');
      expect(reconstructed.encryptNonce, equals([4, 5, 6]));
      expect(reconstructed.authTag, equals([7, 8, 9]));
    });

    test('CacheDefaultConfig default values', () {
      const config = CacheDefaultConfig();
      expect(config.ttlDuration, Duration.zero);
      expect(config.maxStorageDuration, Duration.zero);
      expect(config.cacheStrategy, CacheStrategy.networkFirstFallbackCache);
      expect(config.policyStrategy, CachePolicyStrategy.httpHeadersFirst);
    });

    test('CachePolicy properties', () {
      const policy = CachePolicy(
        saveCache: true,
        hasSensitiveData: true,
        ttl: Duration(minutes: 5),
        maxStorage: Duration(hours: 1),
      );

      expect(policy.saveCache, isTrue);
      expect(policy.hasSensitiveData, isTrue);
      expect(policy.ttl, const Duration(minutes: 5));
      expect(policy.maxStorage, const Duration(hours: 1));
    });

    test('EncryptedPayload properties', () {
      final payload = EncryptedPayload(
        cipherText: [1],
        encryptNonce: [2],
        authTag: [3],
        keyAlias: 'a',
        algorithmId: 'AES-256-GCM',
      );

      expect(payload.algorithmId, 'AES-256-GCM');
    });

    test('HttpResponse and CacheableData', () {
      final response = HttpResponse(statusCode: 200, headers: {'h': 'v'}, body: 'body');
      expect(response.statusCode, 200);

      final data = CacheableData(rawBytes: [1, 2], contentType: 'app/json');
      expect(data.contentType, 'app/json');
    });

    test('SecretKeyRef, PinConfig, RequestResult, SweepReport, CacheResult', () {
      final keyRef = SecretKeyRef(alias: 'my_alias');
      expect(keyRef.alias, 'my_alias');

      final pin = PinConfig(hostname: 'example.com', pins: ['p1'], enforceOnSubdomains: true);
      expect(pin.hostname, 'example.com');

      final result = RequestResult(statusCode: 200, headers: {}, body: 'b', cacheOrigin: CacheOrigin.network);
      expect(result.cacheOrigin, CacheOrigin.network);

      final sweep = SweepReport(checked: 10, expiredRemoved: 2, corruptedRemoved: 1);
      expect(sweep.checked, 10);

      final cacheResult = CacheResult(json: 'data', origin: CacheOrigin.cacheLocal);
      expect(cacheResult.origin, CacheOrigin.cacheLocal);
    });
  });
}
