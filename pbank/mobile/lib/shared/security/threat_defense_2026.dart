import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

import 'banking_security_guard.dart';

/// ============================================================================
/// PBANK 2026 DARK-WEB & MOBILE BANKING THREAT DEFENSE ENGINE
/// ============================================================================
/// Pure Dart shared module (zero Flutter/feature imports).
/// Counters real-world 2025-2026 banking threat vectors discussed across threat-intel,
/// X/Twitter, Reddit, and underground fraud ecosystems:
/// 1. NFC Relay ("GhostTap" / NGate / WindRelay) APDU latency & impossible-travel guard
/// 2. Android DTO / RAT / ATS (Accessibility, Screen-Share/MediaProjection, Overlay, ADB, Emulator)
/// 3. Active Voice-Call Vishing / Authorized Push Payment (APP) scam friction
/// 4. Pass-Through Money Mule Burst detector (>=85% rapid drain of large inflows)
/// 5. SIM-Swap / New-Device 24-hour Cooling-Off & First-Time High-Value Beneficiary Guard
/// 6. Clipboard Hijacker IBAN/Handle Swap Shield (ISO 7064 MOD-97 + digest verification)
/// 7. Carding / BIN-Attack / OTP-Bot Progressive Exponential Lockout
/// 8. Physical Coercion Duress / Panic PIN silent protection mode

enum ThreatDecisionAction {
  allow,
  stepUpBiometricWithWarning,
  hardBlock,
}

class DeviceRuntimeTelemetry {
  const DeviceRuntimeTelemetry({
    this.accessibilityAutomationActive = false,
    this.screenSharingOrCastingActive = false,
    this.overlayTapjackingDetected = false,
    this.wirelessAdbEnabled = false,
    this.isRootedOrHooked = false,
    this.isEmulatorOrVirtualCamera = false,
    this.activeVoiceCallInProgress = false,
  });

  final bool accessibilityAutomationActive;
  final bool screenSharingOrCastingActive;
  final bool overlayTapjackingDetected;
  final bool wirelessAdbEnabled;
  final bool isRootedOrHooked;
  final bool isEmulatorOrVirtualCamera;
  final bool activeVoiceCallInProgress;
}

class RuntimeThreatVerdict {
  const RuntimeThreatVerdict({
    required this.action,
    this.signals = const <String>[],
    this.warningDari,
  });

  final ThreatDecisionAction action;
  final List<String> signals;
  final String? warningDari;

  bool get isBlocked => action == ThreatDecisionAction.hardBlock;
  bool get requiresStepUp => action == ThreatDecisionAction.stepUpBiometricWithWarning;
}

class NfcRelayVerdict {
  const NfcRelayVerdict({
    required this.allowed,
    this.code,
    this.reasonDari,
    this.estimatedSpeedKmh,
  });

  final bool allowed;
  final String? code;
  final String? reasonDari;
  final double? estimatedSpeedKmh;
}

class MuleAndCoolingOffVerdict {
  const MuleAndCoolingOffVerdict({
    required this.action,
    this.flags = const <String>[],
    this.effectiveCapAfn,
    this.reasonDari,
  });

  final ThreatDecisionAction action;
  final List<String> flags;
  final int? effectiveCapAfn;
  final String? reasonDari;

  bool get isBlocked => action == ThreatDecisionAction.hardBlock;
}

class ClipboardIntegrityVerdict {
  const ClipboardIntegrityVerdict({
    required this.safe,
    required this.swapDetected,
    required this.ibanChecksumValid,
    this.warningDari,
  });

  final bool safe;
  final bool swapDetected;
  final bool ibanChecksumValid;
  final String? warningDari;
}

class DuressPinVerdict {
  const DuressPinVerdict({
    required this.authenticated,
    required this.isDuressMode,
    this.silentOutflowCapAfn,
  });

  final bool authenticated;
  final bool isDuressMode;
  final int? silentOutflowCapAfn;
}

class VelocityLockoutState {
  const VelocityLockoutState({
    required this.allowed,
    required this.failedAttempts,
    required this.retryAfterSeconds,
    this.reasonDari,
  });

