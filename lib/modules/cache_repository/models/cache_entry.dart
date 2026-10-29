class CacheEntry {
  final String cacheKey;
  final List<int> cipherText;
  final List<int> encryptNonce;
  final List<int> authTag;
  final String keyAlias;
  final DateTime createdAt;
  final int ttlSeconds;
  final int schemaVersion;

  CacheEntry({
    required this.cacheKey,
    required this.cipherText,
    required this.encryptNonce,
    required this.authTag,
    required this.keyAlias,
    required this.createdAt,
    required this.ttlSeconds,
    required this.schemaVersion,
  });
}
