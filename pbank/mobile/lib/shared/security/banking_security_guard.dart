import 'dart:convert';

import 'package:crypto/crypto.dart';

/// ============================================================================
/// PBANK 2026 BANKING SECURITY GUARD (PURE DART SHARED PRIMITIVES)
/// ============================================================================
/// Zero Flutter/feature dependencies (`shared/` layer compliant).
/// Implements global 2026 banking defenses:
/// 1. Constant-time byte comparison (eliminates timing side-channels on MAC/OTP/PIN)
/// 2. Unicode Bidi override & control-character injection shield (Trojan Source / CoP spoofing)
/// 3. Anti-Double-Spend Idempotency & Rapid Double-Tap Guard
/// 4. FinTRACA AML Smurfing / Structuring Velocity Monitor (100,000 AFN CTR threshold)
/// 5. Double-Entry Ledger Conservation Auditor
/// 6. RFC 9449 / FAPI 2.0 DPoP (Demonstrating Proof-of-Possession) Proof Engine

/// Constant-time string comparison (UTF-8 byte-level XOR accumulation).
bool constantTimeEquals(String a, String b) {
  final aBytes = utf8.encode(a);
  final bBytes = utf8.encode(b);
  var diff = aBytes.length ^ bBytes.length;
  final maxLen = aBytes.length > bBytes.length ? aBytes.length : bBytes.length;
  for (var i = 0; i < maxLen; i++) {
    final av = i < aBytes.length ? aBytes[i] : 0;
    final bv = i < bBytes.length ? bBytes[i] : 0;
    diff |= (av ^ bv);
  }
  return diff == 0;
}

/// Detects Unicode Bidi directional overrides (U+202A..U+202E, U+2066..U+2069, U+200E/F)
/// and dangerous ASCII/C1 control characters that spoof beneficiary names or amounts.
bool containsBidiOrControlInjection(String input) {
  for (final rune in input.runes) {
    if (rune < 0x20 && rune != 0x09 && rune != 0x0A) return true;
    if (rune == 0x7F || (rune >= 0x80 && rune <= 0x9F)) return true;
    if (rune >= 0x202A && rune <= 0x202E) return true;
    if (rune >= 0x2066 && rune <= 0x2069) return true;
    if (rune == 0x200E || rune == 0x200F) return true;
    if (rune == 0xFEFF) return true;
  }
  return false;
}

/// Strips Bidi/control characters and enforces maximum length for memos and display fields.
String sanitizeBankingText(String raw, {int maxLength = 140}) {
  final buffer = StringBuffer();
  for (final rune in raw.runes) {
    if (rune < 0x20 || rune == 0x7F || (rune >= 0x80 && rune <= 0x9F)) continue;
    if (rune >= 0x202A && rune <= 0x202E) continue;
    if (rune >= 0x2066 && rune <= 0x2069) continue;
    if (rune == 0x200E || rune == 0x200F || rune == 0xFEFF) continue;
    buffer.writeCharCode(rune);
  }
  final clean = buffer.toString().trim();
  if (clean.length <= maxLength) return clean;
  return clean.substring(0, maxLength);
}

/// Canonicalizes a PBank handle or Afghan phone number for self-transfer & deduplication checks.
String normalizeCounterpartyIdentifier(String raw) {
  final trimmed = raw.trim().toLowerCase();
  if (trimmed.isEmpty) return '';
  if (trimmed.startsWith('@')) {
    return trimmed.replaceFirst(RegExp(r'^@+'), '');
  }
  final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length >= 9) {
    if (digits.startsWith('0093') && digits.length == 13) {
      return '+93${digits.substring(4)}';
    }
    if (digits.startsWith('93') && digits.length == 11) {
      return '+$digits';
    }
    if (digits.startsWith('0') && digits.length == 10) {
      return '+93${digits.substring(1)}';
    }
    if (digits.startsWith('7') && digits.length == 9) {
      return '+93$digits';
    }
  }
  return trimmed;
}

enum IdempotencyGateStatus { allowed, inFlight, duplicateKey, duplicateRapidTap }

class IdempotencyGateDecision {
  const IdempotencyGateDecision({
    required this.status,
    this.existingTransactionId,
    this.reasonDari,
  });

  final IdempotencyGateStatus status;
  final String? existingTransactionId;
  final String? reasonDari;

  bool get isAllowed => status == IdempotencyGateStatus.allowed;
}

/// Client-side Anti-Double-Spend & Double-Tap Idempotency Guard.
/// Prevents duplicate execution when a user double-taps, retries during a network stall,
/// or replays the same idempotency key with identical or mutated parameters.
class AntiDoubleSpendIdempotencyGuard {
  AntiDoubleSpendIdempotencyGuard({
    this.rapidTapWindow = const Duration(seconds: 4),
    this.keyRetentionWindow = const Duration(hours: 24),
  });

