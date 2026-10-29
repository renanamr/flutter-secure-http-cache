import '../cache_facade/cache_facade_models.dart';
import 'cache_orchestrator_models.dart';

abstract interface class CacheOrchestrator {
  Future<RequestResult> resolve(String endpoint, Map<String, dynamic>? queryParams, Options? options);
  Future<SweepReport> validateAll();
  Future<void> invalidate(String endpoint);
  Future<CacheResult> getCache(String endpoint, Options? options);
  Future<void> saveCache(String endpoint, dynamic httpResult);
}
