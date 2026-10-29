import 'cache_strategy.dart';

class CacheOptions {
  final CacheStrategy strategy;
  final int? ttlOverride;
  final String? cacheKeyPattern;

  CacheOptions({
    required this.strategy,
    this.ttlOverride,
    this.cacheKeyPattern,
  });
}
