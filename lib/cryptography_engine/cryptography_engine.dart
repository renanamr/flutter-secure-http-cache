import 'encrypted_payload.dart';
import '../key_management_module/key_management_models.dart';

abstract interface class CryptographyEngine {
  Future<EncryptedPayload> encrypt(String plainText, SecretKeyRef keyRef);
  Future<String> decrypt(EncryptedPayload payload, SecretKeyRef keyRef);
  Future<String> generateNonce();
}
