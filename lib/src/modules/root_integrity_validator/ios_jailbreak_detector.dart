import 'package:flutter_secure_http_cache/src/modules/root_integrity_validator/root_integrity_validator.dart';

class IosJailbreakDetector implements RootIntegrityValidator {

  //TODO: Implementar verificação real
  @override
  Future<bool> isDeviceCompromised() async => false;
}