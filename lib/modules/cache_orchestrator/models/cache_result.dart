import '../../cache_facade/models/cache_origin.dart';

class CacheResult {
  final dynamic json;
  final CacheOrigin origin;

  CacheResult({
    required this.json,
    required this.origin,
  });
}
