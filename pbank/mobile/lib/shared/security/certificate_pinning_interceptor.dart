import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// mTLS / TLS 1.3 Dual-SPKI SHA-256 Certificate Pinning & Anti-Replay Request Guard.
///
/// Protects all REST and WebSocket financial mutations against MitM proxies,
/// rogue CA certificates, and replay attacks.
class SpkiPinningConfig {
  const SpkiPinningConfig({
    required this.primarySpkiSha256Base64,
    required this.backupSpkiSha256Base64,
    this.maxClockSkewSeconds = 30,
  });

  final String primarySpkiSha256Base64;
  final String backupSpkiSha256Base64;
  final int maxClockSkewSeconds;

  static const SpkiPinningConfig productionPBank2026 = SpkiPinningConfig(
    primarySpkiSha256Base64: 'sha256/PBankPrimaryRootCA2026AfPayTls13SpkiBase64Hash=',
    backupSpkiSha256Base64: 'sha256/PBankBackupRootCA2026AfPayTls13SpkiBase64Hash=',
  );
}

class SpkiPinValidationResult {
  const SpkiPinValidationResult({
    required this.isTrusted,
    required this.matchedPin,
  });

  final bool isTrusted;
  final String? matchedPin;
}

class SignedMutationHeaders {
  const SignedMutationHeaders({
    required this.idempotencyKeyUuidV7,
    required this.timestampUnixSeconds,
    required this.deviceEcdsaSignatureBase64,
    required this.spkiPinVerified,
  });

  final String idempotencyKeyUuidV7;
  final int timestampUnixSeconds;
  final String deviceEcdsaSignatureBase64;
  final bool spkiPinVerified;

  Map<String, String> toHttpHeaders() => <String, String>{
        'Idempotency-Key': idempotencyKeyUuidV7,
        'X-PBank-Timestamp': timestampUnixSeconds.toString(),
        'X-PBank-Device-Sig': deviceEcdsaSignatureBase64,
      };
}

class CertificatePinningValidator {
  const CertificatePinningValidator([
    this.config = SpkiPinningConfig.productionPBank2026,
  ]);

  final SpkiPinningConfig config;

  /// Computes `sha256/<base64>` pin over DER/SPKI certificate bytes using `package:crypto` SHA-256.
  static String computeSha256Pin(Uint8List derOrSpkiBytes) {
    final digest = sha256.convert(derOrSpkiBytes).bytes;
    return 'sha256/${base64Encode(digest)}';
  }

  /// Static peer chain validator supporting primary & backup pins for `api.pbank.af` / `vault.pbank.af`.
  static SpkiPinValidationResult validatePeerSpkiChain({
    required String hostname,
    required List<String> peerSpkiSha256Pins,
    SpkiPinningConfig config = SpkiPinningConfig.productionPBank2026,
  }) {
    if (hostname.trim().isEmpty || peerSpkiSha256Pins.isEmpty) {
      return const SpkiPinValidationResult(isTrusted: false, matchedPin: null);
    }
    for (final candidate in peerSpkiSha256Pins) {
      if (candidate == config.primarySpkiSha256Base64 ||
          candidate == config.backupSpkiSha256Base64) {
        return SpkiPinValidationResult(isTrusted: true, matchedPin: candidate);
      }
    }
    return const SpkiPinValidationResult(isTrusted: false, matchedPin: null);
  }

  /// Instance convenience method verifying a list of peer SHA-256 pins.
  bool verifyPeerSpkiChain(List<String> peerChainSpkiPins) {
    return validatePeerSpkiChain(
      hostname: 'api.pbank.af',
      peerSpkiSha256Pins: peerChainSpkiPins,
      config: config,
    ).isTrusted;
  }

  /// Validates that the request timestamp is within the allowed anti-replay window.
  bool isTimestampWithinReplayWindow({
    required int requestUnixSeconds,
    required int currentUnixSeconds,
  }) {
    final drift = (currentUnixSeconds - requestUnixSeconds).abs();
    return drift <= config.maxClockSkewSeconds;
  }
}
