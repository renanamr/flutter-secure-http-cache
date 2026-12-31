import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/models/encrypted_payload.dart';

class DecryptionCacheKey {
  final String keyAlias;
  final List<int> cipherText;
  final List<int> nonce;
  final List<int> authTag;
  final List<int> aad;

  DecryptionCacheKey({
    required this.keyAlias,
    required this.cipherText,
    required this.nonce,
    required this.authTag,
    required this.aad,
  });

  bool matches(EncryptedPayload payload, List<int> currentAad) {
    if (keyAlias != payload.keyAlias) return false;
    if (!_bytesEqual(nonce, payload.encryptNonce)) return false;
    if (!_bytesEqual(authTag, payload.authTag)) return false;
    if (!_bytesEqual(aad, currentAad)) return false;
    if (!_bytesEqual(cipherText, payload.cipherText)) return false;
    return true;
  }

  static bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
