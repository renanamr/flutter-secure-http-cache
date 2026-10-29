import 'models/cache_facade_models.dart';
import '../cache_orchestrator/models/cache_orchestrator_models.dart';
import '../cache_orchestrator/cache_orchestrator.dart';
import '../http_client_module/http_client.dart';
import '../key_management_module/key_manager.dart';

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
}

class CacheFacadeImpl implements CacheFacade {
  final CacheOrchestrator cacheOrchestrator;
  final HttpClient httpClient;
  final KeyManager keyManager;

  CacheFacadeImpl({
    required this.cacheOrchestrator,
    required this.httpClient,
    required this.keyManager,
  });

  @override
  Future<RequestResult> get({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) => throw UnimplementedError();

  @override
  Future<RequestResult> post({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) => throw UnimplementedError();

  @override
  Future<RequestResult> put({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) => throw UnimplementedError();

  @override
  Future<RequestResult> delete({required String endpoint, Options? options}) =>
      throw UnimplementedError();

  @override
  Future<RequestResult> patch({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) => throw UnimplementedError();

  @override
  Future<void> configurePinning(List<dynamic> pins) =>
      throw UnimplementedError();

  @override
  Future<void> saveCredential({required String alias, required String value}) =>
      throw UnimplementedError();

  @override
  Future<String?> getCredential(String alias) => throw UnimplementedError();

  @override
  Future<void> deleteAllCache() => throw UnimplementedError();

  @override
  Future<SweepReport> validateAllEntries() => throw UnimplementedError();
}