  final bool allowed;
  final int failedAttempts;
  final int retryAfterSeconds;
  final String? reasonDari;
}

/// Progressive exponential lockout guard defending against dark-web BIN enumeration,
/// carding bots, CVV cracking, and automated OTP brute-force bots.
class CredentialVelocityLimiter {
  CredentialVelocityLimiter({this.backoffScheduleSeconds = const <int>[0, 0, 30, 120, 600, 3600]});

  final List<int> backoffScheduleSeconds;
  final Map<String, ({int failures, DateTime lockedUntilUtc})> _buckets =
      <String, ({int failures, DateTime lockedUntilUtc})>{};

  VelocityLockoutState checkAllowed(String bucketKey, {DateTime? nowUtc}) {
    final ts = (nowUtc ?? DateTime.now()).toUtc();
    final state = _buckets[bucketKey];
    if (state == null) {
      return const VelocityLockoutState(allowed: true, failedAttempts: 0, retryAfterSeconds: 0);
    }
    if (ts.isBefore(state.lockedUntilUtc)) {
      final remaining = state.lockedUntilUtc.difference(ts).inSeconds.clamp(1, 86400);
      return VelocityLockoutState(
        allowed: false,
        failedAttempts: state.failures,
        retryAfterSeconds: remaining,
        reasonDari:
            'تلاش‌های ناموفق پیاپی شناسایی شد؛ برای جلوگیری از حمله خودکار تا $remaining ثانیه مسدود است.',
      );
    }
    return VelocityLockoutState(
      allowed: true,
      failedAttempts: state.failures,
      retryAfterSeconds: 0,
    );
  }

  VelocityLockoutState recordFailure(String bucketKey, {DateTime? nowUtc}) {
    final ts = (nowUtc ?? DateTime.now()).toUtc();
    final current = _buckets[bucketKey];
    final nextFailures = (current?.failures ?? 0) + 1;
    final idx = (nextFailures - 1).clamp(0, backoffScheduleSeconds.length - 1);
    final delaySecs = backoffScheduleSeconds[idx];
    final lockedUntil = ts.add(Duration(seconds: delaySecs));
    _buckets[bucketKey] = (failures: nextFailures, lockedUntilUtc: lockedUntil);

    if (delaySecs > 0) {
      return VelocityLockoutState(
        allowed: false,
        failedAttempts: nextFailures,
        retryAfterSeconds: delaySecs,
        reasonDari:
            'به دلیل تلاش‌های ناموفق متوالی، دسترسی موقتاً به مدت $delaySecs ثانیه محدود شد.',
      );
    }
    return VelocityLockoutState(
      allowed: true,
      failedAttempts: nextFailures,
      retryAfterSeconds: 0,
    );
  }

  void recordSuccess(String bucketKey) {
    _buckets.remove(bucketKey);
  }
}

class ThreatDefense2026Engine {
  const ThreatDefense2026Engine._();

  /// Maximum physical contactless APDU round-trip latency (ms) before flagging NFC relay (GhostTap/NGate).
  static const int maxPhysicalNfcApduRttMs = 120;

  /// Maximum realistic geographic travel speed (km/h) between consecutive card taps.
  static const double maxPossibleTravelSpeedKmh = 900.0;

  /// 24-hour outflow cap after SIM swap or newly bound device enrollment.
  static const int simSwapCoolingOffCapAfn = 15000;

  /// First-time beneficiary cooling-off warning threshold.
  static const int newBeneficiaryCoolingOffThresholdAfn = 25000;

  /// Pass-through money mule detection parameters.
  static const int muleLargeInboundThresholdAfn = 50000;
  static const double mulePassThroughDrainRatio = 0.85;
  static const Duration muleBurstWindow = Duration(minutes: 15);

  /// Silent outflow ceiling when user authenticates under physical coercion with Duress PIN.
  static const int duressSilentOutflowCapAfn = 2000;

