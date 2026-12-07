import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'models/encrypted_payload.dart';
import '../key_management_module/key_manager.dart';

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
    await keyManager.generateKey(keyAlias);
    String? storedKeyBase64 = await keyManager.getCredential(keyAlias);
    if (storedKeyBase64 == null || storedKeyBase64.isEmpty) {
      final newKey = await _aesGcm.newSecretKey();
      final keyBytes = await newKey.extractBytes();
      storedKeyBase64 = base64.encode(keyBytes);
      await keyManager.saveCredential(alias: keyAlias, value: storedKeyBase64);
      return newKey;
    }
    final keyBytes = base64.decode(storedKeyBase64);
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
    final keyAlias = payload.keyAlias;
    final secretKey = await _getOrCreateSecretKey(keyAlias);
    final aad = _buildAad(
      createdAt: createdAt,
      ttlSeconds: ttlSeconds,
      maxStorageSeconds: maxStorageSeconds,
      cacheKey: cacheKey,
    );

    final secretBox = SecretBox(
      payload.cipherText,
      nonce: payload.encryptNonce,
      mac: Mac(payload.authTag),
    );

    return await _aesGcm.decrypt(
      secretBox,
      secretKey: secretKey,
      aad: aad,
    );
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
}
