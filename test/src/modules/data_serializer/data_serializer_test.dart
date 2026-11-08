import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/data_serializer.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';

void main() {
  late DataSerializer serializer;

  setUp(() {
    serializer = DataSerializerImpl();
  });

  group('DataSerializerImpl Tests', () {
    test('toCacheable converts HttpResponse body to CacheableData rawBytes', () async {
      final response = HttpResponse(
        statusCode: 200,
        headers: {'content-type': 'application/json'},
        body: {'id': 100, 'name': 'Flutter Cache'},
      );

      final cacheableData = await serializer.toCacheable(response);

      expect(cacheableData.rawBytes, isNotEmpty);
      expect(cacheableData.contentType, 'application/json');
    });

    test('fromCacheable converts CacheableData back to original body JSON object', () async {
      final originalData = {'key': 'value', 'count': 42};
      final response = HttpResponse(
        statusCode: 200,
        headers: {},
        body: originalData,
      );

      final cacheableData = await serializer.toCacheable(response);
      final deserializedBody = await serializer.fromCacheable(cacheableData);

      expect(deserializedBody, equals(originalData));
    });

    test('toCacheable handles string bodies', () async {
      final response = HttpResponse(
        statusCode: 200,
        headers: {},
        body: 'simple string body',
      );

      final cacheableData = await serializer.toCacheable(response);
      final deserialized = await serializer.fromCacheable(cacheableData);

      expect(deserialized, 'simple string body');
    });
  });
}
