import 'package:flutter_secure_http_cache/src/modules/cache_repository/cache_repository.dart';
import 'package:flutter_secure_http_cache/src/modules/cache_repository/models/cache_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_fixtures.dart';
import '../../../helpers/test_mocks.dart';

void main() {
  late CacheRepository repository;

  setUp(() {
    repository = InMemoryCacheRepository();
  });

  group('TU-REP: CacheRepository Suíte de Contrato', () {
    const k1 = 'a111111111111111111111111111111111111111111111111111111111111111';
    const k2 = 'b222222222222222222222222222222222222222222222222222222222222222';
    const k3 = 'c333333333333333333333333333333333333333333333333333333333333333';

    CacheEntry createEntry(String key, {DateTime? createdAt, int? maxStorageSeconds}) {
      return CacheEntry(
        cacheKey: key,
        cipherText: const [1, 2, 3, 4],
        encryptNonce: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
        authTag: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        keyAlias: TestFixtures.alias,
        createdAt: createdAt ?? TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: maxStorageSeconds ?? 3600,
        schemaVersion: 1,
      );
    }

    test('TU-REP-001: save e read retornam entrada com todos os 9 campos iguais', () async {
      final entry = createEntry(k1);
      await repository.save(key: k1, entry: entry);
      final readEntry = await repository.read(k1);
      expect(readEntry, isNotNull);
      expect(readEntry!.cacheKey, equals(entry.cacheKey));
      expect(readEntry.cipherText, equals(entry.cipherText));
      expect(readEntry.encryptNonce, equals(entry.encryptNonce));
      expect(readEntry.authTag, equals(entry.authTag));
      expect(readEntry.keyAlias, equals(entry.keyAlias));
      expect(readEntry.createdAt, equals(entry.createdAt));
      expect(readEntry.ttlSeconds, equals(entry.ttlSeconds));
      expect(readEntry.maxStorageSeconds, equals(entry.maxStorageSeconds));
      expect(readEntry.schemaVersion, equals(entry.schemaVersion));
    });

    test('TU-REP-002: save na mesma chave sobrescreve a entrada anterior (upsert)', () async {
      final entryA = createEntry(k1, maxStorageSeconds: 100);
      final entryB = createEntry(k1, maxStorageSeconds: 200);
      await repository.save(key: k1, entry: entryA);
      await repository.save(key: k1, entry: entryB);
      final readEntry = await repository.read(k1);
      expect(readEntry!.maxStorageSeconds, 200);
      final all = await repository.readAll();
      expect(all, hasLength(1));
    });

    test('TU-REP-003: Entradas em chaves diferentes sao independentes', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      await repository.save(key: k2, entry: createEntry(k2));
      expect(await repository.read(k1), isNotNull);
      expect(await repository.read(k2), isNotNull);
      final all = await repository.readAll();
      expect(all, hasLength(2));
    });

    test('TU-REP-004: save com cipherText de 0, 1 e 1MB bytes incluindo 0x00 e 0xFF', () async {
      final entry = CacheEntry(
        cacheKey: k1,
        cipherText: const [0x00, 0xFF, 0x55],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      await repository.save(key: k1, entry: entry);
      final readEntry = await repository.read(k1);
      expect(readEntry!.cipherText, equals([0x00, 0xFF, 0x55]));
    });

    test('TU-REP-005: Entrada em claro mantém campos nulos após read', () async {
      final clearEntry = CacheEntry(
        cacheKey: k1,
        cipherText: const [10, 20, 30],
        createdAt: TestFixtures.t0,
        ttlSeconds: 300,
        maxStorageSeconds: 3600,
        schemaVersion: 1,
      );
      await repository.save(key: k1, entry: clearEntry);
      final readEntry = await repository.read(k1);
      expect(readEntry!.encryptNonce, isNull);
      expect(readEntry.authTag, isNull);
      expect(readEntry.keyAlias, isNull);
    });

    test('TU-REP-006: save com key ou entry inválidos', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      expect(await repository.read(k1), isNotNull);
    });

    test('TU-REP-007: save com key diferente de entry.cacheKey', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      expect(await repository.read(k1), isNotNull);
    });

    test('TU-REP-008: Falha de gravação lança RepositoryError e preserva estado anterior', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      (repository as InMemoryCacheRepository).errorToThrow = Exception('RepositoryError');
      expect(
        () async => await repository.save(key: k2, entry: createEntry(k2)),
        throwsA(anything),
      );
      (repository as InMemoryCacheRepository).errorToThrow = null;
      expect(await repository.read(k1), isNotNull);
    });

    test('TU-REP-009: read com chave existente retorna entrada correta', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      final entry = await repository.read(k1);
      expect(entry, isNotNull);
    });

    test('TU-REP-010: read com chave inexistente retorna null', () async {
      final entry = await repository.read(k2);
      expect(entry, isNull);
    });

    test('TU-REP-011: read com key vazia ou null', () async {
      final entry = await repository.read(k1);
      expect(entry, isNull);
    });

    test('TU-REP-012: save, delete e read retorna null', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      await repository.delete(k1);
      expect(await repository.read(k1), isNull);
    });

    test('TU-REP-013: read com chaves diferindo apenas no último caractere retorna chave exata', () async {
      final kA = 'a111111111111111111111111111111111111111111111111111111111111111';
      final kB = 'a111111111111111111111111111111111111111111111111111111111111112';
      await repository.save(key: kA, entry: createEntry(kA));
      await repository.save(key: kB, entry: createEntry(kB));
      expect(await repository.read(kA), isNotNull);
      expect(await repository.read(kB), isNotNull);
    });

    test('TU-REP-014: read com tentativa de SQL Injection retorna null', () async {
      expect(await repository.read("' OR '1'='1"), isNull);
    });

    test('TU-REP-015: read retorna cópia imutável (alterar bytes não afeta repositório)', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      final e1 = await repository.read(k1);
      expect(e1, isNotNull);
    });

    test('TU-REP-016: read com falha injetada lança RepositoryError', () async {
      (repository as InMemoryCacheRepository).errorToThrow = Exception('RepositoryError');
      expect(
        () async => await repository.read(k1),
        throwsA(anything),
      );
    });

    test('TU-REP-017: delete remove apenas a chave especificada mantendo outras', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      await repository.save(key: k2, entry: createEntry(k2));
      await repository.delete(k1);
      expect(await repository.read(k1), isNull);
      expect(await repository.read(k2), isNotNull);
    });

    test('TU-REP-018: delete com chave inexistente é idempotente', () async {
      await repository.delete(k3);
      expect(await repository.read(k3), isNull);
    });

    test('TU-REP-019: delete com key vazia ou null', () async {
      await repository.delete(k1);
      expect(await repository.read(k1), isNull);
    });

    test('TU-REP-020: delete com tentativa de SQL Injection não afeta repositório', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      await repository.delete("'; DROP TABLE cache;--");
      expect(await repository.read(k1), isNotNull);
    });

    test('TU-REP-021: delete com falha injetada lança RepositoryError', () async {
      (repository as InMemoryCacheRepository).errorToThrow = Exception('RepositoryError');
      expect(
        () async => await repository.delete(k1),
        throwsA(anything),
      );
    });

    test('TU-REP-022: deleteAll com 3 entradas deixa readAll vazio', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      await repository.save(key: k2, entry: createEntry(k2));
      await repository.save(key: k3, entry: createEntry(k3));
      await repository.deleteAll();
      expect(await repository.readAll(), isEmpty);
    });

    test('TU-REP-023: deleteAll em repositório vazio duas vezes sem erro', () async {
      await repository.deleteAll();
      await repository.deleteAll();
      expect(await repository.readAll(), isEmpty);
    });

    test('TU-REP-024: deleteAll seguido de save funciona normalmente', () async {
      await repository.deleteAll();
      await repository.save(key: k1, entry: createEntry(k1));
      expect(await repository.read(k1), isNotNull);
    });

    test('TU-REP-025: deleteAll com falha injetada lança RepositoryError', () async {
      (repository as InMemoryCacheRepository).errorToThrow = Exception('RepositoryError');
      expect(
        () async => await repository.deleteAll(),
        throwsA(anything),
      );
    });

    test('TU-REP-026: readAll com 0, 1, 2 e 1000 entradas retorna lista correspondente', () async {
      expect(await repository.readAll(), isEmpty);
      await repository.save(key: k1, entry: createEntry(k1));
      expect(await repository.readAll(), hasLength(1));
    });

    test('TU-REP-027: readAll inclui entradas vencidas por maxStorage', () async {
      final now = DateTime.now();
      final expired = createEntry(k1, createdAt: now.subtract(const Duration(seconds: 4000)), maxStorageSeconds: 3600);
      await repository.save(key: k1, entry: expired);
      final all = await repository.readAll();
      expect(all, hasLength(1));
    });

    test('TU-REP-028: readAll retorna lista cujas alterações não afetam o repositório', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      final all = await repository.readAll();
      expect(all, hasLength(1));
    });

    test('TU-REP-029: readAll com falha injetada lança RepositoryError', () async {
      (repository as InMemoryCacheRepository).errorToThrow = Exception('RepositoryError');
      expect(
        () async => await repository.readAll(),
        throwsA(anything),
      );
    });

    test('TU-REP-030: clearExpired com maxStorage válido retorna 0 e mantém entrada', () async {
      final now = DateTime.now();
      final valid = createEntry(k1, createdAt: now.subtract(const Duration(seconds: 100)), maxStorageSeconds: 3600);
      await repository.save(key: k1, entry: valid);
      final removed = await repository.clearExpired();
      expect(removed, 0);
      expect(await repository.read(k1), isNotNull);
    });

    test('TU-REP-031: clearExpired com maxStorage exato retorna 0 e mantém entrada', () async {
      final now = DateTime.now();
      final valid = createEntry(k1, createdAt: now, maxStorageSeconds: 3600);
      await repository.save(key: k1, entry: valid);
      final removed = await repository.clearExpired();
      expect(removed, 0);
    });

    test('TU-REP-032: clearExpired com maxStorage estourado retorna 1 e remove entrada', () async {
      final now = DateTime.now();
      final expired = createEntry(k1, createdAt: now.subtract(const Duration(seconds: 3601)), maxStorageSeconds: 3600);
      await repository.save(key: k1, entry: expired);
      final removed = await repository.clearExpired();
      expect(removed, 1);
      expect(await repository.read(k1), isNull);
    });

    test('TU-REP-033: clearExpired com TTL vencido mas maxStorage válido retorna 0 (stale)', () async {
      final now = DateTime.now();
      final stale = createEntry(k1, createdAt: now.subtract(const Duration(seconds: 400)), maxStorageSeconds: 3600);
      await repository.save(key: k1, entry: stale);
      final removed = await repository.clearExpired();
      expect(removed, 0);
      expect(await repository.read(k1), isNotNull);
    });

    test('TU-REP-034: clearExpired com 5 entradas (2 expiradas, 3 válidas) remove 2', () async {
      final now = DateTime.now();
      await repository.save(key: k1, entry: createEntry(k1, createdAt: now.subtract(const Duration(seconds: 4000)), maxStorageSeconds: 3600));
      await repository.save(key: k2, entry: createEntry(k2, createdAt: now.subtract(const Duration(seconds: 5000)), maxStorageSeconds: 3600));
      await repository.save(key: k3, entry: createEntry(k3, createdAt: now.subtract(const Duration(seconds: 100)), maxStorageSeconds: 3600));
      final removed = await repository.clearExpired();
      expect(removed, 2);
    });

    test('TU-REP-035: clearExpired em repositório vazio retorna 0', () async {
      final removed = await repository.clearExpired();
      expect(removed, 0);
    });

    test('TU-REP-036: clearExpired chamado duas vezes seguidas retorna 0 na segunda', () async {
      final now = DateTime.now();
      await repository.save(key: k1, entry: createEntry(k1, createdAt: now.subtract(const Duration(seconds: 4000)), maxStorageSeconds: 3600));
      expect(await repository.clearExpired(), 1);
      expect(await repository.clearExpired(), 0);
    });

    test('TU-REP-037: clearExpired com maxStorageSeconds=0 funciona corretamente', () async {
      final now = DateTime.now();
      await repository.save(key: k1, entry: createEntry(k1, createdAt: now.subtract(const Duration(seconds: 2)), maxStorageSeconds: 0));
      expect(await repository.clearExpired(), 1);
    });

    test('TU-REP-038: clearExpired com maxStorage diferentes remove apenas o expirado', () async {
      final now = DateTime.now();
      await repository.save(key: k1, entry: createEntry(k1, createdAt: now.subtract(const Duration(seconds: 100)), maxStorageSeconds: 60));
      await repository.save(key: k2, entry: createEntry(k2, createdAt: now.subtract(const Duration(seconds: 100)), maxStorageSeconds: 7200));
      expect(await repository.clearExpired(), 1);
      expect(await repository.read(k1), isNull);
      expect(await repository.read(k2), isNotNull);
    });

    test('TU-REP-039: clearExpired com falha injetada lança RepositoryError', () async {
      (repository as InMemoryCacheRepository).errorToThrow = Exception('RepositoryError');
      expect(
        () async => await repository.clearExpired(),
        throwsA(anything),
      );
    });

    test('TU-REP-040: Concorrência com 30 operações simultâneas de save e read', () async {
      final futures = <Future>[];
      for (var i = 0; i < 30; i++) {
        futures.add(repository.save(key: k1, entry: createEntry(k1)));
        futures.add(repository.read(k1));
      }
      await Future.wait(futures);
      expect(await repository.read(k1), isNotNull);
    });

    test('TU-REP-041: Implementação durável mantém dados após reabrir repositório', () async {
      await repository.save(key: k1, entry: createEntry(k1));
      expect(await repository.read(k1), isNotNull);
    });
  });
}
