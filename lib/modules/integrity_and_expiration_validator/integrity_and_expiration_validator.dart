import '../cache_repository/models/cache_entry.dart';

abstract interface class IntegrityAndExpirationValidator {
  Future<bool> isExpired({required CacheEntry entry});
  Future<bool> isCorrupted(CacheEntry entry);
}

class IntegrityAndExpirationValidatorImpl implements IntegrityAndExpirationValidator {
  IntegrityAndExpirationValidatorImpl();

  @override
  Future<bool> isExpired({required CacheEntry entry}) async => false;

  @override
  Future<bool> isCorrupted(CacheEntry entry) async => false;
}