  /// 1. NFC Relay ("GhostTap" / NGate / WindRelay) Guard.
  static NfcRelayVerdict evaluateNfcRelayRisk({
    required int apduRoundTripMs,
    bool screenSharingActive = false,
    bool accessibilityAutomationActive = false,
    ({double lat, double lon, DateTime timestampUtc})? previousTap,
    ({double lat, double lon, DateTime timestampUtc})? currentTap,
  }) {
    if (screenSharingActive || accessibilityAutomationActive) {
      return const NfcRelayVerdict(
        allowed: false,
        code: 'NFC_REMOTE_TAKEOVER_BLOCKED',
        reasonDari:
            'پرداخت بی‌سیم (NFC) هنگام اشتراک‌گذاری صفحه یا سرویس کنترل از راه دور غیرفعال است.',
      );
    }
    if (apduRoundTripMs <= 0 || apduRoundTripMs > maxPhysicalNfcApduRttMs) {
      return const NfcRelayVerdict(
        allowed: false,
        code: 'NFC_RELAY_LATENCY_DETECTED',
        reasonDari:
            'تأخیر غیرعادی در سیگنال NFC شناسایی شد (احتمال حمله بازپخش از راه دور)؛ تراکنش مسدود گردید.',
      );
    }

    if (previousTap != null && currentTap != null) {
      final elapsedSecs =
          currentTap.timestampUtc.difference(previousTap.timestampUtc).inSeconds.abs();
      if (elapsedSecs > 0) {
        final distKm = _haversineKm(
          previousTap.lat,
          previousTap.lon,
          currentTap.lat,
          currentTap.lon,
        );
        final speedKmh = distKm / (elapsedSecs / 3600.0);
        if (distKm > 15.0 && speedKmh > maxPossibleTravelSpeedKmh) {
          return NfcRelayVerdict(
            allowed: false,
            code: 'NFC_IMPOSSIBLE_TRAVEL',
            estimatedSpeedKmh: speedKmh,
            reasonDari:
                'تفاوت مکانی غیرممکن بین دو تراکنش کارت شناسایی شد؛ برای جلوگیری از سوءاستفاده مسدود گردید.',
          );
        }
      }
    }

    return const NfcRelayVerdict(allowed: true);
  }

  /// 2. Android DTO / RAT / ATS & Active Phone-Call Vishing Guard.
  static RuntimeThreatVerdict evaluateDeviceRuntime({
    required DeviceRuntimeTelemetry telemetry,
    required int amountAfn,
    bool recipientIsNew = false,
  }) {
    final hardSignals = <String>[];
    final stepUpSignals = <String>[];

    if (telemetry.screenSharingOrCastingActive) {
      hardSignals.add('SCREEN_SHARE_ACTIVE');
    }
    if (telemetry.overlayTapjackingDetected) {
      hardSignals.add('OVERLAY_TAPJACKING');
    }
    if (telemetry.accessibilityAutomationActive) {
      hardSignals.add('ACCESSIBILITY_ATS_RISK');
    }
    if (telemetry.isRootedOrHooked) {
      hardSignals.add('ROOT_OR_FRIDA_HOOK');
    }
    if (telemetry.isEmulatorOrVirtualCamera) {
      hardSignals.add('EMULATOR_OR_VIRTUAL_CAM');
    }

    if (hardSignals.isNotEmpty) {
      return RuntimeThreatVerdict(
        action: ThreatDecisionAction.hardBlock,
        signals: hardSignals,
        warningDari:
            'به دلیل فعال بودن اشتراک‌گذاری صفحه، لایه مزاحم یا دسترسی کنترل از راه دور، انتقال پول برای محافظت از حساب متوقف شد.',
      );
    }

    if (telemetry.wirelessAdbEnabled) {
      stepUpSignals.add('WIRELESS_ADB_ENABLED');
    }
    if (telemetry.activeVoiceCallInProgress && (recipientIsNew || amountAfn >= 10000)) {
      stepUpSignals.add('ACTIVE_VOICE_CALL_VISHING_RISK');
    }

    if (stepUpSignals.isNotEmpty) {
      return RuntimeThreatVerdict(
        action: ThreatDecisionAction.stepUpBiometricWithWarning,
        signals: stepUpSignals,
        warningDari: telemetry.activeVoiceCallInProgress
            ? 'هشدار کلاهبرداری تلفنی: هم‌اکنون در تماس صوتی هستید. کارمندان پی‌بانک هرگز از شما نمی‌خواهند پول منتقل کنید یا کد تأیید بدهید.'
            : 'اشکال‌زدایی بی‌سیم روی دستگاه فعال است؛ برای ادامه تأیید بیومتریک مجدد لازم است.',
      );
    }

    return const RuntimeThreatVerdict(action: ThreatDecisionAction.allow);
  }

