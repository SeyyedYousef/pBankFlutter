import 'encrypted_db_web.dart' if (dart.library.ffi) 'encrypted_db_io.dart';

export 'encrypted_db_pragmas.dart';

/// Offline-First Encrypted Local Database Engine (`sqlite3` + SQLCipher AES-256-CBC/HMAC-SHA512 on native,
/// deterministic relational store on Web preview).
class PBankLocalDatabase {
  PBankLocalDatabase._(this._store);

  final PlatformLocalDatabaseStore _store;

  /// Opens an in-memory relational store (used in fast deterministic tests & web preview).
  factory PBankLocalDatabase.openInMemory() {
    return PBankLocalDatabase._(PlatformLocalDatabaseStore.openInMemory());
  }

  /// Opens an encrypted SQLCipher database file on device storage using a StrongBox/Enclave 256-bit key.
  factory PBankLocalDatabase.openEncryptedFile({
    required String filePath,
    required String hexKey64,
  }) {
    return PBankLocalDatabase._(
      PlatformLocalDatabaseStore.openEncryptedFile(
        filePath: filePath,
        hexKey64: hexKey64,
      ),
    );
  }

  void setPreference(String key, String value) => _store.setPreference(key, value);

  String? getPreference(String key) => _store.getPreference(key);

  void enqueueOfflineMutation({
    required String idempotencyKey,
    required String endpoint,
    required Map<String, Object?> payload,
  }) =>
      _store.enqueueOfflineMutation(
        idempotencyKey: idempotencyKey,
        endpoint: endpoint,
        payload: payload,
      );

  List<Map<String, Object?>> loadPendingMutations() => _store.loadPendingMutations();

  void deleteMutation(String idempotencyKey) => _store.deleteMutation(idempotencyKey);

  void close() => _store.close();
}
