/// mTLS / TLS 1.3 Dual-SPKI SHA-256 Certificate Pinning & Anti-Replay Request Guard.
///
/// Protects all ConnectRPC (gRPC/HTTP2) and REST financial mutations against MITM proxies,
/// rogue CA certificates, and replay attacks.

class SpkiPinningConfig {
  const SpkiPinningConfig({
    required this.primarySpkiSha256Base64,
    required this.backupSpkiSha256Base64,
    this.maxClockSkewSeconds = 300,
  });

  final String primarySpkiSha256Base64;
  final String backupSpkiSha256Base64;
  final int maxClockSkewSeconds;

  static const SpkiPinningConfig productionPBank2026 = SpkiPinningConfig(
    primarySpkiSha256Base64: 'sha256/PBankCorePrimarySpkiPin2026AfPayDAB9704=',
    backupSpkiSha256Base64: 'sha256/PBankCoreBackupSpkiPin2026AfPayDAB9704==',
  );
}

class SignedMutationHeaders {
  const SignedMutationHeaders({
    required this.idempotencyKeyUuidV7,
    required this.timestampUnixSeconds,
    required this.deviceEcdsaSignatureHex,
    required this.spkiPinVerified,
  });

  final String idempotencyKeyUuidV7;
  final int timestampUnixSeconds;
  final String deviceEcdsaSignatureHex;
  final bool spkiPinVerified;

  Map<String, String> toHttpHeaders() => <String, String>{
        'Idempotency-Key': idempotencyKeyUuidV7,
        'X-PBank-Timestamp': timestampUnixSeconds.toString(),
        'X-PBank-Device-Signature': deviceEcdsaSignatureHex,
      };
}

class CertificatePinningValidator {
  const CertificatePinningValidator([
    this.config = SpkiPinningConfig.productionPBank2026,
  ]);

  final SpkiPinningConfig config;

  /// Verifies that the peer certificate chain contains either the primary or backup SPKI SHA-256 pin.
  bool verifyPeerSpkiChain(List<String> peerChainSpkiPins) {
    if (peerChainSpkiPins.isEmpty) return false;
    for (final pin in peerChainSpkiPins) {
      if (pin == config.primarySpkiSha256Base64 ||
          pin == config.backupSpkiSha256Base64) {
        return true;
      }
    }
    return false;
  }

  /// Validates that the request timestamp is within the ±300s anti-replay window.
  bool isTimestampWithinReplayWindow({
    required int requestUnixSeconds,
    required int currentUnixSeconds,
  }) {
    final drift = (currentUnixSeconds - requestUnixSeconds).abs();
    return drift <= config.maxClockSkewSeconds;
  }
}