  /// 3. Pass-Through Money Mule Burst + SIM-Swap/New-Device 24h Cooling-Off + New-Payee Guard.
  static MuleAndCoolingOffVerdict evaluateMuleAndCoolingOff({
    required int amountAfn,
    required bool recipientIsNew,
    required DateTime nowUtc,
    DateTime? simSwapOrNewDeviceBoundAtUtc,
    int spentSinceNewDeviceAfn = 0,
    List<({int amountAfn, DateTime timestampUtc})> recentInbounds =
        const <({int amountAfn, DateTime timestampUtc})>[],
    int recentOutboundInBurstWindowAfn = 0,
  }) {
    final flags = <String>[];

    // A. SIM-Swap / New-Device 24-hour cooling-off cap (15,000 AFN)
    if (simSwapOrNewDeviceBoundAtUtc != null) {
      final elapsed = nowUtc.toUtc().difference(simSwapOrNewDeviceBoundAtUtc.toUtc());
      if (!elapsed.isNegative && elapsed < const Duration(hours: 24)) {
        final projected = spentSinceNewDeviceAfn + amountAfn;
        if (projected > simSwapCoolingOffCapAfn) {
          flags.add('SIM_SWAP_24H_COOLING_OFF_EXCEEDED');
          return MuleAndCoolingOffVerdict(
            action: ThreatDecisionAction.hardBlock,
            flags: flags,
            effectiveCapAfn: simSwapCoolingOffCapAfn,
            reasonDari:
                'به دلیل ثبت دستگاه جدید یا تغییر سیم‌کارت، سقف انتقال در ۲۴ ساعت اول ۱۵٬۰۰۰ افغانی است.',
          );
        }
      }
    }

    // B. Pass-Through Money Mule Burst detection (>=85% of >=50,000 AFN inbound drained within 15 min)
    var recentLargeInboundSum = 0;
    for (final inflow in recentInbounds) {
      final age = nowUtc.toUtc().difference(inflow.timestampUtc.toUtc());
      if (!age.isNegative && age <= muleBurstWindow && inflow.amountAfn > 0) {
        recentLargeInboundSum += inflow.amountAfn;
      }
    }
    if (recentLargeInboundSum >= muleLargeInboundThresholdAfn) {
      final totalBurstOut = recentOutboundInBurstWindowAfn + amountAfn;
      final ratio = totalBurstOut / recentLargeInboundSum;
      if (ratio >= mulePassThroughDrainRatio) {
        flags.add('PASS_THROUGH_MULE_BURST');
        return MuleAndCoolingOffVerdict(
          action: ThreatDecisionAction.hardBlock,
          flags: flags,
          reasonDari:
              'الگوی برداشت سریع بخش عمده واریزی جدید (حساب واسطه) شناسایی شد؛ انتقال جهت بررسی امنیتی متوقف گردید.',
        );
      }
    }

    // C. First-time high-value beneficiary cooling-off friction (>= 25,000 AFN)
    if (recipientIsNew && amountAfn >= newBeneficiaryCoolingOffThresholdAfn) {
      flags.add('NEW_BENEFICIARY_HIGH_VALUE_COOLING_OFF');
      return MuleAndCoolingOffVerdict(
        action: ThreatDecisionAction.stepUpBiometricWithWarning,
        flags: flags,
        reasonDari:
            'این اولین انتقال با مبلغ بالا به این گیرنده است؛ پیش از تأیید نهایی، نام و شماره حساب را با دقت بررسی کنید.',
      );
    }

    return const MuleAndCoolingOffVerdict(action: ThreatDecisionAction.allow);
  }

