import 'key_manager.dart';
import 'models/secret_key_ref.dart';
import 'package:flutter/services.dart';

class AndroidKeystoreManager implements KeyManager {
  static const MethodChannel _channel = MethodChannel('flutter_secure_http_cache');

  @override
  Future<SecretKeyRef> generateKey(String alias) async {
    await _channel.invokeMethod('generateKey', {'alias': alias});
    return SecretKeyRef(alias: alias);
  }

  @override
  Future<SecretKeyRef?> getKey(String alias) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('getKey', {'alias': alias});
    if (result != null && result['alias'] != null) {
      return SecretKeyRef(alias: result['alias'] as String);
    }
    return null;
  }

  @override
  Future<void> rotateKey(String alias) async {
    await _channel.invokeMethod('rotateKey', {'alias': alias});
  }

  @override
  Future<void> deleteKey(String alias) async {
    await _channel.invokeMethod('deleteKey', {'alias': alias});
  }

  @override
  Future<void> saveCredential({required String alias, required String value}) async {
    await _channel.invokeMethod('saveCredential', {'alias': alias, 'value': value});
  }

  @override
  Future<String?> getCredential(String alias) async {
    return await _channel.invokeMethod<String>('getCredential', {'alias': alias});
  }

  @override
  Future<void> deleteCredential(String alias) async {
    await _channel.invokeMethod('deleteCredential', {'alias': alias});
  }
}
