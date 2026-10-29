import 'key_manager.dart';
import 'key_management_models.dart';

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
  Future<void> saveCredential(String alias, String value) async {}

  @override
  Future<String?> getCredential(String alias) async => null;

  @override
  Future<void> deleteCredential(String alias) async {}
}
