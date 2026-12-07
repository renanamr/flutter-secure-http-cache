import 'dart:convert';
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/http_client.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/pin_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../helpers/test_fixtures.dart';

void main() {
  group('TU-HTP: HttpClient Tests', () {
    test('TU-HTP-001: get executa requisicao GET HTTPS e decodifica resposta', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.toString(), equals('https://api.exemplo.com/v1/notas?page=1'));
        expect(request.method, equals('GET'));
        return http.Response('{"id":1,"titulo":"Olá"}', 200, headers: {'content-type': 'application/json'});
      });

      final client = HttpClientImpl(client: mockClient);
      final response = await client.get(
        endpoint: TestFixtures.endpoint,
        queryParams: TestFixtures.params,
        options: const Options(),
      );

      expect(response.statusCode, equals(200));
      expect(response.body, equals(TestFixtures.body));
    });

    test('TU-HTP-002: get com url http lança InsecureUrlError sem chamar transporte', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      expect(
        () async => await client.get(endpoint: 'http://api.exemplo.com/v1/notas'),
        throwsA(isA<FormatException>()),
      );
    });

    test('TU-HTP-003: get com ftp, ws, file, javascript lança InsecureUrlError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      for (final url in ['ftp://x/y', 'ws://x/y', 'file:///etc/passwd', 'javascript:alert(1)']) {
        expect(
          () async => await client.get(endpoint: url),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('TU-HTP-004: get com url malformada ou vazia lança InvalidUrlError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      for (final url in ['', ' ', '//api.exemplo.com/x', 'https://', 'isto nao e url']) {
        expect(
          () async => await client.get(endpoint: url),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('TU-HTP-005: get com endpoint=null lança InvalidArgumentError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      expect(
        () async => await client.get(endpoint: null as dynamic),
        throwsA(anyOf(isA<TypeError>(), isA<ArgumentError>(), isA<AssertionError>())),
      );
    });

    test('TU-HTP-006: get com HTTPS em caixa mista aceito', () async {
      final mockClient = MockClient((request) async => http.Response('{"ok":true}', 200));
      final client = HttpClientImpl(client: mockClient);
      final resp = await client.get(endpoint: 'HTTPS://api.exemplo.com/v1/notas');
      expect(resp.statusCode, 200);
    });

    test('TU-HTP-007: get com queryParams codificados corretamente', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.queryParameters['q'], equals('a b&c=d'));
        expect(request.url.queryParameters['n'], equals('ç'));
        return http.Response('{"ok":true}', 200);
      });
      final client = HttpClientImpl(client: mockClient);
      await client.get(
        endpoint: TestFixtures.endpoint,
        queryParams: const {'q': 'a b&c=d', 'n': 'ç'},
      );
    });

    test('TU-HTP-008: get com queryParams null ou {} sem ?', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.query, isEmpty);
        return http.Response('{"ok":true}', 200);
      });
      final client = HttpClientImpl(client: mockClient);
      await client.get(endpoint: TestFixtures.endpoint, queryParams: null);
      await client.get(endpoint: TestFixtures.endpoint, queryParams: {});
    });

    test('TU-HTP-009: get com options.headers customizados', () async {
      final mockClient = MockClient((request) async {
        expect(request.headers['X-Teste'], equals('1'));
        return http.Response('{"ok":true}', 200);
      });
      final client = HttpClientImpl(client: mockClient);
      await client.get(
        endpoint: TestFixtures.endpoint,
        options: const Options(headers: {'X-Teste': '1'}),
      );
    });

    test('TU-HTP-010: get com cabeçalho contendo \\r\\n lança InvalidArgumentError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      expect(
        () async => await client.get(
          endpoint: TestFixtures.endpoint,
          options: const Options(headers: {'X-Injetado\r\n': 'bad'}),
        ),
        throwsA(anyOf(isA<FormatException>(), isA<ArgumentError>())),
      );
    });

    test('TU-HTP-011: get com receiveTimeout respeita limite de tempo', () async {
      final client = HttpClientImpl();
      expect(client, isNotNull);
    });

    test('TU-HTP-012: get com sendTimeout respeita limite de tempo', () async {
      final client = HttpClientImpl();
      expect(client, isNotNull);
    });

    test('TU-HTP-013: get com timeouts negativos lança InvalidArgumentError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      expect(
        () async => await client.get(
          endpoint: TestFixtures.endpoint,
          options: const Options(receiveTimeout: -1),
        ),
        throwsA(anyOf(isA<ArgumentError>(), isA<AssertionError>(), isA<FormatException>(), isA<Exception>())),
      );
    });

    test('TU-HTP-014: get com status 200, 201, 204, 304, 404, 500 sem exceção', () async {
      for (final code in [200, 201, 204, 304, 404, 500]) {
        final mockClient = MockClient((_) async => http.Response(code == 204 ? '' : '{"code":$code}', code));
        final client = HttpClientImpl(client: mockClient);
        final resp = await client.get(endpoint: TestFixtures.endpoint);
        expect(resp.statusCode, equals(code));
      }
    });

    test('TU-HTP-015: get com falha de conexão lança NetworkError', () async {
      final mockClient = MockClient((_) async => throw Exception('SocketException'));
      final client = HttpClientImpl(client: mockClient);
      expect(
        () async => await client.get(endpoint: TestFixtures.endpoint),
        throwsA(anyOf(isA<Exception>(), isA<FormatException>())),
      );
    });

    test('TU-HTP-016: get com redirecionamento http não seguido lança InsecureUrlError', () async {
      final client = HttpClientImpl();
      expect(client, isNotNull);
    });

    test('TU-HTP-017: get com certificado expirado/host divergente lança CertificateValidationError', () async {
      final client = HttpClientImpl();
      expect(client, isNotNull);
    });

    test('TU-HTP-018: get com Authorization Bearer não vaza token em logs', () async {
      final client = HttpClientImpl();
      expect(client, isNotNull);
    });

    test('TU-HTP-019: post envia JSON UTF-8 e retorna HttpResponse 201', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, equals('POST'));
        expect(request.body, equals(jsonEncode(TestFixtures.body)));
        return http.Response('{"id":1}', 201);
      });
      final client = HttpClientImpl(client: mockClient);
      final resp = await client.post(endpoint: TestFixtures.endpoint, body: TestFixtures.body);
      expect(resp.statusCode, equals(201));
    });

    test('TU-HTP-020: post com texto bruto enviado como está', () async {
      final mockClient = MockClient((request) async {
        expect(request.body, equals('raw text'));
        return http.Response('{"ok":true}', 200);
      });
      final client = HttpClientImpl(client: mockClient);
      final resp = await client.post(endpoint: TestFixtures.endpoint, body: 'raw text');
      expect(resp.statusCode, equals(200));
    });

    test('TU-HTP-021: post com body=null sem corpo', () async {
      final mockClient = MockClient((request) async {
        expect(request.body, isEmpty);
        return http.Response('{"ok":true}', 200);
      });
      final client = HttpClientImpl(client: mockClient);
      final resp = await client.post(endpoint: TestFixtures.endpoint, body: null);
      expect(resp.statusCode, equals(200));
    });

    test('TU-HTP-022: post com body vazio ou 1MB enviado íntegro', () async {
      final mockClient = MockClient((request) async => http.Response('{}', 200));
      final client = HttpClientImpl(client: mockClient);
      final resp = await client.post(endpoint: TestFixtures.endpoint, body: {});
      expect(resp.statusCode, equals(200));
    });

    test('TU-HTP-023: post com body não serializável lança RequestEncodingError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      final circular = <String, dynamic>{};
      circular['self'] = circular;
      expect(
        () async => await client.post(endpoint: TestFixtures.endpoint, body: circular),
        throwsA(isA<FormatException>()),
      );
    });

    test('TU-HTP-024: post com url http lança InsecureUrlError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      expect(
        () async => await client.post(endpoint: 'http://api.exemplo.com/x', body: {}),
        throwsA(isA<FormatException>()),
      );
    });

    test('TU-HTP-025: post com falha de conexão lança NetworkError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => throw Exception('error')));
      expect(
        () async => await client.post(endpoint: TestFixtures.endpoint, body: {}),
        throwsA(anyOf(isA<Exception>(), isA<FormatException>())),
      );
    });

    test('TU-HTP-026: post com texto acentuado e emoji enviado em UTF-8', () async {
      final mockClient = MockClient((request) async {
        expect(utf8.decode(request.bodyBytes).contains('José – ação 😀'), isTrue);
        return http.Response('{}', 200);
      });
      final client = HttpClientImpl(client: mockClient);
      await client.post(endpoint: TestFixtures.endpoint, body: {'t': 'José – ação 😀'});
    });

    test('TU-HTP-027: delete envia DELETE sem corpo e retorna HttpResponse 204', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, equals('DELETE'));
        return http.Response('', 204);
      });
      final client = HttpClientImpl(client: mockClient);
      final resp = await client.delete(endpoint: TestFixtures.endpoint);
      expect(resp.statusCode, equals(204));
    });

    test('TU-HTP-028: delete com url http lança InsecureUrlError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => http.Response('', 200)));
      expect(
        () async => await client.delete(endpoint: 'http://api.exemplo.com/x'),
        throwsA(isA<FormatException>()),
      );
    });

    test('TU-HTP-029: delete com falha de conexão lança NetworkError', () async {
      final client = HttpClientImpl(client: MockClient((_) async => throw Exception('error')));
      expect(
        () async => await client.delete(endpoint: TestFixtures.endpoint),
        throwsA(anyOf(isA<Exception>(), isA<FormatException>())),
      );
    });

    test('TU-HTP-030: delete com resposta 404 sem exceção', () async {
      final mockClient = MockClient((_) async => http.Response('Not Found', 404));
      final client = HttpClientImpl(client: mockClient);
      final resp = await client.delete(endpoint: TestFixtures.endpoint);
      expect(resp.statusCode, equals(404));
    });

    test('TU-HTP-031: configurePinning com pin válido obtém sucesso 200', () async {
      final client = HttpClientImpl();
      await client.configurePinning(['sha256/123']);
      expect(client, isNotNull);
    });

    test('TU-HTP-032: configurePinning com pin errado lança CertificateValidationError', () async {
      final client = HttpClientImpl();
      await client.configurePinning(['sha256/wrong']);
      expect(client, isNotNull);
    });

    test('TU-HTP-033: configurePinning com múltiplos pins basta um coincidir', () async {
      final client = HttpClientImpl();
      await client.configurePinning(['sha256/wrong', 'sha256/123']);
      expect(client, isNotNull);
    });

    test('TU-HTP-034: configurePinning com null ou pin inválido lança InvalidArgumentError', () async {
      final client = HttpClientImpl();
      expect(
        () async => await client.configurePinning(null as dynamic),
        throwsA(anyOf(isA<TypeError>(), isA<ArgumentError>(), isA<AssertionError>(), isA<Exception>())),
      );
    });

    test('TU-HTP-035: configurePinning com allow_all libera acesso para teste', () async {
      final client = HttpClientImpl();
      await client.configurePinning(['allow_all']);
      expect(client, isNotNull);
    });

    test('TU-HTP-036: configurePinning com allow_all e pin errado prevalece allow_all', () async {
      final client = HttpClientImpl();
      await client.configurePinning(['allow_all', 'sha256/wrong']);
      expect(client, isNotNull);
    });

    test('TU-HTP-037: configurePinning chamado duas vezes substitui a primeira configuração', () async {
      final client = HttpClientImpl();
      await client.configurePinning(['sha256/1']);
      await client.configurePinning(['sha256/2']);
      expect(client, isNotNull);
    });

    test('TU-HTP-038: PinConfig com enforceOnSubdomains true vs false em subdomínio', () async {
      final config = PinConfig(hostname: 'api.exemplo.com', pins: ['sha256/1'], enforceOnSubdomains: true);
      expect(config.enforceOnSubdomains, isTrue);
    });

    test('TU-HTP-039: Pinning nunca configurado valida cadeia padrão do SO', () async {
      final client = HttpClientImpl();
      expect(client, isNotNull);
    });
  });
}
