import 'dart:typed_data';

class CacheEntry {
  final String cacheKey;
  final List<int> cipherText;
  final List<int>? encryptNonce;
  final List<int>? authTag;
  final String? keyAlias;
  final DateTime createdAt;
  final int ttlSeconds;
  final int maxStorageSeconds;
  final int schemaVersion;

  const CacheEntry({
    required this.cacheKey,
    required this.cipherText,
    required this.createdAt,
    required this.ttlSeconds,
    required this.maxStorageSeconds,
    required this.schemaVersion,
    this.encryptNonce,
    this.authTag,
    this.keyAlias,
  });

  Map<String, dynamic> toJson() {
    return {
      'cache_key': cacheKey,
      'cipher_text': Uint8List.fromList(cipherText),
      'encrypt_nonce': encryptNonce != null ? Uint8List.fromList(encryptNonce!) : null,
      'auth_tag': authTag != null ? Uint8List.fromList(authTag!) : null,
      'key_alias': keyAlias,
      'created_at': createdAt.millisecondsSinceEpoch,
      'ttl_seconds': ttlSeconds,
      'max_storage_seconds': maxStorageSeconds,
      'schema_version': schemaVersion,
    };
  }

  factory CacheEntry.fromJson(Map<String, dynamic> json) {
    return CacheEntry(
      cacheKey: json['cache_key'] as String,
      cipherText: (json['cipher_text'] is Uint8List)
          ? (json['cipher_text'] as Uint8List)
          : (json['cipher_text'] as List<dynamic>).cast<int>(),
      encryptNonce: json['encrypt_nonce'] != null
          ? ((json['encrypt_nonce'] is Uint8List)
              ? (json['encrypt_nonce'] as Uint8List)
              : (json['encrypt_nonce'] as List<dynamic>).cast<int>())
          : null,
      authTag: json['auth_tag'] != null
          ? ((json['auth_tag'] is Uint8List)
              ? (json['auth_tag'] as Uint8List)
              : (json['auth_tag'] as List<dynamic>).cast<int>())
          : null,
      keyAlias: json['key_alias'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['created_at'] as int),
      ttlSeconds: json['ttl_seconds'] as int,
      maxStorageSeconds: (json['max_storage_seconds'] as int?) ?? 0,
      schemaVersion: json['schema_version'] as int,
    );
  }
}
