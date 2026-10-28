import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'flutter_secure_http_cache_method_channel.dart';

abstract class FlutterSecureHttpCachePlatform extends PlatformInterface {
  /// Constructs a FlutterSecureHttpCachePlatform.
  FlutterSecureHttpCachePlatform() : super(token: _token);

  static final Object _token = Object();

  static FlutterSecureHttpCachePlatform _instance = MethodChannelFlutterSecureHttpCache();

  /// The default instance of [FlutterSecureHttpCachePlatform] to use.
  ///
  /// Defaults to [MethodChannelFlutterSecureHttpCache].
  static FlutterSecureHttpCachePlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [FlutterSecureHttpCachePlatform] when
  /// they register themselves.
  static set instance(FlutterSecureHttpCachePlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
