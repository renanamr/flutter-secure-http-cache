import 'models/cache_facade_models.dart';
import '../cache_orchestrator/models/cache_orchestrator_models.dart';

abstract interface class CacheFacade {
  Future<RequestResult> get({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  });
  Future<RequestResult> post({
    required String endpoint,
    required dynamic body,
    Options? options,
  });
  Future<RequestResult> put({
    required String endpoint,
    required dynamic body,
    Options? options,
  });
  Future<RequestResult> delete({required String endpoint, Options? options});
  Future<RequestResult> patch({
    required String endpoint,
    required dynamic body,
    Options? options,
  });
  Future<void> configurePinning(List<dynamic> pins);
  Future<void> saveCredential({required String alias, required String value});
  Future<String?> getCredential(String alias);
  Future<void> deleteAllCache();
  Future<SweepReport> validateAllEntries();
  Future<bool> isDeviceCompromised();
}
