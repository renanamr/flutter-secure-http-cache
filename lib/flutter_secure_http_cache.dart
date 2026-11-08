import 'package:flutter/foundation.dart';

import '../src/modules/cache_orchestrator/models/cache_orchestrator_models.dart';
import '../src/modules/http_client_module/http_client.dart';
import '../src/modules/key_management_module/key_manager.dart';
import '../src/modules/root_integrity_validator/root_integrity_validator.dart';
import 'src/modules/cache_facade/cache_facade.dart';
import 'src/modules/cache_facade/models/cache_default_config.dart';
import 'src/modules/cache_facade/models/cache_origin.dart';
import 'src/modules/cache_facade/models/options.dart';
import 'src/modules/cache_facade/models/request_result.dart';
import 'src/modules/cache_facade/secure_cache_dependencies.dart';
import 'src/modules/cache_facade/secure_cache_factory.dart';
import 'src/modules/cache_orchestrator/cache_orchestrator.dart';
export 'src/modules/cache_facade/models/cache_facade_models.dart';

class FlutterSecureHttpCache implements CacheFacade {
  final CacheOrchestrator _cacheOrchestrator;
  final HttpClient _httpClient;
  final KeyManager _keyManager;
  final RootIntegrityValidator _rootIntegrityValidator;

  final CacheDefaultConfig defaultConfig;

  /// Construtor padrão para utilização da biblioteca.
  ///
  /// As dependências internas são inicializadas automaticamente.
  FlutterSecureHttpCache({
    CacheDefaultConfig defaultConfig = const CacheDefaultConfig(),
  }) : this._(
    defaultConfig: defaultConfig,
    dependencies: SecureCacheFactory.create(
      defaultConfig: defaultConfig,
    ),
  );

  /// Construtor interno utilizado para injeção de dependências.
  FlutterSecureHttpCache._({
    required this.defaultConfig,
    required SecureCacheDependencies dependencies,
  })  : _cacheOrchestrator = dependencies.cacheOrchestrator,
        _httpClient = dependencies.httpClient,
        _keyManager = dependencies.keyManager,
        _rootIntegrityValidator = dependencies.rootIntegrityValidator;

  /// Construtor destinado exclusivamente aos testes.
  @visibleForTesting
  FlutterSecureHttpCache.testing({
    required SecureCacheDependencies dependencies,
  }) : this._(
    defaultConfig: const CacheDefaultConfig(),
    dependencies: dependencies,
  );

  @override
  Future<RequestResult> get({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) {
    return _cacheOrchestrator.resolve(
      endpoint: endpoint,
      queryParams: queryParams,
      options: options,
    );
  }

  @override
  Future<RequestResult> post({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    final response = await _httpClient.post(
      endpoint: endpoint,
      body: body,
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
  Future<RequestResult> put({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    final response = await _httpClient.put(
      endpoint: endpoint,
      body: body,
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
  Future<RequestResult> delete({
    required String endpoint,
    Options? options,
  }) async {
    final response = await _httpClient.delete(
      endpoint: endpoint,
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
  Future<RequestResult> patch({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    final response = await _httpClient.patch(
      endpoint: endpoint,
      body: body,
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
  Future<void> configurePinning(List<dynamic> pins) {
    return _httpClient.configurePinning(pins);
  }

  @override
  Future<void> saveCredential({
    required String alias,
    required String value,
  }) {
    return _keyManager.saveCredential(
      alias: alias,
      value: value,
    );
  }

  @override
  Future<String?> getCredential(String alias) {
    return _keyManager.getCredential(alias);
  }

  @override
  Future<void> deleteAllCache() {
    return _cacheOrchestrator.deleteAllCache();
  }

  @override
  Future<SweepReport> validateAllEntries() {
    return _cacheOrchestrator.validateAll();
  }

  @override
  Future<bool> isDeviceCompromised() {
    return _rootIntegrityValidator.isDeviceCompromised();
  }
}