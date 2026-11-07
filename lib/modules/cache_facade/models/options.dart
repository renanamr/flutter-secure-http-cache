import 'cache_options.dart';

class Options {
  final CacheOptions cache;
  final Map<String, dynamic>? headers;
  final int? sendTimeout;
  final int? receiveTimeout;

  const Options({
    this.cache = const CacheOptions(),
    this.headers,
    this.sendTimeout,
    this.receiveTimeout,
  });
}
