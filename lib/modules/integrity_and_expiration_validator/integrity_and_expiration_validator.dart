import '../cache_repository/models/cache_entry.dart';

abstract interface class IntegrityAndExpirationValidator {
  Future<bool> isExpired({required CacheEntry entry, required dynamic policy});
  Future<bool> isCorrupted(CacheEntry entry);
}

class IntegrityAndExpirationValidatorImpl implements IntegrityAndExpirationValidator {
  IntegrityAndExpirationValidatorImpl();

  @override
  Future<bool> isExpired({required CacheEntry entry, required dynamic policy}) => throw UnimplementedError();

  @override
  Future<bool> isCorrupted(CacheEntry entry) => throw UnimplementedError();
}
