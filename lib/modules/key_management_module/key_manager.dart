import 'models/secret_key_ref.dart';

abstract interface class KeyManager {
  Future<SecretKeyRef> generateKey(String alias);
  Future<SecretKeyRef?> getKey(String alias);
  Future<void> rotateKey(String alias);
  Future<void> deleteKey(String alias);
  Future<void> saveCredential({required String alias, required String value});
  Future<String?> getCredential(String alias);
  Future<void> deleteCredential(String alias);
}
