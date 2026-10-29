import 'cache_origin.dart';

class RequestResult {
  final int statusCode;
  final Map<String, String> headers;
  final dynamic body;
  final CacheOrigin cacheOrigin;

  RequestResult({
    required this.statusCode,
    required this.headers,
    required this.body,
    required this.cacheOrigin,
  });
}
