import '../cache_repository/cache_entry.dart';

abstract interface class IntegrityAndExpirationValidator {
  Future<bool> isExpired(CacheEntry entry, dynamic policy);
  Future<bool> isCorrupted(CacheEntry entry);
}
