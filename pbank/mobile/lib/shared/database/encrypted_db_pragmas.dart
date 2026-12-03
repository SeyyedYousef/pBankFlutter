/// Generates SQLCipher v4 AES-256-CBC + PBKDF2-HMAC-SHA512 (256,000 iterations) hardening pragmas.
List<String> buildSqlCipherHardeningPragmas(String hexKey64) {
  if (hexKey64.length != 64) {
    throw ArgumentError.value(
      hexKey64.length,
      'hexKey64',
      'SQLCipher key must be 256-bit (64 hex chars)',
    );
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