  final Duration rapidTapWindow;
  final Duration keyRetentionWindow;

  final Set<String> _inFlightKeys = <String>{};
  final Map<String, ({String txId, String fingerprint, DateTime recordedAt})> _completedByKey =
      <String, ({String txId, String fingerprint, DateTime recordedAt})>{};
  final Map<String, DateTime> _recentFingerprints = <String, DateTime>{};

  static String computeFingerprint({
    required String action,
    required String target,
    required int amountAfn,
    String extra = '',
  }) {
    final canonical = '$action|${normalizeCounterpartyIdentifier(target)}|$amountAfn|$extra';
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  IdempotencyGateDecision tryAcquire({
    required String idempotencyKey,
    required String fingerprint,
    DateTime? now,
  }) {
    final ts = now ?? DateTime.now().toUtc();
    _evictStale(ts);

    if (_inFlightKeys.contains(idempotencyKey)) {
      return const IdempotencyGateDecision(
        status: IdempotencyGateStatus.inFlight,
        reasonDari: 'این تراکنش هم‌اکنون در حال پردازش است؛ از ارسال تکراری جلوگیری شد.',
      );
    }

    final completed = _completedByKey[idempotencyKey];
    if (completed != null) {
      return IdempotencyGateDecision(
        status: IdempotencyGateStatus.duplicateKey,
        existingTransactionId: completed.txId,
        reasonDari: 'این کلید یکتا قبلاً ثبت شده و از کسر دوباره مبلغ جلوگیری گردید.',
      );
    }

    final lastTap = _recentFingerprints[fingerprint];
    if (lastTap != null && ts.difference(lastTap) < rapidTapWindow) {
      return const IdempotencyGateDecision(
        status: IdempotencyGateStatus.duplicateRapidTap,
        reasonDari: 'تراکنش مشابه چند ثانیه پیش ثبت شده است؛ برای جلوگیری از پرداخت دوگانه متوقف شد.',
      );
    }

    _inFlightKeys.add(idempotencyKey);
    return const IdempotencyGateDecision(status: IdempotencyGateStatus.allowed);
  }

  void commit({
    required String idempotencyKey,
    required String fingerprint,
    required String transactionId,
    DateTime? now,
  }) {
    final ts = now ?? DateTime.now().toUtc();
    _inFlightKeys.remove(idempotencyKey);
    _completedByKey[idempotencyKey] = (
      txId: transactionId,
      fingerprint: fingerprint,
      recordedAt: ts,
    );
    _recentFingerprints[fingerprint] = ts;
  }

  void releaseFailed(String idempotencyKey) {
    _inFlightKeys.remove(idempotencyKey);
  }

  void _evictStale(DateTime now) {
    _completedByKey.removeWhere((_, v) => now.difference(v.recordedAt) > keyRetentionWindow);
    _recentFingerprints.removeWhere((_, v) => now.difference(v) > rapidTapWindow * 3);
  }
}

class SmurfingAssessment {
  const SmurfingAssessment({
    required this.flagged,
    required this.rollingWindowSumAfn,
    required this.recentTransferCount,
    required this.ctrThresholdAfn,
    this.alertDari,
  });

  final bool flagged;
  final int rollingWindowSumAfn;
  final int recentTransferCount;
  final int ctrThresholdAfn;
  final String? alertDari;
}

/// FinTRACA AML/CFT Structuring (Smurfing) Detector.
/// Detects multiple split transfers attempting to evade the 100,000 AFN CTR reporting threshold.
class SmurfingVelocityMonitor {
  const SmurfingVelocityMonitor._();

  static const int fintracaCtrThresholdAfn = 100000;

