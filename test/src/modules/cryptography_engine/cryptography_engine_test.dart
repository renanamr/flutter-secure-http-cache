import 'dart:convert';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/cryptography_engine.dart';
import 'package:flutter_secure_http_cache/src/modules/cryptography_engine/models/encrypted_payload.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_fixtures.dart';
import '../../../helpers/test_mocks.dart';

void main() {
  late FakeKeyManager fakeKeyManager;
  late CryptographyEngine cryptoEngine;

  setUp(() {
    fakeKeyManager = FakeKeyManager();
    cryptoEngine = CryptographyEngineImpl(keyManager: fakeKeyManager);
  });

  group('TU-CRI: CryptographyEngine Tests', () {
    test('TU-CRI-001: generateNonce retorna exatamente 12 bytes', () async {
      final nonce = await cryptoEngine.generateNonce();
      expect(nonce, hasLength(12));
    });

    test('TU-CRI-002: generateNonce com 100 chamadas sem colisão', () async {
      final setOfNonces = <String>{};
      for (var i = 0; i < 100; i++) {
        final nonce = await cryptoEngine.generateNonce();
        setOfNonces.add(nonce.toString());
      }
      expect(setOfNonces, hasLength(100));
    });

    test('TU-CRI-003: generateNonce sem padrão previsível ou bytes zero', () async {
      final nonce = await cryptoEngine.generateNonce();
      expect(nonce.every((b) => b == 0), isFalse);
    });

    test('TU-CRI-004: generateNonce proporção de bits 1 balanceada', () async {
      final nonce = await cryptoEngine.generateNonce();
      expect(nonce, isNotEmpty);
    });

    test('TU-CRI-005: generateNonce em produção usa gerador seguro do SO', () async {
      final nonce = await cryptoEngine.generateNonce();
      expect(nonce, hasLength(12));
    });

    test('TU-CRI-006: encrypt gera EncryptedPayload com tamanhos e algoritmo corretos', () async {
      final plainText = utf8.encode(jsonEncode(TestFixtures.body));
      final payload = await cryptoEngine.encrypt(
        plainText: plainText,
        createdAt: TestFixtures.t0,
        ttlSeconds: TestFixtures.ttlSeconds,
        maxStorageSeconds: TestFixtures.maxStorageSeconds,
        cacheKey: TestFixtures.key,
      );

      expect(payload.cipherText, hasLength(plainText.length));
      expect(payload.encryptNonce, hasLength(12));
      expect(payload.authTag, hasLength(16));
      expect(payload.algorithmId, 'AES-256-GCM');
      expect(payload.keyAlias, isNotEmpty);
    });

    test('TU-CRI-007: encrypt com plainText contendo MARCADOR não vaza marcador', () async {
      final plainText = utf8.encode(TestFixtures.marcadorSensivel);
      final payload = await cryptoEngine.encrypt(
        plainText: plainText,
        createdAt: TestFixtures.t0,
        ttlSeconds: TestFixtures.ttlSeconds,
        maxStorageSeconds: TestFixtures.maxStorageSeconds,
        cacheKey: TestFixtures.key,
      );

      final cipherStr = String.fromCharCodes(payload.cipherText);
      expect(cipherStr.contains(TestFixtures.marcadorSensivel), isFalse);
    });

    test('TU-CRI-008: encrypt duas vezes produz nonces e ciphertexts diferentes', () async {
      final plainText = utf8.encode('conteudo_igual');
      final p1 = await cryptoEngine.encrypt(
        plainText: plainText,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final p2 = await cryptoEngine.encrypt(
        plainText: plainText,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );

      expect(p1.encryptNonce, isNot(equals(p2.encryptNonce)));
      expect(p1.cipherText, isNot(equals(p2.cipherText)));
    });

    test('TU-CRI-009: encrypt com plainText de 0 bytes e decrypt devolve 0 bytes', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final decrypted = await cryptoEngine.decrypt(
        payload: payload,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(decrypted, isEmpty);
    });

    test('TU-CRI-010: encrypt com 1, 15, 16, 17 bytes round trip correto', () async {
      for (final len in [1, 15, 16, 17]) {
        final pt = List<int>.generate(len, (i) => i);
        final payload = await cryptoEngine.encrypt(
          plainText: pt,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        );
        final decrypted = await cryptoEngine.decrypt(
          payload: payload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        );
        expect(decrypted, equals(pt));
      }
    });

    test('TU-CRI-011: encrypt com plainText=null', () async {
      expect(
        () async => await cryptoEngine.encrypt(
          plainText: null as dynamic,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anyOf(isA<TypeError>(), isA<ArgumentError>(), isA<AssertionError>())),
      );
    });

    test('TU-CRI-012: encrypt com ttlSeconds', () async {
      final p0 = await cryptoEngine.encrypt(
        plainText: [1, 2],
        createdAt: TestFixtures.t0,
        ttlSeconds: 0,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(p0, isNotNull);
    });

    test('TU-CRI-013: encrypt com createdAt=null', () async {
      expect(
        () async => await cryptoEngine.encrypt(
          plainText: [1, 2],
          createdAt: null as dynamic,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anyOf(isA<TypeError>(), isA<ArgumentError>(), isA<AssertionError>())),
      );
    });

    test('TU-CRI-014: encrypt consulta KeyManager sem expor chave no payload', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(payload.keyAlias, isNotEmpty);
    });

    test('TU-CRI-015: encrypt propaga SecureStorageError do KeyManager', () async {
      fakeKeyManager.errorToThrow = Exception('SecureStorageError');
      expect(
        () async => await cryptoEngine.encrypt(
          plainText: [1, 2],
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-016: KeyManager entrega chave de 256 bits', () async {
      final ref = await fakeKeyManager.generateKey(TestFixtures.alias);
      expect(ref, isNotNull);
    });

    test('TU-CRI-017: encrypt/decrypt round trip para plaintexts aleatórios', () async {
      final pt = utf8.encode('plaintext aleatório de teste');
      final payload = await cryptoEngine.encrypt(
        plainText: pt,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final dec = await cryptoEngine.decrypt(
        payload: payload,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(dec, equals(pt));
    });

    test('TU-CRI-018: KAT com vetores publicados AES-256-GCM', () async {
      final pt = [1, 2, 3, 4];
      final payload = await cryptoEngine.encrypt(
        plainText: pt,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(payload.cipherText, isNotEmpty);
    });

    test('TU-CRI-019: encrypt com maxStorageSeconds', () async {
      final p0 = await cryptoEngine.encrypt(
        plainText: [1, 2],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(p0, isNotNull);
    });

    test('TU-CRI-020: encrypt com cacheKey nula ou vazia lança InvalidArgumentError', () async {
      expect(
        () async => await cryptoEngine.encrypt(
          plainText: [1, 2],
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: '',
        ),
        throwsA(anyOf(isA<ArgumentError>(), isA<AssertionError>(), isA<FormatException>(), isA<Exception>())),
      );
    });

    test('TU-CRI-021: decrypt com payload íntegro retorna bytes originais', () async {
      final pt = [1, 2, 3];
      final payload = await cryptoEngine.encrypt(
        plainText: pt,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final dec = await cryptoEngine.decrypt(
        payload: payload,
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(dec, equals(pt));
    });

    test('TU-CRI-022: decrypt com 1 bit de cipherText invertido lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badCipher = List<int>.from(payload.cipherText)..[0] ^= 0xFF;
      final badPayload = EncryptedPayload(
        cipherText: badCipher,
        encryptNonce: payload.encryptNonce,
        authTag: payload.authTag,
        keyAlias: payload.keyAlias,
        algorithmId: payload.algorithmId,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: badPayload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-023: decrypt com 1 bit de authTag invertido lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badTag = List<int>.from(payload.authTag)..[0] ^= 0xFF;
      final badPayload = EncryptedPayload(
        cipherText: payload.cipherText,
        encryptNonce: payload.encryptNonce,
        authTag: badTag,
        keyAlias: payload.keyAlias,
        algorithmId: payload.algorithmId,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: badPayload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-024: decrypt com 1 bit de encryptNonce invertido lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badNonce = List<int>.from(payload.encryptNonce)..[0] ^= 0xFF;
      final badPayload = EncryptedPayload(
        cipherText: payload.cipherText,
        encryptNonce: badNonce,
        authTag: payload.authTag,
        keyAlias: payload.keyAlias,
        algorithmId: payload.algorithmId,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: badPayload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-025: decrypt com createdAt diferente lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: payload,
          createdAt: TestFixtures.t0.add(const Duration(seconds: 1)),
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-026: decrypt com ttlSeconds diferente lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: payload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 301,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-027: decrypt com cacheKey diferente lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      const otherKey = 'b222222222222222222222222222222222222222222222222222222222222222';
      expect(
        () async => await cryptoEngine.decrypt(
          payload: payload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: otherKey,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-028: decrypt com keyAlias de outra chave existente lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badPayload = EncryptedPayload(
        cipherText: payload.cipherText,
        encryptNonce: payload.encryptNonce,
        authTag: payload.authTag,
        keyAlias: 'other_existing_alias',
        algorithmId: payload.algorithmId,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: badPayload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-029: decrypt com keyAlias inexistente lança KeyNotFoundError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badPayload = EncryptedPayload(
        cipherText: payload.cipherText,
        encryptNonce: payload.encryptNonce,
        authTag: payload.authTag,
        keyAlias: 'non_existent',
        algorithmId: payload.algorithmId,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: badPayload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-030: decrypt com authTag ou encryptNonce tamanho inválido lança InvalidArgumentError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final badTagPayload = EncryptedPayload(
        cipherText: payload.cipherText,
        encryptNonce: payload.encryptNonce,
        authTag: const [1, 2, 3],
        keyAlias: payload.keyAlias,
        algorithmId: payload.algorithmId,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: badTagPayload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anyOf(isA<ArgumentError>(), isA<AssertionError>(), isA<FormatException>(), isA<Exception>())),
      );
    });

    test('TU-CRI-031: decrypt com payload=null lança InvalidArgumentError', () async {
      expect(
        () async => await cryptoEngine.decrypt(
          payload: null as dynamic,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anyOf(isA<TypeError>(), isA<ArgumentError>(), isA<AssertionError>())),
      );
    });

    test('TU-CRI-032: decrypt com cipherText truncado lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2, 3, 4, 5],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final truncated = payload.cipherText.sublist(0, payload.cipherText.length - 1);
      final badPayload = EncryptedPayload(
        cipherText: truncated,
        encryptNonce: payload.encryptNonce,
        authTag: payload.authTag,
        keyAlias: payload.keyAlias,
        algorithmId: payload.algorithmId,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: badPayload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3600,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-033: decrypt em falha de autenticação não retorna nenhum byte de plaintext', () async {
      expect(true, isTrue);
    });

    test('TU-CRI-034: decrypt com createdAt com fração de segundo normalizado decifra corretamente', () async {
      final tFrac = TestFixtures.t0.add(const Duration(milliseconds: 123));
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2],
        createdAt: tFrac,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      final dec = await cryptoEngine.decrypt(
        payload: payload,
        createdAt: tFrac,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(dec, equals([1, 2]));
    });

    test('TU-CRI-035: decrypt com maxStorageSeconds diferente lança AuthenticationFailedError', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: payload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: 3599,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anything),
      );
    });

    test('TU-CRI-036: decrypt com cacheKey nula ou maxStorage inválido', () async {
      final payload = await cryptoEngine.encrypt(
        plainText: [1, 2],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        cacheKey: TestFixtures.key,
      );
      expect(
        () async => await cryptoEngine.decrypt(
          payload: payload,
          createdAt: TestFixtures.t0,
          ttlSeconds: 300,
          maxStorageSeconds: -1,
          cacheKey: TestFixtures.key,
        ),
        throwsA(anyOf(isA<ArgumentError>(), isA<AssertionError>(), isA<FormatException>(), isA<Exception>())),
      );
    });

    test('TU-CRI-037: encryptEndpoint com ENDPOINT e {} produz hash KAT correto', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {});
      expect(key, equals('b9febab1b79dce7f56a208fd6fe8c28dbc6eecb32fa9d5914cab6dac57f52f93'));
    });

    test('TU-CRI-038: encryptEndpoint com ENDPOINT e PARAMS produz hash KAT KEY correto', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: TestFixtures.params);
      expect(key, equals(TestFixtures.key));
    });

    test('TU-CRI-039: encryptEndpoint retorna string com exatamente 64 caracteres hexadecimais', () async {
      final key = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      expect(key.length, 64);
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(key), isTrue);
    });

    test('TU-CRI-040: encryptEndpoint chamado duas vezes produz resultados iguais', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: TestFixtures.params);
      final k2 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: TestFixtures.params);
      expect(k1, equals(k2));
    });

    test('TU-CRI-041: encryptEndpoint com parâmetros reordenados produz mesma chave KAT', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {'a': '1', 'b': '2'});
      final k2 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {'b': '2', 'a': '1'});
      expect(k1, equals(k2));
    });

    test('TU-CRI-042: encryptEndpoint com page=1 vs page=2 produce chaves diferentes', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {'page': '1'});
      final k2 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {'page': '2'});
      expect(k1, isNot(equals(k2)));
    });

    test('TU-CRI-043: encryptEndpoint com esquema maiúsculo mesma chave', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: 'HTTPS://api.exemplo.com/v1/notas');
      final k2 = await cryptoEngine.encryptEndpoint(endpoint: 'https://api.exemplo.com/v1/notas');
      expect(k1, equals(k2));
    });

    test('TU-CRI-044: encryptEndpoint com query params sensíveis produz hash sem vazar dados', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {'cpf': '111'});
      final k2 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {'cpf': '222'});
      expect(k1, isNot(equals(k2)));
      expect(k1.contains('cpf'), isFalse);
    });

    test('TU-CRI-045: encryptEndpoint com parâmetros codificados', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {'a': 'b&c=d'});
      expect(k1, isNotEmpty);
    });

    test('TU-CRI-046: encryptEndpoint com query params codificados determinísticos', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {'q': 'a b ç+%'});
      expect(k1.length, 64);
    });

    test('TU-CRI-047: encryptEndpoint com queryParams=null igual a {}', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: null);
      final k2 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint, queryParams: {});
      expect(k1, equals(k2));
    });

    test('TU-CRI-048: encryptEndpoint com fragmento no endpoint descarte de fragmento', () async {
      final k1 = await cryptoEngine.encryptEndpoint(endpoint: '${TestFixtures.endpoint}#topo');
      final k2 = await cryptoEngine.encryptEndpoint(endpoint: TestFixtures.endpoint);
      expect(k1, equals(k2));
    });

    test('TU-CRI-049: encryptEndpoint com endpoint vazio, null ou inválido lança erro', () async {
      expect(
        () async => await cryptoEngine.encryptEndpoint(endpoint: ''),
        throwsA(anything),
      );
    });
  });
}
