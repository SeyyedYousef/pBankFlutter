import 'package:drift/drift.dart';

/// Offline-First Encrypted Local Database Schema (Drift + SQLCipher AES-256-CBC/HMAC-SHA512).
///
/// The 256-bit SQLCipher master key is wrapped by Android StrongBox HSM / iOS Secure Enclave
/// and injected via `PRAGMA key = "x'...'"` during `beforeOpen`.
class CachedTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get direction => text()(); // INBOUND | OUTBOUND
  TextColumn get counterpartyName => text()();
  TextColumn get counterpartyHandle => text()();
  IntColumn get amountAfn => integer()();
  TextColumn get status => text()(); // PENDING_UNDO | POSTED | VOIDED
  BoolColumn get isSeenByRecipient => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class OfflineMutationQueue extends Table {
  TextColumn get idempotencyKey => text()();
  TextColumn get endpoint => text()();
  TextColumn get payloadJson => text()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{idempotencyKey};
}

class SavedBreshnaMeters extends Table {
  TextColumn get meterNumber => text()();
  TextColumn get nicknameDari => text()();
  TextColumn get province => text()();
  IntColumn get lastBillAfn => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{meterNumber};
}

/// Configures SQLCipher AES-256-CBC + HMAC-SHA512 pragmas on database open.
List<String> buildSqlCipherHardeningPragmas(String hexKey64) {
  if (hexKey64.length != 64) {
    throw ArgumentError.value(hexKey64.length, 'hexKey64', 'SQLCipher key must be 256-bit (64 hex chars)');
  }
  return <String>[
    "PRAGMA key = \"x'$hexKey64'\";",
    'PRAGMA cipher_compatibility = 4;',
    'PRAGMA cipher_page_size = 4096;',
    'PRAGMA kdf_iter = 256000;',
    'PRAGMA cipher_hmac_algorithm = HMAC_SHA512;',
    'PRAGMA cipher_kdf_algorithm = PBKDF2_HMAC_SHA512;',
    'PRAGMA journal_mode = WAL;',
    'PRAGMA foreign_keys = ON;',
  ];
}