  /// 4. Clipboard Hijacker Shield: verifies ISO 7064 MOD-97 IBAN checksum and detects silent swap.
  static String computeClipboardDigest(String rawText) {
    final normalized = rawText.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    return sha256.convert(utf8.encode('PBANK_CLIP_V1|$normalized')).toString();
  }

  static bool isValidIbanMod97(String rawIban) {
    final clean = rawIban.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (clean.length < 15 || clean.length > 34) return false;
    if (!RegExp(r'^[A-Z]{2}[0-9]{2}[A-Z0-9]+$').hasMatch(clean)) return false;

    final rearranged = '${clean.substring(4)}${clean.substring(0, 4)}';
    var remainder = 0;
    for (var i = 0; i < rearranged.length; i++) {
      final code = rearranged.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        remainder = (remainder * 10 + (code - 48)) % 97;
      } else if (code >= 65 && code <= 90) {
        final val = code - 55; // A=10 .. Z=35
        remainder = (remainder * 100 + val) % 97;
      } else {
        return false;
      }
    }
    return remainder == 1;
  }

  static ClipboardIntegrityVerdict verifyClipboardPaste({
    required String pastedText,
    String? expectedCopyDigest,
  }) {
    final clean = pastedText.replaceAll(RegExp(r'\s+'), '');
    final hasBidi = containsBidiOrControlInjection(pastedText);
    final actualDigest = computeClipboardDigest(pastedText);
    final swapDetected = expectedCopyDigest != null &&
        expectedCopyDigest.isNotEmpty &&
        !constantTimeEquals(actualDigest, expectedCopyDigest);

    final looksLikeIban = RegExp(r'^[A-Za-z]{2}[0-9]{2}').hasMatch(clean) && clean.length >= 15;
    final ibanValid = !looksLikeIban || isValidIbanMod97(clean);

    if (swapDetected) {
      return ClipboardIntegrityVerdict(
        safe: false,
        swapDetected: true,
        ibanChecksumValid: ibanValid,
        warningDari:
            'هشدار امنیتی: مقدار جای‌گذاری‌شده با متن کپی‌شده متفاوت است (احتمال بدافزار تغییر کلیپ‌بورد).',
      );
    }
    if (hasBidi) {
      return ClipboardIntegrityVerdict(
        safe: false,
        swapDetected: false,
        ibanChecksumValid: ibanValid,
        warningDari: 'متن کلیپ‌بورد حاوی نویسه‌های کنترلی غیرمجاز است.',
      );
    }
    if (!ibanValid) {
      return const ClipboardIntegrityVerdict(
        safe: false,
        swapDetected: false,
        ibanChecksumValid: false,
        warningDari: 'شماره حساب IBAN جای‌گذاری‌شده معتبر نیست (خطای رقم کنترلی MOD-97).',
      );
    }
    return const ClipboardIntegrityVerdict(
      safe: true,
      swapDetected: false,
      ibanChecksumValid: true,
    );
  }

  /// 5. Duress / Panic PIN Evaluator (constant-time).
  /// Protects users under physical coercion by silently capping outflows without alerting the attacker.
  static DuressPinVerdict evaluateDuressPin({
    required String enteredPin,
    required String normalPinHashHex,
    required String duressPinHashHex,
  }) {
    final enteredHash = sha256.convert(utf8.encode('PBANK_PIN_V2|$enteredPin')).toString();
    if (constantTimeEquals(enteredHash, normalPinHashHex)) {
      return const DuressPinVerdict(authenticated: true, isDuressMode: false);
    }
    if (duressPinHashHex.isNotEmpty && constantTimeEquals(enteredHash, duressPinHashHex)) {
      return const DuressPinVerdict(
        authenticated: true,
        isDuressMode: true,
        silentOutflowCapAfn: duressSilentOutflowCapAfn,
      );
    }
    return const DuressPinVerdict(authenticated: false, isDuressMode: false);
  }

  static String hashPinForStorage(String pin) =>
      sha256.convert(utf8.encode('PBANK_PIN_V2|$pin')).toString();

  static double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
