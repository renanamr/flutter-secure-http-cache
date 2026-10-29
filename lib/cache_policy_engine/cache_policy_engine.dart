abstract interface class CachePolicyEngine {
  Future<void> definePolicy(String keyPattern, int ttl);
  Future<dynamic> resolvePolicy(String endpoint);
}
