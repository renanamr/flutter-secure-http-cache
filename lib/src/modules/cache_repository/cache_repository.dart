import 'package:flutter_secure_http_cache/src/modules/cache_repository/utils/cache_entry_table.dart';

import 'models/cache_entry.dart';
import '../integrity_and_expiration_validator/integrity_and_expiration_validator.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

abstract interface class CacheRepository {
  Future<void> save({required String key, required CacheEntry entry});
  Future<CacheEntry?> read(String key);
  Future<void> delete(String key);
  Future<void> deleteAll();
  Future<List<CacheEntry>> readAll();
  Future<int> clearExpired();
}

class CacheRepositoryImpl implements CacheRepository {
  final IntegrityAndExpirationValidator integrityAndExpirationValidator;
  static Database? _database;
  final Database? _injectedDatabase;

  CacheRepositoryImpl({
    required this.integrityAndExpirationValidator,
    Database? database,
  }) : _injectedDatabase = database;

  Future<Database> get _db async {
    if (_injectedDatabase != null) return _injectedDatabase;
    if (_database != null) return _database!;
    _database = await _initDb();
    return _database!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'secure_http_cache.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(CacheEntryTable.tableModel);
      },
    );
  }

  @override
  Future<void> save({required String key, required CacheEntry entry}) async {
    final db = await _db;
    final map = entry.toJson();
    await db.insert(
      CacheEntryTable.tableName,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<CacheEntry?> read(String key) async {
    final db = await _db;
    final results = await db.query(
      CacheEntryTable.tableName,
      where: 'cache_key = ?',
      whereArgs: [key],
      limit: 1,
    );

    if (results.isEmpty) return null;
    return CacheEntry.fromJson(results.first);
  }

  @override
  Future<void> delete(String key) async {
    final db = await _db;
    await db.delete(
      CacheEntryTable.tableName,
      where: 'cache_key = ?',
      whereArgs: [key],
    );
  }

  @override
  Future<void> deleteAll() async {
    final db = await _db;
    await db.delete(CacheEntryTable.tableName);
  }

  @override
  Future<int> clearExpired() async {
    final db = await _db;
    final nowEpoch = DateTime.now().millisecondsSinceEpoch;
    return await db.rawDelete(
      'DELETE FROM ${CacheEntryTable.tableName} WHERE (created_at + (max_storage_seconds * 1000)) < ?',
      [nowEpoch],
    );
  }

  @override
  Future<List<CacheEntry>> readAll() async {
    final db = await _db;
    final results = await db.query(CacheEntryTable.tableName);
    return results.map((map) => CacheEntry.fromJson(map)).toList();
  }
}
