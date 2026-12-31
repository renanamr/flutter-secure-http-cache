import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/models/decryption_cache_key.dart';
import 'models/encrypted_payload.dart';
import '../key_management_module/key_manager.dart';
import '../key_management_module/models/secret_key_ref.dart';

abstract interface class CryptographyEngine {
  Future<EncryptedPayload> encrypt({
    required List<int> plainText,
    required DateTime createdAt,
    required int ttlSeconds,
    required int maxStorageSeconds,
    required String cacheKey,
  });

  Future<List<int>> decrypt({
    required EncryptedPayload payload,
    required DateTime createdAt,
    required int ttlSeconds,
    required int maxStorageSeconds,
    required String cacheKey,
  });

  Future<String> encryptEndpoint({
    required String endpoint,
    Map<String, dynamic>? queryParams,
  });

  Future<List<int>> generateNonce();
}

class CryptographyEngineImpl implements CryptographyEngine {
  final KeyManager keyManager;
  final AesGcm _aesGcm = AesGcm.with256bits();

  DecryptionCacheKey? _cachedDecryptKey;
  List<int>? _cachedDecryptResult;

  CryptographyEngineImpl({
    required this.keyManager,
  });

  @override
  Future<List<int>> generateNonce() async {
    final Random random = Random.secure();
    return List<int>.generate(12, (_) => random.nextInt(256));
  }

  String _generateRandomKeyAlias() {
    final Random random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'key_${DateTime.now().microsecondsSinceEpoch}_$hex';
  }

  List<int> _buildAad({
    required DateTime createdAt,
    required int ttlSeconds,
    required int maxStorageSeconds,
    required String cacheKey,
  }) {
    final aadString = '${createdAt.millisecondsSinceEpoch}:$ttlSeconds:'
        '$maxStorageSeconds:$cacheKey';
    return utf8.encode(aadString);
  }

  Future<SecretKey> _getOrCreateSecretKey(String keyAlias) async {
    SecretKeyRef? keyRef = await keyManager.getKey(keyAlias);
    keyRef ??= await keyManager.generateKey(keyAlias);
    final keyBytes = sha256.convert(utf8.encode(keyRef.alias)).bytes;
    return SecretKey(keyBytes);
  }

  @override
  Future<EncryptedPayload> encrypt({
    required List<int> plainText,
    required DateTime createdAt,
    required int ttlSeconds,
    required int maxStorageSeconds,
    required String cacheKey,
  }) async {
    if (cacheKey.isEmpty) {
      throw ArgumentError('Cache key cannot be empty');
    }
    final keyAlias = _generateRandomKeyAlias();
    final nonce = await generateNonce();
    final secretKey = await _getOrCreateSecretKey(keyAlias);
    final aad = _buildAad(
      createdAt: createdAt,
      ttlSeconds: ttlSeconds,
      maxStorageSeconds: maxStorageSeconds,
      cacheKey: cacheKey,
    );

    final secretBox = await _aesGcm.encrypt(
      plainText,
      secretKey: secretKey,
      nonce: nonce,
      aad: aad,
    );

    return EncryptedPayload(
      cipherText: secretBox.cipherText,
      encryptNonce: secretBox.nonce,
      authTag: secretBox.mac.bytes,
      keyAlias: keyAlias,
      algorithmId: 'AES-256-GCM',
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
    final aad = _buildAad(
      createdAt: createdAt,
      ttlSeconds: ttlSeconds,
      maxStorageSeconds: maxStorageSeconds,
      cacheKey: cacheKey,
    );

    if (_cachedDecryptKey != null &&
        _cachedDecryptResult != null &&
        _cachedDecryptKey!.matches(payload, aad)) {
      final result = _cachedDecryptResult!;
      _clearCache();
      return result;
    }

    final keyAlias = payload.keyAlias;
    final secretKey = await _getOrCreateSecretKey(keyAlias);

    final secretBox = SecretBox(
      payload.cipherText,
      nonce: payload.encryptNonce,
      mac: Mac(payload.authTag),
    );

    final decrypted = await _aesGcm.decrypt(
      secretBox,
      secretKey: secretKey,
      aad: aad,
    );

    // Save only valid cache
    _cachedDecryptKey = DecryptionCacheKey(
      keyAlias: keyAlias,
      cipherText: List<int>.from(payload.cipherText),
      nonce: List<int>.from(payload.encryptNonce),
      authTag: List<int>.from(payload.authTag),
      aad: aad,
    );
    _cachedDecryptResult = decrypted;

    return decrypted;
  }

  @override
  Future<String> encryptEndpoint({
    required String endpoint,
    Map<String, dynamic>? queryParams,
  }) async {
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

    final cleanedUri = uri.removeFragment();
    final normalizedEndpoint = cleanedUri.toString().replaceAll(RegExp(r'/+$'), '');
    String inputToHash = normalizedEndpoint;

    if (queryParams != null && queryParams.isNotEmpty) {
      final sortedKeys = queryParams.keys.toList()..sort();
      final queryString = sortedKeys
          .map((k) => '$k=${queryParams[k]}')
          .join('&');
      inputToHash = '$normalizedEndpoint?$queryString';
    }

    return sha256.convert(utf8.encode(inputToHash)).toString();
  }


  void _clearCache(){
    _cachedDecryptKey = null;
    _cachedDecryptResult = null;
  }
}