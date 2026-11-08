import 'package:flutter_secure_http_cache/src/modules/cache_facade/models/cache_policy_strategy.dart';

import 'cache_strategy.dart';

class CacheOptions {
  final CacheStrategy? strategy;
  final CachePolicyStrategy? policyStrategy;
  final Duration? ttlOverride;
  final Duration? maxStorageOverride;
  final bool hasSensitiveData;

  const CacheOptions({
    this.strategy,
    this.ttlOverride,
    this.maxStorageOverride,
    this.hasSensitiveData = true,
    this.policyStrategy,
  });
}
