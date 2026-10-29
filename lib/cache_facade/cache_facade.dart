import 'cache_facade_models.dart';
import '../cache_orchestrator/cache_orchestrator_models.dart';

abstract interface class CacheFacade {
  Future<RequestResult> get(String endpoint, Map<String, dynamic>? queryParams, Options? options);
  Future<RequestResult> post(String endpoint, dynamic body, Options? options);
  Future<RequestResult> put(String endpoint, dynamic body, Options? options);
  Future<RequestResult> delete(String endpoint, Options? options);
  Future<RequestResult> patch(String endpoint, dynamic body, Options? options);
  Future<void> configurePinning(List<dynamic> pins);
  Future<void> saveCredential(String alias, String value);
  Future<String?> getCredential(String alias);
  Future<void> deleteAllCache();
  Future<SweepReport> validateAllEntries();
}
