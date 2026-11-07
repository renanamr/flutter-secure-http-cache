class CachePolicy{
  final bool saveCache;
  final bool hasSensitiveData;
  final Duration ttl;
  final Duration maxStorage;

  const CachePolicy({
    required this.saveCache,
    required this.hasSensitiveData,
    required this.ttl,
    required this.maxStorage
  });
}
