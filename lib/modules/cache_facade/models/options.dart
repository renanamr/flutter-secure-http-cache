import 'cache_options.dart';

class Options {
  final CacheOptions? cache;
  final Map<String, dynamic>? headers;
  final int? sendTimeout;
  final int? recieveTimeout;

  Options({
    this.cache,
    this.headers,
    this.sendTimeout,
    this.recieveTimeout,
  });
}