  static SmurfingAssessment evaluate({
    required List<({int amountAfn, DateTime timestamp})> recentOutbound,
    required int candidateAmountAfn,
    DateTime? now,
    Duration window = const Duration(hours: 24),
  }) {
    final ts = now ?? DateTime.now().toUtc();
    var sum = candidateAmountAfn;
    var count = 1;
    for (final entry in recentOutbound) {
      if (ts.difference(entry.timestamp) <= window && entry.amountAfn > 0) {
        sum += entry.amountAfn;
        count += 1;
      }
    }

    final isStructuring = count >= 3 &&
        candidateAmountAfn < fintracaCtrThresholdAfn &&
        sum >= fintracaCtrThresholdAfn;
    final isHighVelocity = count >= 8;

    if (isStructuring) {
      return SmurfingAssessment(
        flagged: true,
        rollingWindowSumAfn: sum,
        recentTransferCount: count,
        ctrThresholdAfn: fintracaCtrThresholdAfn,
        alertDari:
            'هشدار ضدپول‌شویی (FinTRACA): مجموع انتقال‌های ۲۴ ساعت گذشته از سقف ۱۰۰٬۰۰۰ افغانی عبور کرده است.',
      );
    }
    if (isHighVelocity) {
      return SmurfingAssessment(
        flagged: true,
        rollingWindowSumAfn: sum,
        recentTransferCount: count,
        ctrThresholdAfn: fintracaCtrThresholdAfn,
        alertDari:
            'هشدار سرعت تراکنش: تعداد انتقال‌های پی‌درپی در ۲۴ ساعت بیش از حد عادی است.',
      );
    }

    return SmurfingAssessment(
      flagged: false,
      rollingWindowSumAfn: sum,
      recentTransferCount: count,
      ctrThresholdAfn: fintracaCtrThresholdAfn,
    );
  }
}

/// Double-Entry Conservation Auditor ensuring local wallet projections never drift
/// from the exact sum of opening balance + posted inflows - posted outflows.
class LedgerConservationAuditor {
  const LedgerConservationAuditor._();

  static bool verifyBalanceConservation({
    required int openingBalanceAfn,
    required List<({int signedAmountAfn, bool isVoided})> ledgerEntries,
    required int reportedBalanceAfn,
  }) {
    var computed = openingBalanceAfn;
    for (final e in ledgerEntries) {
      if (e.isVoided) continue;
      computed += e.signedAmountAfn;
    }
    return computed == reportedBalanceAfn && reportedBalanceAfn >= 0;
  }
}

/// RFC 9449 / FAPI 2.0 DPoP (Demonstrating Proof-of-Possession) Token-Binding Engine.
/// Binds every API request (`htm`, `htu`, `iat`, `jti`, `ath`) to the device key so stolen
/// Bearer access tokens cannot be replayed from another device.
class FapiDpopEngine {
  const FapiDpopEngine._();

  static String _b64Url(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  static String computeAccessTokenHash(String accessToken) {
    final digest = sha256.convert(utf8.encode(accessToken)).bytes;
    return _b64Url(digest);
  }

  static String createProof({
    required String deviceKeySecret,
    required String keyId,
    required String httpMethod,
    required String httpUri,
    required String jti,
    required String accessToken,
    DateTime? now,
  }) {
    final iat = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
    final header = _b64Url(
      utf8.encode(jsonEncode(<String, Object>{
        'typ': 'dpop+jwt',
        'alg': 'HS256',
        'kid': keyId,
      })),
    );
    final payload = _b64Url(
      utf8.encode(jsonEncode(<String, Object>{
        'jti': jti,
        'htm': httpMethod.toUpperCase(),
        'htu': httpUri,
        'iat': iat,
        'ath': computeAccessTokenHash(accessToken),
      })),
    );
    final signingInput = '$header.$payload';
    final sig = Hmac(sha256, utf8.encode(deviceKeySecret))
        .convert(utf8.encode(signingInput))
        .bytes;
    return '$signingInput.${_b64Url(sig)}';
  }

  static bool verifyProof({
    required String proofJwt,
    required String deviceKeySecret,
    required String expectedMethod,
    required String expectedUri,
    required String accessToken,
    DateTime? now,
    int maxSkewSeconds = 30,
  }) {
    final parts = proofJwt.split('.');
    if (parts.length != 3) return false;
    final signingInput = '${parts[0]}.${parts[1]}';
    final expectedSig = _b64Url(
      Hmac(sha256, utf8.encode(deviceKeySecret))
          .convert(utf8.encode(signingInput))
          .bytes,
    );
    if (!constantTimeEquals(parts[2], expectedSig)) return false;

    try {
      final paddedHeader = base64Url.normalize(parts[0]);
      final headerMap = jsonDecode(utf8.decode(base64Url.decode(paddedHeader)))
          as Map<String, dynamic>;
      if (headerMap['typ'] != 'dpop+jwt') return false;

      final paddedPayload = base64Url.normalize(parts[1]);
      final payloadMap = jsonDecode(utf8.decode(base64Url.decode(paddedPayload)))
          as Map<String, dynamic>;

      if (payloadMap['htm'] != expectedMethod.toUpperCase()) return false;
      if (payloadMap['htu'] != expectedUri) return false;
      final expectedAth = computeAccessTokenHash(accessToken);
      if (!constantTimeEquals('${payloadMap['ath'] ?? ''}', expectedAth)) {
        return false;
      }

      final iat = payloadMap['iat'];
      if (iat is! int) return false;
      final nowSec =
          (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
      if ((nowSec - iat).abs() > maxSkewSeconds) return false;

      return true;
    } catch (_) {
      return false;
    }
  }
}
