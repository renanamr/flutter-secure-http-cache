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
      if (responseHeaders != null) {
        final cacheControl = responseHeaders['cache-control'] ?? responseHeaders['Cache-Control'];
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
                if (cacheOptions?.ttlOverride == null) {
                  ttl = Duration(seconds: seconds);
                }
              }
            }
          }
        }
      }
    }

    return CachePolicy(
      saveCache: maxStorage == Duration(seconds: 0) ? false : saveCache,
      hasSensitiveData: hasSensitiveData,
      ttl: ttl,
      maxStorage: maxStorage,
    );
  }
}
