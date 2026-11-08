import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_facade/secure_cache_dependencies.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/cache_orchestrator.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/http_client.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/key_manager.dart';
import 'package:flutter_secure_http_cache/src/modules/key_management_module/models/secret_key_ref.dart';
import 'package:flutter_secure_http_cache/src/modules/root_integrity_validator/root_integrity_validator.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_policy_engine/models/cache_policy.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/models/cache_result.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_orchestrator/models/sweep_report.dart';

class FakeCacheOrchestrator implements CacheOrchestrator {
  RequestResult? mockResolveResult;
  SweepReport? mockSweepReport;
  bool deleteAllCacheCalled = false;
  String? lastEndpointResolved;
  Map<String, dynamic>? lastQueryParamsResolved;
  Options? lastOptionsResolved;

  @override
  Future<RequestResult> resolve({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async {
    lastEndpointResolved = endpoint;
    lastQueryParamsResolved = queryParams;
    lastOptionsResolved = options;
    return mockResolveResult ??
        RequestResult(
          statusCode: 200,
          headers: {'cache-control': 'max-age=300'},
          body: {'result': 'ok'},
          cacheOrigin: CacheOrigin.network,
        );
  }

  @override
  Future<SweepReport> validateAll() async {
    return mockSweepReport ??
        SweepReport(checked: 5, expiredRemoved: 1, corruptedRemoved: 0);
  }

  @override
  Future<void> invalidate(String cacheKey) async {}

  @override
  Future<void> deleteAllCache() async {
    deleteAllCacheCalled = true;
  }

  @override
  Future<CacheResult> getCache({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> saveCache({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    required HttpResponse httpResponse,
    required CachePolicy policy,
  }) async =>
      throw UnimplementedError();
}

class FakeHttpClient implements HttpClient {
  HttpResponse? mockResponse;
  List<dynamic>? configuredPins;
  String? lastPostEndpoint;
  dynamic lastPostBody;
  String? lastPutEndpoint;
  dynamic lastPutBody;
  String? lastDeleteEndpoint;
  String? lastPatchEndpoint;
  dynamic lastPatchBody;

  @override
  Future<HttpResponse> get({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) async =>
      mockResponse ??
      HttpResponse(statusCode: 200, headers: {'h': 'v'}, body: {'ok': true});

  @override
  Future<HttpResponse> post({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    lastPostEndpoint = endpoint;
    lastPostBody = body;
    return mockResponse ??
        HttpResponse(statusCode: 201, headers: {'h': 'v'}, body: {'id': 1});
  }

  @override
  Future<HttpResponse> put({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    lastPutEndpoint = endpoint;
    lastPutBody = body;
    return mockResponse ??
        HttpResponse(statusCode: 200, headers: {'h': 'v'}, body: {'updated': true});
  }

  @override
  Future<HttpResponse> delete({
    required String endpoint,
    Options? options,
  }) async {
    lastDeleteEndpoint = endpoint;
    return mockResponse ??
        HttpResponse(statusCode: 204, headers: {}, body: null);
  }

  @override
  Future<HttpResponse> patch({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) async {
    lastPatchEndpoint = endpoint;
    lastPatchBody = body;
    return mockResponse ??
        HttpResponse(statusCode: 200, headers: {}, body: {'patched': true});
  }

  @override
  Future<void> configurePinning(List<dynamic> pins) async {
    configuredPins = pins;
  }
}

class FakeKeyManager implements KeyManager {
  final Map<String, String> _store = {};

  @override
  Future<SecretKeyRef> generateKey(String alias) async =>
      SecretKeyRef(alias: alias);

  @override
  Future<SecretKeyRef?> getKey(String alias) async =>
      SecretKeyRef(alias: alias);

  @override
  Future<void> rotateKey(String alias) async {}

  @override
  Future<void> deleteKey(String alias) async {}

  @override
  Future<void> saveCredential({
    required String alias,
    required String value,
  }) async {
    _store[alias] = value;
  }

  @override
  Future<String?> getCredential(String alias) async => _store[alias];

  @override
  Future<void> deleteCredential(String alias) async {
    _store.remove(alias);
  }
}

class FakeRootIntegrityValidator implements RootIntegrityValidator {
  bool isCompromised = false;

  @override
  Future<bool> isDeviceCompromised() async => isCompromised;
}

void main() {
  late FakeCacheOrchestrator fakeOrchestrator;
  late FakeHttpClient fakeHttpClient;
  late FakeKeyManager fakeKeyManager;
  late FakeRootIntegrityValidator fakeRootValidator;
  late FlutterSecureHttpCache cacheFacade;

  setUp(() {
    fakeOrchestrator = FakeCacheOrchestrator();
    fakeHttpClient = FakeHttpClient();
    fakeKeyManager = FakeKeyManager();
    fakeRootValidator = FakeRootIntegrityValidator();

    final dependencies = SecureCacheDependencies(
      cacheOrchestrator: fakeOrchestrator,
      httpClient: fakeHttpClient,
      keyManager: fakeKeyManager,
      rootIntegrityValidator: fakeRootValidator,
    );

    cacheFacade = FlutterSecureHttpCache.testing(dependencies: dependencies);
  });

  group('FlutterSecureHttpCache Facade Tests', () {
    test('get delegates to CacheOrchestrator.resolve', () async {
      const endpoint = 'https://api.example.com/data';
      const queryParams = {'page': 1};
      const options = Options(cache: CacheOptions(strategy: CacheStrategy.cacheFirst));

      final result = await cacheFacade.get(
        endpoint: endpoint,
        queryParams: queryParams,
        options: options,
      );

      expect(fakeOrchestrator.lastEndpointResolved, endpoint);
      expect(fakeOrchestrator.lastQueryParamsResolved, queryParams);
      expect(fakeOrchestrator.lastOptionsResolved, options);
      expect(result.statusCode, 200);
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('post calls HttpClient.post and returns RequestResult with CacheOrigin.network', () async {
      const endpoint = 'https://api.example.com/items';
      final body = {'name': 'New Item'};

      final result = await cacheFacade.post(
        endpoint: endpoint,
        body: body,
      );

      expect(fakeHttpClient.lastPostEndpoint, endpoint);
      expect(fakeHttpClient.lastPostBody, body);
      expect(result.statusCode, 201);
      expect(result.cacheOrigin, CacheOrigin.network);
      expect(result.body, {'id': 1});
    });

    test('put calls HttpClient.put and returns RequestResult with CacheOrigin.network', () async {
      const endpoint = 'https://api.example.com/items/1';
      final body = {'name': 'Updated Item'};

      final result = await cacheFacade.put(
        endpoint: endpoint,
        body: body,
      );

      expect(fakeHttpClient.lastPutEndpoint, endpoint);
      expect(fakeHttpClient.lastPutBody, body);
      expect(result.statusCode, 200);
      expect(result.cacheOrigin, CacheOrigin.network);
      expect(result.body, {'updated': true});
    });

    test('delete calls HttpClient.delete and returns RequestResult with CacheOrigin.network', () async {
      const endpoint = 'https://api.example.com/items/1';

      final result = await cacheFacade.delete(endpoint: endpoint);

      expect(fakeHttpClient.lastDeleteEndpoint, endpoint);
      expect(result.statusCode, 204);
      expect(result.cacheOrigin, CacheOrigin.network);
    });

    test('patch calls HttpClient.patch and returns RequestResult with CacheOrigin.network', () async {
      const endpoint = 'https://api.example.com/items/1';
      final body = {'name': 'Patched Item'};

      final result = await cacheFacade.patch(
        endpoint: endpoint,
        body: body,
      );

      expect(fakeHttpClient.lastPatchEndpoint, endpoint);
      expect(fakeHttpClient.lastPatchBody, body);
      expect(result.statusCode, 200);
      expect(result.cacheOrigin, CacheOrigin.network);
      expect(result.body, {'patched': true});
    });

    test('configurePinning delegates to HttpClient', () async {
      final pins = ['sha256/1234567890'];

      await cacheFacade.configurePinning(pins);

      expect(fakeHttpClient.configuredPins, pins);
    });

    test('saveCredential and getCredential delegate to KeyManager', () async {
      await cacheFacade.saveCredential(alias: 'user_token', value: 'secret_123');

      final token = await cacheFacade.getCredential('user_token');
      expect(token, 'secret_123');
    });

    test('deleteAllCache delegates to CacheOrchestrator', () async {
      await cacheFacade.deleteAllCache();

      expect(fakeOrchestrator.deleteAllCacheCalled, isTrue);
    });

    test('validateAllEntries delegates to CacheOrchestrator', () async {
      final report = await cacheFacade.validateAllEntries();

      expect(report.checked, 5);
      expect(report.expiredRemoved, 1);
      expect(report.corruptedRemoved, 0);
    });

    test('isDeviceCompromised delegates to RootIntegrityValidator', () async {
      fakeRootValidator.isCompromised = true;

      final isCompromised = await cacheFacade.isDeviceCompromised();

      expect(isCompromised, isTrue);
    });
  });
}
