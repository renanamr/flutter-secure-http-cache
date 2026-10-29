import 'models/cache_entry.dart';
import '../integrity_and_expiration_validator/integrity_and_expiration_validator.dart';

abstract interface class CacheRepository {
  Future<void> save({required String key, required CacheEntry entry});
  Future<CacheEntry?> read(String key);
  Future<void> delete(String key);
  Future<void> deleteAll();
  Future<void> clearExpired();
  Future<List<CacheEntry>> readAll();
}

class CacheRepositoryImpl implements CacheRepository {
  final IntegrityAndExpirationValidator integrityAndExpirationValidator;

  CacheRepositoryImpl({
    required this.integrityAndExpirationValidator,
  });

  @override
  Future<void> save({required String key, required CacheEntry entry}) => throw UnimplementedError();

  @override
  Future<CacheEntry?> read(String key) => throw UnimplementedError();

  @override
  Future<void> delete(String key) => throw UnimplementedError();

  @override
  Future<void> deleteAll() => throw UnimplementedError();

  @override
  Future<void> clearExpired() => throw UnimplementedError();

  @override
  Future<List<CacheEntry>> readAll() => throw UnimplementedError();
}
