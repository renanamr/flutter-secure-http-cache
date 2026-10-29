import 'models/encrypted_payload.dart';
import '../key_management_module/models/secret_key_ref.dart';
import '../key_management_module/key_manager.dart';

abstract interface class CryptographyEngine {
  Future<EncryptedPayload> encrypt({required String plainText, required SecretKeyRef keyRef});
  Future<String> decrypt({required EncryptedPayload payload, required SecretKeyRef keyRef});
  Future<String> generateNonce();
}

class CryptographyEngineImpl implements CryptographyEngine {
  final KeyManager keyManager;

  CryptographyEngineImpl({
    required this.keyManager,
  });

  @override
  Future<EncryptedPayload> encrypt({required String plainText, required SecretKeyRef keyRef}) => throw UnimplementedError();

  @override
  Future<String> decrypt({required EncryptedPayload payload, required SecretKeyRef keyRef}) => throw UnimplementedError();

  @override
  Future<String> generateNonce() => throw UnimplementedError();
}
