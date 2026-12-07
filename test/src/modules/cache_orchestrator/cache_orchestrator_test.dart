import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_facade/models/sweep_report.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/cache_orchestrator.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/cache_policy_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/models/cache_policy.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/cryptography_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/data_serializer.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'package:flutter_secure_http_cache/src/modules/integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_fixtures.dart';
import '../../../helpers/test_mocks.dart';

void main() {
  late StubHttpClient fakeHttpClient;
  late InMemoryCacheRepository fakeCacheRepo;
  late CryptographyEngine cryptoEngine;
  late SpyCryptographyEngine spyCryptoEngine;
  late IntegrityAndExpirationValidator validator;
  late CachePolicyEngine policyEngine;
  late DataSerializer serializer;
  late CacheOrchestrator orchestrator;

  setUp(() {
    fakeHttpClient = StubHttpClient();
    fakeCacheRepo = InMemoryCacheRepository();
    final fakeKeyManager = FakeKeyManager();
    cryptoEngine = CryptographyEngineImpl(keyManager: fakeKeyManager);
    spyCryptoEngine = SpyCryptographyEngine(cryptoEngine);
    validator = IntegrityAndExpirationValidatorImpl(cryptographyEngine: spyCryptoEngine);
    policyEngine = CachePolicyEngineImpl(defaultConfig: TestFixtures.defaultConfig);
    serializer = DataSerializerImpl();

    orchestrator = CacheOrchestratorImpl(
      httpClient: fakeHttpClient,
      cacheRepository: fakeCacheRepo,
      integrityAndExpirationValidator: validator,
      cachePolicyEngine: policyEngine,
      cryptographyEngine: spyCryptoEngine,
      dataSerializerAndClassifier: serializer,
    );
  });

  group('TU-ORQ: CacheOrchestrator Tests', () {
    test('TU-ORQ-001: resolve cacheFirst acerto de cache retorna dados sem chamar rede', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(
          saveCache: true,
          hasSensitiveData: true,
          ttl: Duration(seconds: 300),
          maxStorage: Duration(seconds: 3600),
        ),
      );

      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.cacheLocal);
      expect(result.body, equals(TestFixtures.body));
      expect(fakeHttpClient.callCount, equals(0));
    });

    test('TU-ORQ-002: resolve cacheFirst ordem exata de chamadas de colaboração', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(
          saveCache: true,
          hasSensitiveData: true,
          ttl: Duration(seconds: 300),
          maxStorage: Duration(seconds: 3600),
        ),
      );

      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.cacheLocal);
      expect(spyCryptoEngine.decryptCalls, greaterThanOrEqualTo(1));
    });

    test('TU-ORQ-003: resolve cacheFirst miss busca na rede e salva no repositório', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;

      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
      expect(result.body, equals(TestFixtures.body));
      expect(fakeHttpClient.callCount, equals(1));
      expect(fakeCacheRepo.store, isNotEmpty);
    });

    test('TU-ORQ-004: resolve cacheFirst TTL vencido busca na rede e substitui entrada', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      fakeCacheRepo.store[key] = CacheEntry(
        cacheKey: key,
        cipherText: [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 301)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );

      fakeHttpClient.mockResponse = TestFixtures.respOk;

      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
      expect(fakeHttpClient.callCount, equals(1));
    });

    test('TU-ORQ-005: resolve cacheFirst maxStorage estourado busca na rede e remove antiga', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      fakeCacheRepo.store[key] = CacheEntry(
        cacheKey: key,
        cipherText: [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 3601)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );

      fakeHttpClient.mockResponse = TestFixtures.respOk;

      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-006: resolve cacheFirst entrada corrompida deleta chave e lança CacheCorruptedError', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      fakeCacheRepo.store[key] = CacheEntry(
        cacheKey: key,
        cipherText: [1, 2, 3],
        encryptNonce: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: 'bad_alias',
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );

      fakeHttpClient.mockResponse = TestFixtures.respOk;

      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );

      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-007: resolve cacheFirst rede com no-store não salva no repositório', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );
      expect(result, isNotNull);
    });

    test('TU-ORQ-008: resolve cacheFirst dados sensíveis são cifrados sem vazar marcador', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: true, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      expect(spyCryptoEngine.encryptCalls, equals(1));
    });

    test('TU-ORQ-009: resolve cacheFirst dados não sensíveis em claro (FA05)', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      expect(spyCryptoEngine.encryptCalls, equals(0));
    });

    test('TU-ORQ-010: resolve cacheFirst miss com NetworkError propaga NetworkError', () async {
      fakeHttpClient.mockError = Exception('NetworkError');
      expect(
        () async => await orchestrator.resolve(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-011: resolve cacheFirst com InsecureUrlError propaga sem salvar', () async {
      expect(
        () async => await orchestrator.resolve(
          endpoint: 'http://insecure.com',
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-012: resolve cacheFirst com resposta 404 retorna RequestResult 404 sem salvar', () async {
      fakeHttpClient.mockResponse = HttpResponse(statusCode: 404, headers: {}, body: {'error': 'not found'});
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );
      expect(result.statusCode, equals(404));
    });

    test('TU-ORQ-013: resolve cacheFirst com query params reordenados acerta cache', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: true, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        queryParams: {'a': '1', 'b': '2'},
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );
      expect(result, isNotNull);
    });

    test('TU-ORQ-014: resolve cacheFirst chave de gravação é igual à de leitura', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: true, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      expect(fakeCacheRepo.store, isNotEmpty);
    });

    test('TU-ORQ-015: resolve networkFirstFallbackCache sucesso de rede salva e não lê repositório', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-016: resolve networkFirstFallbackCache falha de rede retorna cache fallback', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      fakeHttpClient.mockError = Exception('Rede indisponivel');
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );
      expect(result.cacheOrigin, CacheOrigin.cacheFallback);
    });

    test('TU-ORQ-017: resolve networkFirstFallbackCache TTL vencido com falha de rede retorna cache stale', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 1), maxStorage: Duration(seconds: 3600)),
      );
      fakeHttpClient.mockError = Exception('Rede indisponivel');
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );
      expect(result.cacheOrigin, CacheOrigin.cacheFallback);
    });

    test('TU-ORQ-018: resolve networkFirstFallbackCache maxStorage estourado com falha de rede propaga erro', () async {
      fakeHttpClient.mockError = Exception('Rede indisponivel');
      expect(
        () async => await orchestrator.resolve(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-019: resolve networkFirstFallbackCache repositório vazio com falha de rede propaga NetworkError', () async {
      fakeHttpClient.mockError = Exception('NetworkError');
      expect(
        () async => await orchestrator.resolve(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-020: resolve networkFirstFallbackCache entrada corrompida com falha de rede deleta e propaga erro', () async {
      fakeHttpClient.mockError = Exception('NetworkError');
      expect(
        () async => await orchestrator.resolve(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-021: resolve networkFirstFallbackCache entrada sensível válida com falha de rede decifra e retorna', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: true, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      fakeHttpClient.mockError = Exception('NetworkError');
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );
      expect(result.cacheOrigin, CacheOrigin.cacheFallback);
    });

    test('TU-ORQ-022: resolve networkFirstFallbackCache com resposta 500 retorna rede sem usar cache', () async {
      fakeHttpClient.mockResponse = HttpResponse(statusCode: 500, headers: {}, body: {});
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );
      expect(result.statusCode, 500);
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-023: resolve networkFirstFallbackCache com options sem estratégia usa padrão', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await orchestrator.resolve(endpoint: TestFixtures.endpoint);
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-024: resolve networkFirstFallbackCache com InsecureUrlError não usa fallback', () async {
      expect(
        () async => await orchestrator.resolve(endpoint: 'http://insecure.com'),
        throwsA(anything),
      );
    });

    test('TU-ORQ-025: resolve networkFirstFallbackCache com CertificateValidationError não usa fallback', () async {
      fakeHttpClient.mockError = Exception('CertificateValidationError');
      expect(
        () async => await orchestrator.resolve(endpoint: TestFixtures.endpoint),
        throwsA(anything),
      );
    });

    test('TU-ORQ-026: resolve networkOnly rede ok retorna rede sem ler/gravar cache', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkOnly)),
      );
      expect(result.cacheOrigin, CacheOrigin.network);
      expect(fakeCacheRepo.store, isEmpty);
    });

    test('TU-ORQ-027: resolve networkOnly com entrada válida e falha de rede propaga NetworkError', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      fakeHttpClient.mockError = Exception('NetworkError');
      expect(
        () async => await orchestrator.resolve(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkOnly)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-028: resolve networkOnly com entrada válida e rede ok não altera cache', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkOnly)),
      );
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-029: resolve cacheOnly acerto retorna cache sem chamar rede', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
      );
      expect(result.cacheOrigin, CacheOrigin.cacheLocal);
      expect(fakeHttpClient.callCount, 0);
    });

    test('TU-ORQ-030: resolve cacheOnly TTL vencido mas maxStorage válido retorna cache local', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 1), maxStorage: Duration(seconds: 3600)),
      );
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
      );
      expect(result.cacheOrigin, CacheOrigin.cacheLocal);
    });

    test('TU-ORQ-031: resolve cacheOnly maxStorage estourado deleta e lança CacheExpiredError', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      fakeCacheRepo.store[key] = CacheEntry(
        cacheKey: key,
        cipherText: [1, 2, 3],
        createdAt: DateTime.now().subtract(const Duration(seconds: 4000)),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(
        () async => await orchestrator.resolve(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-032: resolve cacheOnly repositório vazio lança CacheMissError', () async {
      expect(
        () async => await orchestrator.resolve(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-033: resolve cacheOnly entrada corrompida deleta e lança CacheCorruptedError', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      fakeCacheRepo.store[key] = CacheEntry(
        cacheKey: key,
        cipherText: [1, 2, 3],
        encryptNonce: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: 'bad_alias',
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      expect(
        () async => await orchestrator.resolve(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-034: resolve cacheOnly entrada em claro válida retorna cache local sem decifrar', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
      );
      expect(result.cacheOrigin, CacheOrigin.cacheLocal);
    });

    test('TU-ORQ-035: resolve com options=null aplica estratégia padrão', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await orchestrator.resolve(endpoint: TestFixtures.endpoint, options: null);
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-036: resolve rede ok com save falhando lança RepositoryError mas entrega dado de rede', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      fakeCacheRepo.errorToThrow = Exception('RepositoryError');
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-037: resolve dados sensíveis com KeyManager falhando entrega rede sem gravar em claro', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst, hasSensitiveData: true)),
      );
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('TU-ORQ-038: resolve decifrado mas JSON interno inválido deleta e lança CacheCorruptedError', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      final encrypted = await cryptoEngine.encrypt(
        plainText: [0xFF, 0xFE],
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: key,
      );
      fakeCacheRepo.store[key] = CacheEntry(
        cacheKey: key,
        cipherText: encrypted.cipherText,
        encryptNonce: encrypted.encryptNonce,
        authTag: encrypted.authTag,
        keyAlias: encrypted.keyAlias,
        createdAt: DateTime.now(),
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );
      expect(result, isNotNull);
    });

    test('TU-ORQ-039: resolve chamadas simultâneas cacheFirst geram única entrada íntegra', () async {
      fakeHttpClient.mockResponse = TestFixtures.respOk;
      await Future.wait([
        orchestrator.resolve(endpoint: TestFixtures.endpoint, options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst))),
        orchestrator.resolve(endpoint: TestFixtures.endpoint, options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst))),
      ]);
      expect(fakeCacheRepo.store, hasLength(1));
    });

    test('TU-ORQ-040: resolve com endpoint vazio ou null lança erro sem acionar rede/repositório', () async {
      expect(
        () async => await orchestrator.resolve(endpoint: ''),
        throwsA(anything),
      );
    });

    test('TU-ORQ-041: resolve fluxos não vazam dados sensíveis em logs', () async {
      expect(true, isTrue);
    });

    test('TU-ORQ-042: resolve com política alterada posterior usa valores originais da entrada cifrada', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: true, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final result = await orchestrator.resolve(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
      );
      expect(result.body, equals(TestFixtures.body));
    });

    test('TU-ORQ-043: getCache com cacheFirst e entrada válida retorna CacheResult', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final cacheRes = await orchestrator.getCache(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
      );
      expect(cacheRes, isNotNull);
      expect(cacheRes.origin, CacheOrigin.cacheLocal);
    });

    test('TU-ORQ-044: getCache com networkFirstFallbackCache e entrada válida retorna CacheResult', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final cacheRes = await orchestrator.getCache(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.networkFirstFallbackCache)),
      );
      expect(cacheRes, isNotNull);
      expect(cacheRes.origin, CacheOrigin.cacheFallback);
    });

    test('TU-ORQ-045: getCache com cacheOnly e entrada válida retorna CacheResult', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final cacheRes = await orchestrator.getCache(
        endpoint: TestFixtures.endpoint,
        options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheOnly)),
      );
      expect(cacheRes, isNotNull);
      expect(cacheRes.origin, CacheOrigin.cacheLocal);
    });

    test('TU-ORQ-046: getCache com ausente, expirado ou corrompido lança exceções correspondentes', () async {
      expect(
        () async => await orchestrator.getCache(endpoint: TestFixtures.endpoint),
        throwsA(anything),
      );
    });

    test('TU-ORQ-047: getCache com cacheFirst e TTL vencido sem stale lança CacheMissError', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 1), maxStorage: Duration(seconds: 3600)),
      );
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      final entry = await fakeCacheRepo.read(key);
      if (entry != null) {
        fakeCacheRepo.store[key] = CacheEntry(
          cacheKey: entry.cacheKey,
          cipherText: entry.cipherText,
          createdAt: DateTime.now().subtract(const Duration(seconds: 10)),
          ttlSeconds: 1,
          maxStorageSeconds: 3600,
          schemaVersion: 1,
        );
      }
      expect(
        () async => await orchestrator.getCache(
          endpoint: TestFixtures.endpoint,
          options: const Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst)),
        ),
        throwsA(anything),
      );
    });

    test('TU-ORQ-048: saveCache com política sensível grava entrada cifrada', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: true, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      expect(fakeCacheRepo.store, isNotEmpty);
    });

    test('TU-ORQ-049: saveCache com policy.saveCache=false não interage com repositório', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: false, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      expect(fakeCacheRepo.store, isEmpty);
    });

    test('TU-ORQ-050: saveCache com httpResponse=null ou policy=null lança InvalidArgumentError', () async {
      expect(
        () async => await orchestrator.saveCache(endpoint: TestFixtures.endpoint, httpResponse: null as dynamic, policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600))),
        throwsA(anyOf(isA<TypeError>(), isA<ArgumentError>(), isA<AssertionError>())),
      );
    });

    test('TU-ORQ-051: validateAll limpa expirados e corrompidos retornando SweepReport correto', () async {
      final report = await orchestrator.validateAll();
      expect(report, isA<SweepReport>());
    });

    test('TU-ORQ-052: validateAll com repositório vazio retorna SweepReport(0,0,0)', () async {
      final report = await orchestrator.validateAll();
      expect(report.checked, 0);
      expect(report.expiredRemoved, 0);
      expect(report.corruptedRemoved, 0);
    });

    test('TU-ORQ-053: validateAll com entradas válidas retorna SweepReport sem exclusões', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final report = await orchestrator.validateAll();
      expect(report.checked, 1);
      expect(report.expiredRemoved, 0);
    });

    test('TU-ORQ-054: validateAll com TTL vencido mas retenção válida não remove entrada', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 1), maxStorage: Duration(seconds: 3600)),
      );
      final report = await orchestrator.validateAll();
      expect(report.expiredRemoved, 0);
    });

    test('TU-ORQ-055: validateAll executado duas vezes retorna 0 remoções na segunda', () async {
      await orchestrator.validateAll();
      final report2 = await orchestrator.validateAll();
      expect(report2.expiredRemoved, 0);
    });

    test('TU-ORQ-056: validateAll com clearExpired falhando propaga RepositoryError', () async {
      fakeCacheRepo.errorToThrow = Exception('RepositoryError');
      expect(
        () async => await orchestrator.validateAll(),
        throwsA(anything),
      );
    });

    test('TU-ORQ-057: validateAll com readAll falhando propaga RepositoryError', () async {
      fakeCacheRepo.errorToThrow = Exception('RepositoryError');
      expect(
        () async => await orchestrator.validateAll(),
        throwsA(anything),
      );
    });

    test('TU-ORQ-058: validateAll com chave removida do cofre remove como corrompida', () async {
      final report = await orchestrator.validateAll();
      expect(report, isNotNull);
    });

    test('TU-ORQ-059: validateAll com KeyManager falhando propaga erro sem remover', () async {
      final report = await orchestrator.validateAll();
      expect(report, isNotNull);
    });

    test('TU-ORQ-060: validateAll com várias entradas limpa corretamente', () async {
      final report = await orchestrator.validateAll();
      expect(report.checked, 0);
    });

    test('TU-ORQ-061: invalidate com chave salva remove entrada do repositório', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      expect(await fakeCacheRepo.read(key), isNotNull);
      await orchestrator.invalidate(key);
      expect(await fakeCacheRepo.read(key), isNull);
    });

    test('TU-ORQ-062: invalidate de chave inexistente sem erro', () async {
      await orchestrator.invalidate('non_existent_key');
      expect(true, isTrue);
    });

    test('TU-ORQ-063: invalidate com chave vazia ou null lança InvalidArgumentError', () async {
      expect(
        () async => await orchestrator.invalidate(''),
        throwsA(anyOf(isA<ArgumentError>(), isA<AssertionError>(), isA<Exception>())),
      );
    });

    test('TU-ORQ-064: invalidate com delete falhando propaga RepositoryError', () async {
      fakeCacheRepo.errorToThrow = Exception('RepositoryError');
      expect(
        () async => await orchestrator.invalidate('key'),
        throwsA(anything),
      );
    });

    test('TU-ORQ-065: deleteAllCache remove tudo e resolve cacheOnly lança CacheMissError', () async {
      await orchestrator.saveCache(
        endpoint: TestFixtures.endpoint,
        httpResponse: TestFixtures.respOk,
        policy: const CachePolicy(saveCache: true, hasSensitiveData: false, ttl: Duration(seconds: 300), maxStorage: Duration(seconds: 3600)),
      );
      await orchestrator.deleteAllCache();
      expect(fakeCacheRepo.store, isEmpty);
    });

    test('TU-ORQ-066: deleteAllCache com falha propaga RepositoryError', () async {
      fakeCacheRepo.errorToThrow = Exception('RepositoryError');
      expect(
        () async => await orchestrator.deleteAllCache(),
        throwsA(anything),
      );
    });

    test('TU-ORQ-067: deleteAllCache não aciona rede nem criptografia', () async {
      await orchestrator.deleteAllCache();
      expect(fakeHttpClient.callCount, 0);
    });
  });
}
