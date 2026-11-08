import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/http_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('HttpClientImpl Tests', () {
    test('get executes HTTP request and parses response', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.toString(), contains('https://api.example.com/data'));
        expect(request.headers['Accept'], 'application/json');
        return http.Response('{"message": "success"}', 200, headers: {
          'content-type': 'application/json',
        });
      });

      final httpClient = HttpClientImpl(client: mockClient);

      final response = await httpClient.get(
        endpoint: 'https://api.example.com/data',
        queryParams: {'page': '1'},
        options: const Options(),
      );

      expect(response.statusCode, 200);
      expect(response.body, isA<Map<String, dynamic>>());
      expect(response.body['message'], 'success');
    });

    test('post sends body and headers correctly', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.body, contains('test_name'));
        return http.Response('{"status": "created"}', 201);
      });

      final httpClient = HttpClientImpl(client: mockClient);

      final response = await httpClient.post(
        endpoint: 'https://api.example.com/create',
        body: {'name': 'test_name'},
      );

      expect(response.statusCode, 201);
      expect(response.body['status'], 'created');
    });

    test('configurePinning updates pinning configurations', () async {
      final httpClient = HttpClientImpl();
      await httpClient.configurePinning(['pin1', 'pin2']);
    });
  });
}
