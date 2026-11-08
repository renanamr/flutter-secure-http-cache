import 'dart:io' as io;

import '../cache_orchestrator/cache_orchestrator.dart';
import '../cache_repository/cache_repository.dart';
import '../cache_policy_engine/cache_policy_engine.dart';
import '../cryptography_engine/cryptography_engine.dart';
import '../data_serializer/data_serializer.dart';
import '../http_client_module/http_client.dart';
import '../integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import '../key_management_module/key_manager.dart';
import '../key_management_module/android_keystore_manager.dart';
import '../key_management_module/ios_keychain_manager.dart';
import '../root_integrity_validator/root_integrity_validator.dart';
import '../root_integrity_validator/android_root_detector.dart';
import '../root_integrity_validator/ios_jailbreak_detector.dart';
import 'models/cache_default_config.dart';
import 'secure_cache_dependencies.dart';

class SecureCacheFactory {
  SecureCacheFactory._();

  static SecureCacheDependencies create({
    required CacheDefaultConfig defaultConfig,
  }) {
    // 1. Inicialização das implementações específicas da plataforma.
    final keyManager = _createKeyManager();
    final rootValidator = _createRootValidator();

    // 2. Inicialização dos módulos de infraestrutura.
    final httpClient = HttpClientImpl();

    // 3. Inicialização dos módulos de segurança.
    final cryptoEngine = CryptographyEngineImpl(
      keyManager: keyManager,
    );

    final integrityValidator = IntegrityAndExpirationValidatorImpl(
      cryptographyEngine: cryptoEngine,
    );

    // 4. Inicialização do repositório.
    final cacheRepository = CacheRepositoryImpl(
      integrityAndExpirationValidator: integrityValidator,
    );

    // 5. Inicialização das políticas de cache.
    final cachePolicyEngine = CachePolicyEngineImpl(
      defaultConfig: defaultConfig,
    );

    // 6. Composição do orquestrador.
    final orchestrator = CacheOrchestratorImpl(
      httpClient: httpClient,
      cacheRepository: cacheRepository,
      integrityAndExpirationValidator: integrityValidator,
      cachePolicyEngine: cachePolicyEngine,
      cryptographyEngine: cryptoEngine,
      dataSerializerAndClassifier: DataSerializerImpl(),
    );

    return SecureCacheDependencies(
      cacheOrchestrator: orchestrator,
      httpClient: httpClient,
      keyManager: keyManager,
      rootIntegrityValidator: rootValidator,
    );
  }

  /// Seleciona o gerenciador de chaves conforme a plataforma.
  static KeyManager _createKeyManager() {
    if (io.Platform.isIOS) {
      return IosKeychainManager();
    }

    if (io.Platform.isAndroid) {
      return AndroidKeystoreManager();
    }

    throw UnsupportedError(
      'Secure HTTP Cache supports only Android and iOS.',
    );
  }

  /// Seleciona o mecanismo de verificação de integridade do dispositivo.
  static RootIntegrityValidator _createRootValidator() {
    if (io.Platform.isAndroid) {
      return AndroidRootDetector();
    }

    if (io.Platform.isIOS) {
      return IosJailbreakDetector();
    }

    throw UnsupportedError(
      'Device integrity validation supports only Android and iOS.',
    );
  }
}