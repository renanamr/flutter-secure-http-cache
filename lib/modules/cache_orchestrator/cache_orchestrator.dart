import 'package:flutter_secure_http_cache/modules/http_client_module/http_client.dart';

import '../cache_facade/models/cache_facade_models.dart';
import 'models/cache_orchestrator_models.dart';
import '../cache_repository/cache_repository.dart';
import '../integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import '../cache_policy_engine/cache_policy_engine.dart';
import '../cryptography_engine/cryptography_engine.dart';
import '../data_serializer_and_classifier/data_serializer_and_classifier.dart';

abstract interface class CacheOrchestrator {
  Future<RequestResult> resolve({required String endpoint, Map<String, dynamic>? queryParams, Options? options});
  Future<SweepReport> validateAll();
  Future<void> invalidate(String endpoint);
  Future<void> deleteAllCache();
  Future<CacheResult> getCache({required String endpoint, Options? options});
  Future<void> saveCache({required String endpoint, required dynamic httpResult});
}

class CacheOrchestratorImpl implements CacheOrchestrator {
  final CacheRepository cacheRepository;
  final IntegrityAndExpirationValidator integrityAndExpirationValidator;
  final CachePolicyEngine cachePolicyEngine;
  final CryptographyEngine cryptographyEngine;
  final DataSerializerAndClassifier dataSerializerAndClassifier;
  final HttpClient httpClient;


  CacheOrchestratorImpl({
    required this.httpClient,
    required this.cacheRepository,
    required this.integrityAndExpirationValidator,
    required this.cachePolicyEngine,
    required this.cryptographyEngine,
    required this.dataSerializerAndClassifier,
  });

  @override
  Future<RequestResult> resolve({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options
  }) async {
    //TODO: adicionar fluxos de estratégias de cache, verificação e save de cache
    final response = await httpClient.get(
      endpoint: endpoint,
      queryParams: queryParams,
      options: options,
    );
    return RequestResult(
      statusCode: response.statusCode,
      headers: response.headers,
      body: response.body,
      cacheOrigin: CacheOrigin.network,
    );
  }

  @override
  Future<SweepReport> validateAll() => throw UnimplementedError();

  @override
  Future<void> invalidate(String endpoint) => throw UnimplementedError();

  @override
  Future<void> deleteAllCache() => cacheRepository.deleteAll();

  @override
  Future<CacheResult> getCache({required String endpoint, Options? options}) => throw UnimplementedError();

  @override
  Future<void> saveCache({required String endpoint, required dynamic httpResult}) => throw UnimplementedError();
}
