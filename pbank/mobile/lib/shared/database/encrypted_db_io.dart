import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'encrypted_db_pragmas.dart';

/// Native `sqlite3` + SQLCipher relational database store (`Android` / `iOS` / `Desktop`).
final class PlatformLocalDatabaseStore {
  PlatformLocalDatabaseStore._(this._db);

  final Database _db;

  factory PlatformLocalDatabaseStore.openInMemory() {
    final db = sqlite3.openInMemory();
    final store = PlatformLocalDatabaseStore._(db);
    store._migrateSchema();
    return store;
  }

  factory PlatformLocalDatabaseStore.openEncryptedFile({
    required String filePath,
    required String hexKey64,
  }) {
    final pragmas = buildSqlCipherHardeningPragmas(hexKey64);
    final db = sqlite3.open(filePath);
    for (final pragma in pragmas) {
      try {
        db.execute(pragma);
      } catch (_) {
        // Plain sqlite3 desktop builds ignore SQLCipher-specific pragmas safely
      }
    }
    final store = PlatformLocalDatabaseStore._(db);
    store._migrateSchema();
    return store;
  }

  void _migrateSchema() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS cached_transactions (
        id TEXT PRIMARY KEY,
        direction TEXT NOT NULL,
        counterparty_name TEXT NOT NULL,
        counterparty_handle TEXT NOT NULL,
        amount_afn INTEGER NOT NULL,
        status TEXT NOT NULL,
        is_seen INTEGER NOT NULL DEFAULT 0,
        solar_date_label TEXT NOT NULL,
        created_at_ms INTEGER NOT NULL
      );

      CREATE TABLE IF NOT EXISTS offline_mutation_queue (
        idempotency_key TEXT PRIMARY KEY,
        endpoint TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        created_at_ms INTEGER NOT NULL
      );

      CREATE TABLE IF NOT EXISTS saved_breshna_meters (
        meter_number TEXT PRIMARY KEY,
        subscription_no TEXT NOT NULL,
        nickname_dari TEXT NOT NULL,
        province TEXT NOT NULL,
        last_bill_afn INTEGER NOT NULL DEFAULT 0,
        auto_monthly INTEGER NOT NULL DEFAULT 1
      );

      CREATE TABLE IF NOT EXISTS kv_preferences (
        pref_key TEXT PRIMARY KEY,
        pref_value TEXT NOT NULL
      );
    ''');
  }

  void setPreference(String key, String value) {
    _db.execute(
      'INSERT INTO kv_preferences (pref_key, pref_value) VALUES (?, ?) '
      'ON CONFLICT(pref_key) DO UPDATE SET pref_value = excluded.pref_value;',
      <Object?>[key, value],
    );
  }

  String? getPreference(String key) {
    final rows = _db.select(
      'SELECT pref_value FROM kv_preferences WHERE pref_key = ? LIMIT 1;',
      <Object?>[key],
    );
    if (rows.isEmpty) return null;
    return rows.first['pref_value'] as String?;
  }

  void enqueueOfflineMutation({
    required String idempotencyKey,
    required String endpoint,
    required Map<String, Object?> payload,
  }) {
    _db.execute(
      'INSERT OR REPLACE INTO offline_mutation_queue '
      '(idempotency_key, endpoint, payload_json, retry_count, created_at_ms) VALUES (?, ?, ?, 0, ?);',
      <Object?>[
        idempotencyKey,
        endpoint,
        jsonEncode(payload),
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
  }

  List<Map<String, Object?>> loadPendingMutations() {
    final rows = _db.select(
      'SELECT idempotency_key, endpoint, payload_json, retry_count '
      'FROM offline_mutation_queue ORDER BY created_at_ms ASC;',
    );
    return rows
        .map(
          (Row r) => <String, Object?>{
            'idempotency_key': r['idempotency_key'] as String,
            'endpoint': r['endpoint'] as String,
            'payload': jsonDecode(r['payload_json'] as String) as Map<String, Object?>,
            'retry_count': r['retry_count'] as int,
          },
        )
        .toList();
  }

  void deleteMutation(String idempotencyKey) {
    _db.execute(
      'DELETE FROM offline_mutation_queue WHERE idempotency_key = ?;',
      <Object?>[idempotencyKey],
    );
  }

  void close() {
    _db.close();
  }
}
