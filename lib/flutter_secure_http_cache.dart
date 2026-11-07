import 'dart:io' as io;
import 'modules/cache_facade/cache_facade.dart';
import 'modules/cache_facade/models/cache_facade_models.dart';
import 'modules/cache_facade/models/cache_default_config.dart';
import 'modules/cache_orchestrator/cache_orchestrator.dart';
import 'modules/cache_orchestrator/models/cache_orchestrator_models.dart';
import 'modules/cache_repository/cache_repository.dart';
import 'modules/cache_policy_engine/cache_policy_engine.dart';
import 'modules/cryptography_engine/cryptography_engine.dart';
import 'modules/data_serializer/data_serializer.dart';
import 'modules/http_client_module/http_client.dart';
import 'modules/integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import 'modules/key_management_module/key_manager.dart';
import 'modules/key_management_module/android_keystore_manager.dart';
import 'modules/key_management_module/ios_keychain_manager.dart';
import 'modules/root_integrity_validator/root_integrity_validator.dart';
import 'modules/root_integrity_validator/android_root_detector.dart';
import 'modules/root_integrity_validator/ios_jailbreak_detector.dart';

export 'modules/cache_facade/cache_facade.dart';
export 'modules/cache_facade/models/cache_facade_models.dart';
export 'modules/cache_facade/models/cache_default_config.dart';
export 'modules/cache_facade/models/cache_policy_strategy.dart';
export 'modules/cache_policy_engine/models/cache_policy.dart';
export 'modules/root_integrity_validator/root_integrity_validator.dart';
export 'modules/root_integrity_validator/ios_jailbreak_detector.dart';
export 'modules/root_integrity_validator/android_root_detector.dart';

class FlutterSecureHttpCache implements CacheFacade {
  final CacheOrchestrator _cacheOrchestrator;
  final HttpClient _httpClient;
  final KeyManager _keyManager;
  final RootIntegrityValidator _rootIntegrityValidator;
  final CacheDefaultConfig defaultConfig;

  FlutterSecureHttpCache({
    CacheDefaultConfig defaultConfig = const CacheDefaultConfig(),
    CacheOrchestrator? cacheOrchestrator,
    HttpClient? httpClient,
    KeyManager? keyManager,
    RootIntegrityValidator? rootIntegrityValidator,
  }) : this._(
          defaultConfig: defaultConfig,
          keyManager: keyManager ?? _getPlatformKeyManager(),
          rootIntegrityValidator: rootIntegrityValidator ?? _getPlatformRootValidator(),
          httpClient: httpClient ?? HttpClientImpl(),
          orchestrator: cacheOrchestrator,
        );

  FlutterSecureHttpCache._({
    required this.defaultConfig,
    required KeyManager keyManager,
    required this._rootIntegrityValidator,
    required HttpClient httpClient,
    CacheOrchestrator? orchestrator,
  })  : _keyManager = keyManager,
        _httpClient = httpClient,
        _cacheOrchestrator = orchestrator ??
            CacheOrchestratorImpl(
              httpClient: httpClient,
              cacheRepository: CacheRepositoryImpl(
                integrityAndExpirationValidator: IntegrityAndExpirationValidatorImpl(),
              ),
              integrityAndExpirationValidator: IntegrityAndExpirationValidatorImpl(),
              cachePolicyEngine: CachePolicyEngineImpl(defaultConfig: defaultConfig),
              cryptographyEngine: CryptographyEngineImpl(
                keyManager: keyManager,
              ),
              dataSerializerAndClassifier: DataSerializerImpl(),
            );

  static KeyManager _getPlatformKeyManager() {
    try {
      if (io.Platform.isIOS) {
        return IosKeychainManager();
      }
    } catch (_) {}
    return AndroidKeystoreManager();
  }

  static RootIntegrityValidator _getPlatformRootValidator() {
    try {
      if (io.Platform.isAndroid) {
        return AndroidRootDetector();
      } else if (io.Platform.isIOS) {
        return IosJailbreakDetector();
      }
    } catch (_) {}
    return AndroidRootDetector();
  }

  @override
  Future<RequestResult> get({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) => _cacheOrchestrator.resolve(
        endpoint: endpoint,
        queryParams: queryParams,
        options: options,
      );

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
  Future<void> configurePinning(List<dynamic> pins) =>
      _httpClient.configurePinning(pins);

  @override
  Future<void> saveCredential({
    required String alias,
    required String value,
  }) => _keyManager.saveCredential(alias: alias, value: value);

  @override
  Future<String?> getCredential(String alias) =>
      _keyManager.getCredential(alias);

  @override
  Future<void> deleteAllCache() => _cacheOrchestrator.deleteAllCache();

  @override
  Future<SweepReport> validateAllEntries() =>
      _cacheOrchestrator.validateAll();

  @override
  Future<bool> isDeviceCompromised() =>
      _rootIntegrityValidator.isDeviceCompromised();
}
