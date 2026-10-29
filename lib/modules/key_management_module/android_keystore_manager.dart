import 'key_manager.dart';
import 'models/secret_key_ref.dart';

class AndroidKeystoreManager implements KeyManager {
  @override
  Future<void> generateKey(String alias) async {}

  @override
  Future<SecretKeyRef?> getKey(String alias) async => null;

  @override
  Future<void> rotateKey(String alias) async {}

  @override
  Future<void> deleteKey(String alias) async {}

  @override
  Future<void> saveCredential({required String alias, required String value}) async {}

  @override
  Future<String?> getCredential(String alias) async => null;

  @override
  Future<void> deleteCredential(String alias) async {}
}
