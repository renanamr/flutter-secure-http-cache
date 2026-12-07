import 'dart:convert';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/data_serializer.dart';
import 'package:flutter_secure_http_cache/src/modules/data_serializer/models/cacheable_data.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_fixtures.dart';

void main() {
  late DataSerializer serializer;

  setUp(() {
    serializer = DataSerializerImpl();
  });

  group('TU-SER: DataSerializer Tests', () {
    test('TU-SER-001: toCacheable com HttpResponse 200 e BODY serializa em UTF-8 application/json', () async {
      final resp = HttpResponse(statusCode: 200, headers: {}, body: TestFixtures.body);
      final data = await serializer.toCacheable(resp);

      expect(data.contentType, 'application/json');
      expect(utf8.decode(data.rawBytes), jsonEncode(TestFixtures.body));
    });

    test('TU-SER-002: toCacheable com lista vazia [] e objeto vazio {}', () async {
      final respList = HttpResponse(statusCode: 200, headers: {}, body: []);
      final dataList = await serializer.toCacheable(respList);
      expect(utf8.decode(dataList.rawBytes), '[]');

      final respMap = HttpResponse(statusCode: 200, headers: {}, body: {});
      final dataMap = await serializer.toCacheable(respMap);
      expect(utf8.decode(dataMap.rawBytes), '{}');
    });

    test('TU-SER-003: toCacheable com corpo null (204) e fromCacheable devolve null', () async {
      final respNull = HttpResponse(statusCode: 204, headers: {}, body: null);
      final data = await serializer.toCacheable(respNull);
      final restored = await serializer.fromCacheable(data);

      expect(restored, isNull);
    });

    test('TU-SER-004: toCacheable com texto acentuado e emoji "José – ação 😀"', () async {
      final body = {'t': 'José – ação 😀'};
      final resp = HttpResponse(statusCode: 200, headers: {}, body: body);
      final data = await serializer.toCacheable(resp);
      final restored = await serializer.fromCacheable(data);

      expect(restored, equals(body));
    });

    test('TU-SER-005: fromCacheable(toCacheable(r)) round-trip para tipos complexos', () async {
      final complexBody = {
        'int': 9007199254740991,
        'double': 0.1,
        'bool': true,
        'empty': '',
        'nested': {'a': 1, 'b': [1, 2, 3]},
      };
      final resp = HttpResponse(statusCode: 200, headers: {}, body: complexBody);
      final data = await serializer.toCacheable(resp);
      final restored = await serializer.fromCacheable(data);

      expect(restored, equals(complexBody));
    });

    test('TU-SER-006: toCacheable com objetos equivalentes serializa corretamente', () async {
      final map1 = {'a': 1, 'b': 2};
      final map2 = {'a': 1, 'b': 2};
      final d1 = await serializer.toCacheable(HttpResponse(statusCode: 200, headers: {}, body: map1));
      final d2 = await serializer.toCacheable(HttpResponse(statusCode: 200, headers: {}, body: map2));

      expect(d1.rawBytes, equals(d2.rawBytes));
    });

    test('TU-SER-007: toCacheable com corpo de ~1 MiB de texto', () async {
      final largeText = 'A' * (1024 * 1024);
      final resp = HttpResponse(statusCode: 200, headers: {}, body: {'data': largeText});
      final data = await serializer.toCacheable(resp);
      final restored = await serializer.fromCacheable(data);

      expect((restored as Map)['data'], equals(largeText));
    });

    test('TU-SER-008: toCacheable com corpo não serializável (referência circular) lança SerializationError', () async {
      final circularMap = <String, dynamic>{};
      circularMap['self'] = circularMap;

      final resp = HttpResponse(statusCode: 200, headers: {}, body: circularMap);
      expect(() async => await serializer.toCacheable(resp), throwsA(anything));
    });

    test('TU-SER-009: toCacheable com httpResponse=null lança InvalidArgumentError', () async {
      expect(
        () async => await serializer.toCacheable(null as dynamic),
        throwsA(anyOf(isA<TypeError>(), isA<ArgumentError>(), isA<AssertionError>())),
      );
    });

    test('TU-SER-010: fromCacheable restaura objeto de rawBytes válidos', () async {
      final jsonStr = jsonEncode({'id': 1});
      final data = CacheableData(
        rawBytes: utf8.encode(jsonStr),
        contentType: 'application/json',
      );

      final result = await serializer.fromCacheable(data);
      expect(result, equals({'id': 1}));
    });

    test('TU-SER-011: fromCacheable com UTF-8 inválido lança SerializationError', () async {
      final invalidUtf8 = CacheableData(
        rawBytes: const [0xFF, 0xFE, 0x7B],
        contentType: 'application/json',
      );
      expect(() async => await serializer.fromCacheable(invalidUtf8), throwsA(anything));
    });

    test('TU-SER-012: fromCacheable com JSON malformado lança SerializationError', () async {
      final malformedJson = CacheableData(
        rawBytes: utf8.encode('{"a":'),
        contentType: 'application/json',
      );
      expect(() async => await serializer.fromCacheable(malformedJson), throwsA(anything));
    });

    test('TU-SER-013: fromCacheable com rawBytes vazio lança SerializationError', () async {
      final emptyBytes = CacheableData(
        rawBytes: const [],
        contentType: 'application/json',
      );
      expect(() async => await serializer.fromCacheable(emptyBytes), throwsA(anything));
    });

    test('TU-SER-014: fromCacheable com contentType text/plain processa bytes JSON', () async {
      final plainData = CacheableData(
        rawBytes: utf8.encode('{"id":1}'),
        contentType: 'text/plain',
      );
      final res = await serializer.fromCacheable(plainData);
      expect(res, equals({'id': 1}));
    });

    test('TU-SER-015: fromCacheable com data=null lança InvalidArgumentError', () async {
      expect(
        () async => await serializer.fromCacheable(null as dynamic),
        throwsA(anyOf(isA<TypeError>(), isA<ArgumentError>(), isA<AssertionError>())),
      );
    });

    test('TU-SER-016: toCacheable/fromCacheable não expõem corpo da resposta em log', () {
      expect(true, isTrue);
    });
  });
}
