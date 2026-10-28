
import 'flutter_secure_http_cache_platform_interface.dart';

class FlutterSecureHttpCache {
  Future<String?> getPlatformVersion() {
    return FlutterSecureHttpCachePlatform.instance.getPlatformVersion();
  }
}
