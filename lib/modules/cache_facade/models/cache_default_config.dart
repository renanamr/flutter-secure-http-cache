import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/modules/cache_facade/models/cache_policy_strategy.dart';

class CacheDefaultConfig {
  final Duration ttlDuration;
  final Duration maxStorageDuration;
  final CacheStrategy cacheStrategy;
  final CachePolicyStrategy policyStrategy;

  const CacheDefaultConfig({
    this.ttlDuration = const Duration(seconds: 0),
    this.maxStorageDuration = const Duration(seconds: 0),
    this.cacheStrategy = CacheStrategy.networkFirstFallbackCache,
    this.policyStrategy = CachePolicyStrategy.httpHeadersFirst
  });

}