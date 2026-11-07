class CacheEntryTable {
  static String tableModel = '''
          CREATE TABLE $tableName (
            cache_key TEXT PRIMARY KEY,
            cipher_text BLOB NOT NULL,
            encrypt_nonce BLOB,
            auth_tag BLOB,
            key_alias TEXT,
            created_at INTEGER NOT NULL,
            ttl_seconds INTEGER NOT NULL,
            max_storage_seconds INTEGER NOT NULL,
            schema_version INTEGER NOT NULL
          )
        ''';

  static String tableName = "cache_entries";
}
