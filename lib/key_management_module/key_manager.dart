import 'key_management_models.dart';

abstract interface class KeyManager {
  Future<void> generateKey(String alias);
  Future<SecretKeyRef?> getKey(String alias);
  Future<void> rotateKey(String alias);
  Future<void> deleteKey(String alias);
  Future<void> saveCredential(String alias, String value);
  Future<String?> getCredential(String alias);
  Future<void> deleteCredential(String alias);
}
