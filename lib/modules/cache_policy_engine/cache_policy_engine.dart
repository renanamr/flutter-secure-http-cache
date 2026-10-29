abstract interface class CachePolicyEngine {
  Future<void> definePolicy({required String keyPattern, required int ttl});
  Future<dynamic> resolvePolicy(String endpoint);
}

class CachePolicyEngineImpl implements CachePolicyEngine {
  CachePolicyEngineImpl();

  @override
  Future<void> definePolicy({required String keyPattern, required int ttl}) => throw UnimplementedError();

  @override
  Future<dynamic> resolvePolicy(String endpoint) => throw UnimplementedError();
}
