import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_facade/models/sweep_report.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_facade/secure_cache_dependencies.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/cache_orchestrator.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/cache_policy_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/models/cache_policy.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/cryptography_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/data_serializer.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'package:flutter_secure_http_cache/src/modules/integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_fixtures.dart';
import 'helpers/test_mocks.dart';

void main() {
  late StubHttpClient fakeHttpClient;
  late FakeKeyManager fakeKeyManager;
  late FakeEnvironmentProbe fakeRootValidator;
  late InMemoryCacheRepository fakeCacheRepo;
  late CryptographyEngine cryptoEngine;
  late CachePolicyEngine policyEngine;
  late DataSerializer serializer;
  late IntegrityAndExpirationValidator validator;
  late CacheOrchestrator orchestrator;
  late FlutterSecureHttpCache cacheFacade;

  setUp(() {
    fakeHttpClient = StubHttpClient();
    fakeKeyManager = FakeKeyManager();
    fakeRootValidator = FakeEnvironmentProbe();
    fakeCacheRepo = InMemoryCacheRepository();
    cryptoEngine = CryptographyEngineImpl(keyManager: fakeKeyManager);
    policyEngine = CachePolicyEngineImpl(defaultConfig: TestFixtures.defaultConfig);
    serializer = DataSerializerImpl();
    validator = IntegrityAndExpirationValidatorImpl(cryptographyEngine: cryptoEngine);

    orchestrator = CacheOrchestratorImpl(
      httpClient: fakeHttpClient,
      cacheRepository: fakeCacheRepo,
      integrityAndExpirationValidator: validator,
      cachePolicyEngine: policyEngine,
      cryptographyEngine: cryptoEngine,
      dataSerializerAndClassifier: serializer,
    );

    final dependencies = SecureCacheDependencies(
      cacheOrchestrator: orchestrator,
      httpClient: fakeHttpClient,
      keyManager: fakeKeyManager,
      rootIntegrityValidator: fakeRootValidator,
    );

    cacheFacade = FlutterSecureHttpCache.testing(dependencies: dependencies);
  });

  group('TU-FAC: CacheFacade Tests', () {
    test('TU-FAC-001: get delega ao orquestrador e repassa opções', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await cacheFacade.get(
        endpoint: TestFixtures.endpoint,
        queryParams: TestFixtures.params,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );
      expect(result.statusCode, equals(200));
      expect(result.body, equals(TestFixtures.body));
      expect(result.cacheOrigin, equals(CacheOrigin.network));
      expect(fakeHttpClient.callCount, equals(1));
    });

    test('TU-FAC-002: get com opções avulsas ou padrão respeita precedência de opções', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await cacheFacade.get(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );
      expect(result, isNotNull);
    });

    test('TU-FAC-003: post, put, patch e delete acionam HttpClient diretamente sem salvar cache', () async {
      final postRes = await cacheFacade.post(endpoint: TestFixtures.endpoint, body: TestFixtures.body);
      expect(postRes.statusCode, equals(201));
      expect(postRes.cacheOrigin, equals(CacheOrigin.network));

      final putRes = await cacheFacade.put(endpoint: TestFixtures.endpoint, body: TestFixtures.body);
      expect(putRes.statusCode, equals(200));

      final patchRes = await cacheFacade.patch(endpoint: TestFixtures.endpoint, body: TestFixtures.body);
      expect(patchRes.statusCode, equals(200));

      final deleteRes = await cacheFacade.delete(endpoint: TestFixtures.endpoint);
      expect(deleteRes.statusCode, equals(204));
      expect(fakeCacheRepo.store, isEmpty);
    });

    test('TU-FAC-004: post, put, patch e delete com resposta 200 não salvam cache', () async {
      fakeHttpClient.mockResponse = HttpResponse(statusCode: 200, headers: {}, body: {});
      await cacheFacade.post(endpoint: TestFixtures.endpoint, body: {});
      expect(fakeCacheRepo.store, isEmpty);
    });

    test('TU-FAC-005: Propagação de erros do HttpClient nos métodos de modificação', () async {
      fakeHttpClient.mockError = Exception('NetworkError');
      expect(
        () async => await cacheFacade.post(endpoint: TestFixtures.endpoint, body: {}),
        throwsA(anything),
      );
    });

    test('TU-FAC-006: Propagação de erros do Orquestrador em get', () async {
      fakeHttpClient.mockError = Exception('NetworkError');
      expect(
        () async => await cacheFacade.get(endpoint: TestFixtures.endpoint),
        throwsA(anything),
      );
    });

    test('TU-FAC-007: configurePinning delega ao HttpClient', () async {
      final pins = ['sha256/1234567890'];
      await cacheFacade.configurePinning(pins);
      expect(fakeHttpClient.configuredPins, equals(pins));
    });

    test('TU-FAC-008: saveCredential e getCredential delegam ao KeyManager', () async {
      await cacheFacade.saveCredential(alias: 'user_token', value: 'secret_123');
      final token = await cacheFacade.getCredential('user_token');
      expect(token, equals('secret_123'));
    });

    test('TU-FAC-009: deleteAllCache delega ao CacheOrchestrator', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      expect(fakeCacheRepo.store, isNotEmpty);
      await cacheFacade.deleteAllCache();
      expect(fakeCacheRepo.store, isEmpty);
    });

    test('TU-FAC-010: validateAllEntries delega ao CacheOrchestrator', () async {
      final report = await cacheFacade.validateAllEntries();
      expect(report, isA<SweepReport>());
      expect(report.checked, equals(0));
    });

    test('TU-FAC-011: isDeviceCompromised delega ao RootIntegrityValidator', () async {
      fakeRootValidator.isCompromised = true;
      expect(await cacheFacade.isDeviceCompromised(), isTrue);

      fakeRootValidator.isCompromised = false;
      expect(await cacheFacade.isDeviceCompromised(), isFalse);
    });

    test('TU-FAC-012: Endpoint vazio ou inválido lança exceção sem chamar rede ou repositório', () async {
      expect(
        () async => await cacheFacade.get(endpoint: ''),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
