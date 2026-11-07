enum CacheStrategy {
  /// Busuca primeiro o cache e usa caso exista e ttl for válido
  cacheFirst,

  /// Busca na internet sempre e caso dê erro usa o cache
  networkFirstFallbackCache,

  /// Busca na internet e não salva o cache
  networkOnly,

  /// Busca somente no cache
  cacheOnly,
}
