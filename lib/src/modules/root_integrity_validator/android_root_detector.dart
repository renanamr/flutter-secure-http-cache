import 'dart:io' as io;
import 'package:flutter/services.dart';
import 'root_integrity_validator.dart';

class AndroidRootDetector implements RootIntegrityValidator {
  static const MethodChannel _channel = MethodChannel('flutter_secure_http_cache');

  @override
  Future<bool> isDeviceCompromised() async {
    try {
      final bool? isRooted = await _channel.invokeMethod<bool>('isDeviceCompromised');
      if (isRooted != null) return isRooted;
    } catch (_) {}

    return _checkAndroidRootPaths();
  }

  bool _checkAndroidRootPaths() {
    try {
      if (!io.Platform.isAndroid) return false;
      const paths = [
        '/system/app/Superuser.apk',
        '/sbin/su',
        '/system/bin/su',
        '/system/xbin/su',
        '/data/local/xbin/su',
        '/data/local/bin/su',
        '/system/sd/xbin/su',
        '/system/bin/failsafe/su',
        '/data/local/su',
      ];
      for (final path in paths) {
        if (io.File(path).existsSync()) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }
}
