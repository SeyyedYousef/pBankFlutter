import 'dart:convert';

import 'encrypted_db_pragmas.dart';

/// Web/Browser in-memory relational database store mirroring SQLCipher tables when `dart:ffi` is unavailable.
final class PlatformLocalDatabaseStore {
  PlatformLocalDatabaseStore._();

  final Map<String, String> _kvPreferences = <String, String>{};
  final Map<String, _WebQueuedMutationRow> _mutationQueue = <String, _WebQueuedMutationRow>{};

  factory PlatformLocalDatabaseStore.openInMemory() {
    return PlatformLocalDatabaseStore._();
  }

  factory PlatformLocalDatabaseStore.openEncryptedFile({
    required String filePath,
    required String hexKey64,
  }) {
    buildSqlCipherHardeningPragmas(hexKey64);
    final store = PlatformLocalDatabaseStore._();
    store._kvPreferences['__db_path__'] = filePath;
    return store;
  }

  void setPreference(String key, String value) {
    _kvPreferences[key] = value;
  }

  String? getPreference(String key) => _kvPreferences[key];

  void enqueueOfflineMutation({
    required String idempotencyKey,
    required String endpoint,
    required Map<String, Object?> payload,
  }) {
    _mutationQueue[idempotencyKey] = _WebQueuedMutationRow(
      idempotencyKey: idempotencyKey,
      endpoint: endpoint,
      payloadJson: jsonEncode(payload),
      retryCount: 0,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  List<Map<String, Object?>> loadPendingMutations() {
    final sorted = _mutationQueue.values.toList()
      ..sort((_WebQueuedMutationRow a, _WebQueuedMutationRow b) =>
          a.createdAtMs.compareTo(b.createdAtMs));
    return sorted
        .map(
          (_WebQueuedMutationRow r) => <String, Object?>{
            'idempotency_key': r.idempotencyKey,
            'endpoint': r.endpoint,
            'payload': jsonDecode(r.payloadJson) as Map<String, Object?>,
            'retry_count': r.retryCount,
          },
        )
        .toList();
  }

  void deleteMutation(String idempotencyKey) {
    _mutationQueue.remove(idempotencyKey);
  }

  void close() {
    _kvPreferences.clear();
    _mutationQueue.clear();
  }
}

final class _WebQueuedMutationRow {
  const _WebQueuedMutationRow({
    required this.idempotencyKey,
    required this.endpoint,
    required this.payloadJson,
    required this.retryCount,
    required this.createdAtMs,
  });

  final String idempotencyKey;
  final String endpoint;
  final String payloadJson;
  final int retryCount;
  final int createdAtMs;
}
