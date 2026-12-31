import '../cache_repository/models/cache_entry.dart';
import '../cryptography_engine/cryptography_engine.dart';
import '../cryptography_engine/models/encrypted_payload.dart';

abstract interface class IntegrityAndExpirationValidator {
  Future<bool> isExpired({required CacheEntry entry});
  Future<bool> isTtlExpired({required CacheEntry entry});
  Future<bool> isCorrupted(CacheEntry entry);
}

class IntegrityAndExpirationValidatorImpl implements IntegrityAndExpirationValidator {
  final CryptographyEngine cryptographyEngine;

  IntegrityAndExpirationValidatorImpl({required this.cryptographyEngine});

  @override
  Future<bool> isExpired({required CacheEntry entry}) async {
    if (entry.maxStorageSeconds < 0) {
      throw ArgumentError('Max storage cannot be negative');
    }
    final expirationDate = entry.createdAt.add(Duration(seconds: entry.maxStorageSeconds));
    return DateTime.now().isAfter(expirationDate);
  }

  @override
  Future<bool> isTtlExpired({required CacheEntry entry}) async {
    if (entry.ttlSeconds < 0) {
      throw ArgumentError('TTL cannot be negative');
    }
    final ttlExpirationDate = entry.createdAt.add(Duration(seconds: entry.ttlSeconds));
    return DateTime.now().isAfter(ttlExpirationDate);
  }

  @override
  Future<bool> isCorrupted(CacheEntry entry) async {
    if (entry.cipherText.isEmpty && entry.ttlSeconds > 0) {
      return true;
    }

    if (entry.keyAlias != null && entry.encryptNonce != null && entry.authTag != null) {
      if (entry.encryptNonce!.length != 12 || entry.authTag!.length != 16) {
        return true;
      }

      try {
        final payload = EncryptedPayload(
          cipherText: entry.cipherText,
          encryptNonce: entry.encryptNonce!,
          authTag: entry.authTag!,
          keyAlias: entry.keyAlias!,
          algorithmId: 'AES-256-GCM',
        );

        await cryptographyEngine.decrypt(
          payload: payload,
          createdAt: entry.createdAt,
          ttlSeconds: entry.ttlSeconds,
          maxStorageSeconds: entry.maxStorageSeconds,
          cacheKey: entry.cacheKey,
        );
        return false;
      } catch (e) {
        if (e.toString().contains('SecureStorageError') ||
            e is StateError ||
            e.toString().contains('KeyNotFoundError')) {
          rethrow;
        }
        return true;
      }
    }

    return false;
  }
}
