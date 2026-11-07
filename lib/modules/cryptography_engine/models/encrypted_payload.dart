class EncryptedPayload {
  final List<int> cipherText;
  final List<int> encryptNonce;
  final List<int> authTag;
  final String keyAlias;
  final String algorithmId;

  EncryptedPayload({
    required this.cipherText,
    required this.encryptNonce,
    required this.authTag,
    required this.keyAlias,
    required this.algorithmId,
  });
}
