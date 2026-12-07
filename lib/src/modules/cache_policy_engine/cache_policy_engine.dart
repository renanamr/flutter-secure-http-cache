import '../cache_facade/models/cache_default_config.dart';
import '../cache_facade/models/cache_options.dart';
import '../cache_facade/models/cache_strategy.dart';
import '../cache_facade/models/cache_policy_strategy.dart';
import 'models/cache_policy.dart';

abstract interface class CachePolicyEngine {
  CachePolicy resolvePolicy({
    required CacheOptions? cacheOptions,
    Map<String, String>? responseHeaders,
  });

  bool allowStaleCache(CacheStrategy? strategy);
}

class CachePolicyEngineImpl implements CachePolicyEngine {
  final CacheDefaultConfig defaultConfig;

  CachePolicyEngineImpl({
    this.defaultConfig = const CacheDefaultConfig(),
  });

  @override
  CachePolicy resolvePolicy({
    required CacheOptions? cacheOptions,
    Map<String, String>? responseHeaders,
  }) {
    final strategy = cacheOptions?.strategy ?? defaultConfig.cacheStrategy;
    final policyStrategy = cacheOptions?.policyStrategy ?? defaultConfig.policyStrategy;

    Duration ttl = cacheOptions?.ttlOverride ?? defaultConfig.ttlDuration;
    Duration maxStorage = cacheOptions?.maxStorageOverride ?? defaultConfig.maxStorageDuration;
    bool hasSensitiveData = cacheOptions?.hasSensitiveData ?? true;
    bool saveCache = true;

    if (strategy == CacheStrategy.networkOnly || strategy == CacheStrategy.cacheOnly) {
      saveCache = false;
    }

    if (policyStrategy == CachePolicyStrategy.httpHeadersFirst ||
        policyStrategy == CachePolicyStrategy.httpHeadersOnly) {
      String? cacheControl;
      if (responseHeaders != null) {
        for (final entry in responseHeaders.entries) {
          if (entry.key.toLowerCase() == 'cache-control') {
            cacheControl = entry.value;
            break;
          }
        }
      }

      if (policyStrategy == CachePolicyStrategy.httpHeadersOnly && cacheControl == null) {
        saveCache = false;
      }

      if (cacheControl != null) {
        final directives = cacheControl.toLowerCase().split(',').map((s) => s.trim()).toList();

        if ((directives.contains('no-store') || directives.contains('no-cache'))
            && policyStrategy == CachePolicyStrategy.httpHeadersOnly) {
          saveCache = false;
        }

        for (final directive in directives) {
          if (directive.startsWith('max-age=')) {
            final secondsStr = directive.substring('max-age='.length);
            final seconds = int.tryParse(secondsStr);
            if (seconds != null) {
              ttl = Duration(seconds: seconds);
            }
          }
        }
      }
    }

    final effectiveSaveCache = (maxStorage > Duration.zero || ttl > Duration.zero) ? saveCache : false;

    return CachePolicy(
      saveCache: effectiveSaveCache,
      hasSensitiveData: hasSensitiveData,
      ttl: ttl,
      maxStorage: maxStorage > Duration.zero ? maxStorage : ttl,
    );
  }

  @override
  bool allowStaleCache(CacheStrategy? strategy){
    strategy = strategy ?? defaultConfig.cacheStrategy;

    return strategy == CacheStrategy.cacheOnly ||
        strategy == CacheStrategy.networkFirstFallbackCache;
  }

}
