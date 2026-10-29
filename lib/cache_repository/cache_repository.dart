import 'cache_entry.dart';

abstract interface class CacheRepository {
  Future<void> save(String key, CacheEntry entry);
  Future<CacheEntry?> read(String key);
  Future<void> delete(String key);
  Future<void> deleteAll();
  Future<void> clearExpired();
  Future<List<CacheEntry>> readAll();
}
