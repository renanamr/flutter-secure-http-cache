import 'dart:io' as io;
import 'package:flutter/services.dart';
import 'root_integrity_validator.dart';

class IosJailbreakDetector implements RootIntegrityValidator {
  static const MethodChannel _channel = MethodChannel('flutter_secure_http_cache');

  @override
  Future<bool> isDeviceCompromised() async {
    try {
      final bool? isJailbroken = await _channel.invokeMethod<bool>('isDeviceCompromised');
      if (isJailbroken != null) return isJailbroken;
    } catch (_) {}

    return _checkIosJailbreakPaths();
  }

  bool _checkIosJailbreakPaths() {
    try {
      if (!io.Platform.isIOS) return false;
      const paths = [
        '/Applications/Cydia.app',
        '/Library/MobileSubstrate/MobileSubstrate.dylib',
        '/bin/bash',
        '/usr/sbin/sshd',
        '/etc/apt',
        '/private/var/lib/apt',
        '/Applications/Sileo.app',
      ];
      for (final path in paths) {
        if (io.File(path).existsSync() || io.Directory(path).existsSync()) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }
}
