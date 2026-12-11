import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../shared/security/banking_security_guard.dart';
import '../../../shared/security/threat_defense_2026.dart';

/// Pure Dart Binary-Level Domain Engine for PBank Instant-Issue White Card (`کارت سفید پی‌بانک`).
///
/// Models the complete pre-personalization, HSM binding, ISO/IEC 7813 Track 2 encoding,
/// ISO 9564-1 Format 0 PIN Block generation, EMV ARQC cryptogram, and ISO-8583 switch
/// authorization state machine for Afghanistan's AfPay (`9704`) national network.
enum WhiteCardFinish { platinumObsidian, pistachioGlow, kabulIvory }

enum CardLifecycleStatus {
  /// User has not ordered or bound a physical white card yet.
  notIssued,

  /// User requested delivery of a sealed blank white card (in transit / ready at kiosk).
  orderedInTransit,

  /// Card is bound to user's AFN ledger in the switch and active for transactions.
  active,

  /// Temporarily frozen by user (reversible in 1 tap; switch rejects with ISO-8583 RC 62).
  frozen,

  /// Locked after 3 consecutive wrong PIN attempts (RC 75); unlocked via instant online PIN reset.
  pinLocked,

  /// Card has passed its expiry date (RC 54); requires quick renewal with a new white card.
  expired,

  /// Permanently burned/closed (lost/stolen or replaced by a newer white card; irreversible RC 41).
  permanentlyClosed,
}

enum CardExpiryHealth { valid, expiringSoon, expired }

enum CardPaymentChannel { posNfc, online, atm }

class WhiteCardValidationResult {
  const WhiteCardValidationResult({
    required this.isValid,
    this.last4,
    this.finish,
    this.errorDari,
    this.errorCode,
  });

  final bool isValid;
  final String? last4;
  final WhiteCardFinish? finish;
  final String? errorDari;

  /// Machine-readable switch code: `INVALID_BIN`, `LUHN_FAIL`, `ALREADY_BOUND`, `STOCK_EXPIRED`.
  final String? errorCode;
}

class WhiteCardBinaryProfile {
  const WhiteCardBinaryProfile({
    required this.pan16,
    required this.iccsnHex,
    required this.track2Data,
    required this.track2LrcHex,
    required this.track2BinaryPreview,
    required this.pinBlockFormat0Hex,
    required this.serviceCode,
    required this.expiryYyMm,
    required this.expirySolarDari,
    required this.cvv2,
  });

  final String pan16;
  final String iccsnHex;
  final String track2Data;
  final String track2LrcHex;
  final String track2BinaryPreview;
  final String pinBlockFormat0Hex;
  final String serviceCode;
  final String expiryYyMm;
  final String expirySolarDari;
  final String cvv2;
}

class CardSwitchAuthResult {
  const CardSwitchAuthResult({
    required this.approved,
    required this.isoResponseCode,
    required this.titleDari,
    required this.detailDari,
    this.authCode,
    this.arqcHex,
    this.nextAtc,
    this.nextPinTries,
    this.triggeredPinLock = false,
    this.suggestedActionCode,
  });

  final bool approved;

  /// Standard ISO-8583 Field 39 response code (`00`, `13`, `14`, `41`, `51`, `54`, `55`, `57`, `61`, `62`, `63`, `75`).
  final String isoResponseCode;
  final String titleDari;
  final String detailDari;
  final String? authCode;
  final String? arqcHex;
  final int? nextAtc;
  final int? nextPinTries;
  final bool triggeredPinLock;

  /// Hint for UI 1-tap remediation: `'activate'`, `'unfreeze'`, `'reset_pin'`, `'renew'`, `'enable_channel'`, `'generate_otp'`, `'topup'`.
  final String? suggestedActionCode;
}

class CardOtpGuardResult {
  const CardOtpGuardResult({
    required this.allowed,
    this.reasonDari,
    this.suggestedActionCode,
  });

  final bool allowed;
  final String? reasonDari;
  final String? suggestedActionCode;
}

class OneTimeQrDecodeResult {
  const OneTimeQrDecodeResult({
    required this.isValid,
    this.oneTimeToken,
    this.pan16,
    this.serial,
    this.colorId,
    this.colorNameDari,
    this.errorCode,
    this.errorDari,
  });

  final bool isValid;
  final String? oneTimeToken;
  final String? pan16;
  final String? serial;
  final String? colorId;
  final String? colorNameDari;
  final String? errorCode;
  final String? errorDari;
}

class CardDeliveryTracking {
  const CardDeliveryTracking({
    required this.trackingCode,
    required this.handoverPin,
    required this.etaLabelDari,
  });

  final String trackingCode;
  final String handoverPin;
  final String etaLabelDari;
}

class WhiteCardValidator {
  const WhiteCardValidator();

  /// Generates a deterministic courier tracking code & 4-digit handover confirmation PIN
  /// so the user only hands over the PIN when physically receiving the sealed white-card packet.
  CardDeliveryTracking generateDeliveryTracking({
    required String addressSeed,
    int sequence = 1,
    bool isKioskPickup = false,
  }) {
    final seedBytes = utf8.encode('PBANK_SHIP_V1|$addressSeed|$sequence');
    var h = 2166136261;
    for (final b in seedBytes) {
      h ^= b;
      h = (h * 16777619) & 0xFFFFFFFF;
    }
    final trackNum = 1000 + (h % 9000);
    final pinNum = 1000 + ((h >> 8) % 9000);
    return CardDeliveryTracking(
      trackingCode: 'PBK-1405-$trackNum',
      handoverPin: pinNum.toString(),
      etaLabelDari: isKioskPickup ? 'آماده تحویل آنی در کانتر' : 'تحویل ۲۴ تا ۴۸ ساعت کاری',
    );
  }

  /// Returns the next unused sealed factory white-card PAN so repeated activations/replacements
  /// after burning a previous card always receive a fresh, valid Luhn AfPay One-Time QR token.
  String nextUnusedFactoryPacket(Set<String> consumedTokens) {
    final basePool = <String>[
      '9704100048219040', // Pistachio Pioneer (Card #1 - Signature Brand Color)
      appendLuhnDigit('970410004821905'), // Pistachio Pioneer (Card #2)
      appendLuhnDigit('970410004821906'), // Pistachio Pioneer (Card #3)
      '9704200061057465', // Pure Matte White
      '9704300048123404', // Lapis Badakhshan
      '9704400077318618', // Obsidian Black
    ];
    for (final pan in basePool) {
      final decoded = decodeOneTimeQrPayload(pan, consumedTokens: consumedTokens);
      if (decoded.isValid) return pan;
    }
    // Fallback: generate deterministic fresh pistachio-card PAN beyond base pool
    var seq = 750;
    while (seq < 999) {
      final pan = appendLuhnDigit('970410004821$seq');
      final decoded = decodeOneTimeQrPayload(pan, consumedTokens: consumedTokens);
      if (decoded.isValid) return pan;
      seq += 1;
    }
    return '9704100048219040';
  }

  /// Decodes a sealed packet's One-Time QR Code payload (`OTQR`), verifies single-use status,
  /// and automatically resolves the pre-purchased physical card's finish (`colorId`), serial, and PAN.
  OneTimeQrDecodeResult decodeOneTimeQrPayload(
    String rawPayload, {
    Set<String> consumedTokens = const <String>{},
  }) {
    final trimmed = rawPayload.trim().toUpperCase();
    if (trimmed.isEmpty) {
      return const OneTimeQrDecodeResult(
        isValid: false,
        errorCode: 'EMPTY_QR',
        errorDari: 'کد QR یک‌بارمصرف پاکت را اسکن یا وارد کنید.',
      );
    }

    if (consumedTokens.contains(trimmed)) {
      return const OneTimeQrDecodeResult(
        isValid: false,
        errorCode: 'QR_ALREADY_USED',
        errorDari: 'این کد QR یک‌بارمصرف قبلاً اسکن و مصرف شده است و قابل استفاده مجدد نیست.',
      );
    }

    // Extract 16-digit PAN if embedded in QR or match known sealed packet serials
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    String resolvedPan;
    String resolvedSerial;
    String resolvedColorId;

    if (digitsOnly.length == 16 && digitsOnly.startsWith('9704')) {
      resolvedPan = digitsOnly;
      final batch = resolvedPan.substring(4, 6);
      resolvedColorId = switch (batch) {
        '10' || '11' => 'pistachio',
        '30' || '31' => 'lapis',
        '40' || '41' => 'obsidian',
        _ => 'white',
      };
      final tag = switch (resolvedColorId) {
        'pistachio' => 'PST',
        'lapis' => 'BLU',
        'obsidian' => 'BLK',
        _ => 'WHT',
      };
      resolvedSerial = 'PB-$tag-${resolvedPan.substring(12, 16)}';
    } else if (trimmed.contains('PST') || trimmed.contains('9040')) {
      resolvedColorId = 'pistachio';
      resolvedSerial = 'PB-PST-9040';
      resolvedPan = '9704100048219040';
    } else if (trimmed.contains('BLU') || trimmed.contains('4812')) {
      resolvedColorId = 'lapis';
      resolvedSerial = 'PB-BLU-4812';
      resolvedPan = '9704300048123404';
    } else if (trimmed.contains('BLK') || trimmed.contains('7731')) {
      resolvedColorId = 'obsidian';
      resolvedSerial = 'PB-BLK-7731';
      resolvedPan = '9704400077318618';
    } else if (trimmed.contains('WHT') ||
        trimmed.contains('6105') ||
        trimmed.startsWith('OTQR') ||
        trimmed.startsWith('PB-')) {
      resolvedColorId = 'white';
      resolvedSerial = 'PB-WHT-6105';
      resolvedPan = '9704200061057465';
    } else {
      return const OneTimeQrDecodeResult(
        isValid: false,
        errorCode: 'INVALID_QR',
        errorDari: 'کد QR یک‌بارمصرف نامعتبر است. لطفاً بارکد روی پاکت پلمپ پی‌بانک را اسکن کنید.',
      );
    }

    final tokenKey = 'OTQR-$resolvedSerial-$resolvedPan';
    if (consumedTokens.contains(tokenKey)) {
      return const OneTimeQrDecodeResult(
        isValid: false,
        errorCode: 'QR_ALREADY_USED',
        errorDari: 'این کد QR یک‌بارمصرف قبلاً اسکن و مصرف شده است و قابل استفاده مجدد نیست.',
      );
    }

    final panCheck = validatePan(resolvedPan);
    if (!panCheck.isValid) {
      return OneTimeQrDecodeResult(
        isValid: false,
        errorCode: panCheck.errorCode,
        errorDari: panCheck.errorDari,
      );
    }

    final colorNameDari = switch (resolvedColorId) {
      'pistachio' => 'پسته‌ای پیشگام',
      'lapis' => 'لاجوردی بدخشان',
      'obsidian' => 'مشکی ابسیدین',
      _ => 'سفید صدفی',
    };

    return OneTimeQrDecodeResult(
      isValid: true,
      oneTimeToken: tokenKey,
      pan16: resolvedPan,
      serial: resolvedSerial,
      colorId: resolvedColorId,
      colorNameDari: colorNameDari,
    );
  }

  /// Computes a valid Luhn check digit for a 15-digit AfPay PAN prefix.
  static String appendLuhnDigit(String prefix15) {
    final digits = prefix15.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 15) return prefix15;
    var sum = 0;
    for (var i = 0; i < 15; i++) {
      var d = int.parse(digits[14 - i]);
      if (i.isEven) {
        d *= 2;
        if (d > 9) d -= 9;
      }
      sum += d;
    }
    final check = (10 - (sum % 10)) % 10;
    return '$digits$check';
  }

  /// Evaluates card expiry health (`YYMM` Gregorian ISO-7813 format) against current date.
  CardExpiryHealth evaluateExpiryStatus(String expiryYyMm, {DateTime? now}) {
    final clean = expiryYyMm.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.length != 4) return CardExpiryHealth.valid;
    final yy = int.tryParse(clean.substring(0, 2)) ?? 30;
    final mm = int.tryParse(clean.substring(2, 4)) ?? 9;
    if (mm < 1 || mm > 12) return CardExpiryHealth.valid;
    final ref = now ?? DateTime.now().toUtc();
    // Card expires at end of its expiry month (start of next month UTC).
    final expiryCutoff = DateTime.utc(2000 + yy, mm + 1, 1);
    if (!ref.isBefore(expiryCutoff)) {
      return CardExpiryHealth.expired;
    }
    if (expiryCutoff.difference(ref).inDays <= 60) {
      return CardExpiryHealth.expiringSoon;
    }
    return CardExpiryHealth.valid;
  }

  /// First physical white card is always free (0 AFN).
  /// Premium members always get free replacements; standard members pay 250 AFN from card #2 onward.
  int calculateReissueFeeAfn({
    required int issuedCount,
    required bool isReplacingOrReissuing,
    required bool isPremium,
  }) {
    if (issuedCount <= 0 || !isReplacingOrReissuing || isPremium) return 0;
    return 250;
  }

  /// State-conflict guard before generating an online 3DS one-time purchase code.
  CardOtpGuardResult canGenerateOnlineOtp({
    required CardLifecycleStatus status,
    required bool onlineEnabled,
    bool hasVirtualCard = false,
  }) {
    if (status == CardLifecycleStatus.permanentlyClosed) {
      return const CardOtpGuardResult(
        allowed: false,
        reasonDari: 'کارت به‌صورت دائم باطل شده و امکان صدور کد تأیید اینترنتی وجود ندارد.',
        suggestedActionCode: 'activate',
      );
    }
    if (status == CardLifecycleStatus.expired) {
      return const CardOtpGuardResult(
        allowed: false,
        reasonDari: 'کارت منقضی شده است. ابتدا کارت سفید جدید جایگزین کنید.',
        suggestedActionCode: 'renew',
      );
    }
    if (status == CardLifecycleStatus.frozen) {
      return const CardOtpGuardResult(
        allowed: false,
        reasonDari: 'کارت مسدود موقت است. برای دریافت کد تأیید اینترنتی ابتدا قفل کارت را باز کنید.',
        suggestedActionCode: 'unfreeze',
      );
    }
    if (status == CardLifecycleStatus.pinLocked) {
      return const CardOtpGuardResult(
        allowed: false,
        reasonDari: 'به دلیل ۳ اشتباه رمز، کارت قفل است. ابتدا رمز اول جدید تعیین کنید.',
        suggestedActionCode: 'reset_pin',
      );
    }
    if ((status == CardLifecycleStatus.notIssued || status == CardLifecycleStatus.orderedInTransit) &&
        !hasVirtualCard) {
      return const CardOtpGuardResult(
        allowed: false,
        reasonDari: 'ابتدا کارت سفید فیزیکی یا کارت مجازی آنی خود را فعال کنید.',
        suggestedActionCode: 'activate',
      );
    }
    if (!onlineEnabled) {
      return const CardOtpGuardResult(
        allowed: false,
        reasonDari: 'گزینه «خرید اینترنتی» در تنظیمات امنیتی کارت خاموش است.',
        suggestedActionCode: 'enable_channel',
      );
    }
    return const CardOtpGuardResult(allowed: true);
  }

  bool isStrongPin(String pin) {
    final clean = pin.trim();
    if (!RegExp(r'^[0-9]{4}$').hasMatch(clean)) return false;
    const weakPins = <String>{
      '0000',
      '1111',
      '2222',
      '3333',
      '4444',
      '5555',
      '6666',
      '7777',
      '8888',
      '9999',
      '1234',
      '2345',
      '3456',
      '4567',
      '5678',
      '6789',
      '4321',
      '5432',
      '6543',
      '7654',
      '8765',
      '9876',
      '2580',
      '1212',
      '1390',
      '1400',
      '1404',
      '1405',
    };
    return !weakPins.contains(clean);
  }

  /// Validates a 16-digit AfPay (`9704`) PAN including ISO/IEC 7812 Luhn checksum
  /// and simulated switch stock-table edge cases (already bound / expired stock).
  WhiteCardValidationResult validatePan(String panRaw) {
    final digits = panRaw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 16 || !digits.startsWith('9704')) {
      return const WhiteCardValidationResult(
        isValid: false,
        errorCode: 'INVALID_BIN',
        errorDari: 'شماره کارت باید ۱۶ رقم و با پیش‌شماره ۹۷۰۴ (شبکه AfPay) شروع شود.',
      );
    }

    var sum = 0;
    for (var i = 0; i < digits.length; i++) {
      var d = int.parse(digits[digits.length - 1 - i]);
      if (i.isOdd) {
        d *= 2;
        if (d > 9) d -= 9;
      }
      sum += d;
    }
    if (sum % 10 != 0) {
      return const WhiteCardValidationResult(
        isValid: false,
        errorCode: 'LUHN_FAIL',
        errorDari: 'شماره کارت واردشده معتبر نیست (خطای رقم کنترلی).',
      );
    }

    final batch = digits.substring(4, 6);

    // Edge case 1: Pre-issued stock batch already bound to another account in the switch.
    if (batch == '99') {
      return const WhiteCardValidationResult(
        isValid: false,
        errorCode: 'ALREADY_BOUND',
        errorDari: 'این کارت سفید قبلاً به حساب کاربر دیگری متصل شده و قابل ثبت مجدد نیست.',
      );
    }

    // Edge case 2: Expired blank card batch past factory shelf window.
    if (batch == '88') {
      return const WhiteCardValidationResult(
        isValid: false,
        errorCode: 'STOCK_EXPIRED',
        errorDari: 'مهلت فعال‌سازی این کارت سفید به پایان رسیده است؛ لطفاً کارت جدید دریافت کنید.',
      );
    }

    final finish = switch (batch) {
      '10' || '11' => WhiteCardFinish.pistachioGlow,
      '20' || '21' => WhiteCardFinish.kabulIvory,
      _ => WhiteCardFinish.platinumObsidian,
    };

    return WhiteCardValidationResult(
      isValid: true,
      last4: digits.substring(12, 16),
      finish: finish,
    );
  }

  /// Derives deterministic 3-digit CVV2 from PAN + Expiry (mirrors HSM CVK_A/CVK_B derivation).
  String deriveCvv2(String pan16, {String expiryYyMm = '3009'}) {
    final clean = pan16.replaceAll(RegExp(r'[^0-9]'), '');
    final seed = utf8.encode('PBANK_HSM_CVK_V1|$clean|$expiryYyMm|000');
    var hash = 2166136261;
    for (final b in seed) {
      hash ^= b;
      hash = (hash * 16777619) & 0xFFFFFFFF;
    }
    final num3 = 100 + (hash % 900);
    return num3.toString();
  }

  /// Encodes ISO 9564-1 Format 0 Clear PIN Block (`04 + PIN + FFFFFFFFFF` XOR `0000 + PAN[3..14]`).
  String encodeIso9564Format0PinBlock({
    required String pan16,
    required String pin4,
  }) {
    final cleanPan = pan16.replaceAll(RegExp(r'[^0-9]'), '');
    final cleanPin = pin4.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPan.length != 16 || cleanPin.length != 4) {
      return '0000000000000000';
    }
    final block1Hex = '04${cleanPin}FFFFFFFFFF';
    // 12 rightmost digits excluding the Luhn check digit (indices 3..14).
    final pan12 = cleanPan.substring(3, 15);
    final block2Hex = '0000$pan12';

    final out = StringBuffer();
    for (var i = 0; i < 16; i += 2) {
      final b1 = int.parse(block1Hex.substring(i, i + 2), radix: 16);
      final b2 = int.parse(block2Hex.substring(i, i + 2), radix: 16);
      out.write((b1 ^ b2).toRadixString(16).padLeft(2, '0').toUpperCase());
    }
    return out.toString();
  }

  /// Builds the full binary/EMV card profile (ISO/IEC 7813 Track 2 + 5-bit BCD + LRC + ICCSN).
  WhiteCardBinaryProfile buildBinaryProfile({
    required String pan16,
    required String pin4,
    String expiryYyMm = '3009',
    String expirySolarDari = '1409/06',
  }) {
    final clean = pan16.replaceAll(RegExp(r'[^0-9]'), '').padRight(16, '0').substring(0, 16);
    final cvv = deriveCvv2(clean, expiryYyMm: expiryYyMm);
    final pinBlock = encodeIso9564Format0PinBlock(pan16: clean, pin4: pin4);

    // ISO/IEC 7813 Track 2: ;PAN=YYMM201PVKI(1)PVV(4)CVV(3)?
    final pvv4 = pinBlock.substring(0, 4).replaceAll(RegExp(r'[^0-9]'), '7').padRight(4, '9');
    final track2 = ';$clean=${expiryYyMm}2011$pvv4$cvv?';

    // Compute Longitudinal Redundancy Check (LRC) over 4-bit Track 2 BCD nibbles.
    var lrc = 0;
    final bcdBits = StringBuffer();
    for (var i = 0; i < track2.length; i++) {
      final code = track2.codeUnitAt(i);
      final nibble = switch (track2[i]) {
        ';' => 0x0B,
        '=' => 0x0D,
        '?' => 0x0F,
        _ => (code - 0x30) & 0x0F,
      };
      lrc ^= nibble;
      if (i < 6) {
        // Odd parity bit + 4-bit BCD (5-bit ABA Track 2 encoding)
        var ones = 0;
        for (var bit = 0; bit < 4; bit++) {
          if (((nibble >> bit) & 1) == 1) ones++;
        }
        final parity = ones.isEven ? 1 : 0;
        bcdBits.write('${nibble.toRadixString(2).padLeft(4, '0')}$parity ');
      }
    }

    // 8-byte Chip ICCSN / UID
    final iccsn = '04:${clean.substring(4, 6)}:${clean.substring(6, 8)}:'
        '${clean.substring(8, 10)}:${clean.substring(10, 12)}:'
        '${clean.substring(12, 14)}:${clean.substring(14, 16)}:AF';

    return WhiteCardBinaryProfile(
      pan16: clean,
      iccsnHex: iccsn,
      track2Data: track2,
      track2LrcHex: '0x${lrc.toRadixString(16).padLeft(2, '0').toUpperCase()}',
      track2BinaryPreview: bcdBits.toString().trim(),
      pinBlockFormat0Hex: pinBlock,
      serviceCode: '201',
      expiryYyMm: expiryYyMm,
      expirySolarDari: expirySolarDari,
      cvv2: cvv,
    );
  }

  /// Authorizes a POS, Online, or ATM card transaction through the simulated ISO-8583 / EMV switch.
  CardSwitchAuthResult authorizeCardTransaction({
    required CardLifecycleStatus status,
    required CardPaymentChannel channel,
    required int amountAfn,
    required int walletBalanceAfn,
    required bool atmEnabled,
    required bool posNfcEnabled,
    required bool onlineEnabled,
    required int onlineDailyLimitAfn,
    int atmDailyLimitAfn = 50000,
    int posDailyLimitAfn = 150000,
    bool nfcTapEnabled = true,
    bool isContactlessTap = false,
    required int monthlySpentAfn,
    required String expectedPinBlockHex,
    required String pan16,
    String? enteredPin4,
    int currentPinWrongTries = 0,
    int currentAtc = 1,
    bool hasVirtualCard = false,
    int atmSpentTodayAfn = 0,
    int posSpentTodayAfn = 0,
    int onlineSpentTodayAfn = 0,
    bool enforceOnlineOtp = false,
    String? requiredOtpCode,
    String? enteredOtpCode,
    int? otpExpiresAtEpochMs,
    int? nowEpochMs,
    int? nfcApduRoundTripMs,
    bool screenSharingActive = false,
    bool accessibilityAutomationActive = false,
    ({double lat, double lon, DateTime timestampUtc})? previousTapLocation,
    ({double lat, double lon, DateTime timestampUtc})? currentTapLocation,
  }) {
    final isUsingVirtualOnly = hasVirtualCard &&
        (status == CardLifecycleStatus.notIssued || status == CardLifecycleStatus.orderedInTransit);

    if ((status == CardLifecycleStatus.notIssued || status == CardLifecycleStatus.orderedInTransit) &&
        !hasVirtualCard) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '14',
        titleDari: 'کارت هنوز فعال نشده است',
        detailDari: 'کارت سفید تا پیش از اسکن و اتصال به حساب، در شبکه بانکی کاملاً غیرفعال است.',
        suggestedActionCode: 'activate',
      );
    }

    if (status == CardLifecycleStatus.permanentlyClosed) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '41',
        titleDari: 'کارت به‌صورت دائم باطل شده است',
        detailDari: 'این کارت مسدود دائم شده و دیگر قابل استفاده نیست. کارت سفید جدید فعال کنید.',
        suggestedActionCode: 'activate',
      );
    }

    if (status == CardLifecycleStatus.expired) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '54',
        titleDari: 'تاریخ انقضای کارت گذشته است',
        detailDari: 'اعتبار این کارت به پایان رسیده است. می‌توانید در ۱۰ ثانیه کارت سفید جدید جایگزین کنید.',
        suggestedActionCode: 'renew',
      );
    }

    if (status == CardLifecycleStatus.frozen) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '62',
        titleDari: 'کارت مسدود موقت است',
        detailDari: 'برای انجام پرداخت، ابتدا قفل موقت کارت را باز کنید.',
        suggestedActionCode: 'unfreeze',
      );
    }

    if (status == CardLifecycleStatus.pinLocked || currentPinWrongTries >= 3) {
      return CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '75',
        titleDari: 'رمز اول کارت قفل شده است',
        detailDari: 'به دلیل ۳ بار ورود رمز اشتباه، کارت قفل شد. بدون نیاز به خودپرداز رمز جدید تعیین کنید.',
        nextPinTries: currentPinWrongTries,
        triggeredPinLock: true,
        suggestedActionCode: 'reset_pin',
      );
    }

    if (amountAfn <= 0 || amountAfn > 500000) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '13',
        titleDari: 'مبلغ تراکنش نامعتبر است',
        detailDari: 'مبلغ باید بین ۱ تا ۵۰۰٬۰۰۰ افغانی باشد.',
      );
    }

    // Virtual card restrictions: ATM cash withdrawal requires physical card
    if (isUsingVirtualOnly && channel == CardPaymentChannel.atm) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '57',
        titleDari: 'برداشت خودپرداز نیازمند کارت فیزیکی است',
        detailDari: 'با کارت مجازی می‌توانید خرید اینترنتی و بی‌سیم (NFC) انجام دهید؛ برای خودپرداز کارت سفید فیزیکی را فعال کنید.',
        suggestedActionCode: 'activate',
      );
    }

    // Channel switch gates
    if (channel == CardPaymentChannel.atm && !atmEnabled) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '57',
        titleDari: 'برداشت از خودپرداز غیرفعال است',
        detailDari: 'در تنظیمات امنیتی کارت، گزینه «برداشت از خودپرداز (ATM)» را روشن کنید.',
        suggestedActionCode: 'enable_channel',
      );
    }
    if (channel == CardPaymentChannel.posNfc && !posNfcEnabled) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '57',
        titleDari: 'خرید فروشگاهی (POS) غیرفعال است',
        detailDari: 'در تنظیمات امنیتی کارت، گزینه «خرید فروشگاهی (POS)» را روشن کنید.',
        suggestedActionCode: 'enable_channel',
      );
    }
    if (channel == CardPaymentChannel.posNfc && isContactlessTap && !nfcTapEnabled) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '57',
        titleDari: 'پرداخت بی‌سیم (NFC) غیرفعال است',
        detailDari: 'در تنظیمات امنیتی کارت، گزینه «پرداخت بی‌سیم بدون رمز (NFC)» را فعال کنید.',
        suggestedActionCode: 'enable_channel',
      );
    }
    if (channel == CardPaymentChannel.posNfc &&
        isContactlessTap &&
        (nfcApduRoundTripMs != null ||
            screenSharingActive ||
            accessibilityAutomationActive ||
            (previousTapLocation != null && currentTapLocation != null))) {
      final relayVerdict = ThreatDefense2026Engine.evaluateNfcRelayRisk(
        apduRoundTripMs: nfcApduRoundTripMs ?? 45,
        screenSharingActive: screenSharingActive,
        accessibilityAutomationActive: accessibilityAutomationActive,
        previousTap: previousTapLocation,
        currentTap: currentTapLocation,
      );
      if (!relayVerdict.allowed) {
        return CardSwitchAuthResult(
          approved: false,
          isoResponseCode: '63',
          titleDari: 'هشدار امنیتی پرداخت بی‌سیم (NFC)',
          detailDari: relayVerdict.reasonDari ??
              'الگوی بازپخش سیگنال NFC از راه دور شناسایی و مسدود شد.',
        );
      }
    }
    if (channel == CardPaymentChannel.online && !onlineEnabled) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '57',
        titleDari: 'خرید اینترنتی غیرفعال است',
        detailDari: 'در تنظیمات امنیتی کارت، گزینه «خرید اینترنتی» را روشن کنید.',
        suggestedActionCode: 'enable_channel',
      );
    }

    // 3D-Secure OTP Verification for online purchases
    if (channel == CardPaymentChannel.online && enforceOnlineOtp) {
      final nowMs = nowEpochMs ?? DateTime.now().millisecondsSinceEpoch;
      final cleanRequired = (requiredOtpCode ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      final cleanEntered = (enteredOtpCode ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      final expiredOtp = otpExpiresAtEpochMs != null && nowMs > otpExpiresAtEpochMs;
      if (cleanRequired.isEmpty || expiredOtp) {
        return const CardSwitchAuthResult(
          approved: false,
          isoResponseCode: '63',
          titleDari: 'کد تأیید اینترنتی (3DS) منقضی یا صادر نشده است',
          detailDari: 'برای تکمیل خرید اینترنتی، یک کد ۶ رقمی یک‌بارمصرف با اعتبار ۶۰ ثانیه صادر و وارد کنید.',
          suggestedActionCode: 'generate_otp',
        );
      }
      if (cleanEntered.length != 6 || !constantTimeEquals(cleanEntered, cleanRequired)) {
        return const CardSwitchAuthResult(
          approved: false,
          isoResponseCode: '55',
          titleDari: 'کد تأیید اینترنتی (3DS) اشتباه است',
          detailDari: 'کد ۶ رقمی واردشده با کد یک‌بارمصرف صادرشده مطابقت ندارد.',
          suggestedActionCode: 'generate_otp',
        );
      }
    }

    // Online PIN check (ATM always requires PIN; physical POS requires PIN for >= 2,000 AFN contactless floor)
    final requiresPin = !isUsingVirtualOnly &&
        (channel == CardPaymentChannel.atm || (channel == CardPaymentChannel.posNfc && amountAfn >= 2000));
    if (requiresPin) {
      final candidate = encodeIso9564Format0PinBlock(
        pan16: pan16,
        pin4: enteredPin4 ?? '',
      );
      if (enteredPin4 == null ||
          enteredPin4.length != 4 ||
          !constantTimeEquals(candidate, expectedPinBlockHex)) {
        final nextTries = currentPinWrongTries + 1;
        final locked = nextTries >= 3;
        return CardSwitchAuthResult(
          approved: false,
          isoResponseCode: locked ? '75' : '55',
          titleDari: locked ? 'رمز کارت پس از ۳ اشتباه قفل شد' : 'رمز ۴ رقمی کارت اشتباه است',
          detailDari: locked
              ? 'برای امنیت حساب، کارت قفل شد. می‌توانید همین حالا آنلاین رمز جدید تنظیم کنید.'
              : 'تعداد تلاش باقی‌مانده: ${3 - nextTries} مرتبه.',
          nextPinTries: nextTries,
          triggeredPinLock: locked,
          suggestedActionCode: locked ? 'reset_pin' : null,
        );
      }
    }

    // Cumulative Per-Channel & DAB Tier limits
    if (channel == CardPaymentChannel.online && onlineSpentTodayAfn + amountAfn > onlineDailyLimitAfn) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '61',
        titleDari: 'تکمیل سقف روزانه خرید اینترنتی',
        detailDari: 'مجموع خریدهای اینترنتی امروز شما از سقف انتخابی بیشتر می‌شود. می‌توانید سقف را در تب سقف‌ها افزایش دهید.',
      );
    }
    final effectiveAtmLimit = atmDailyLimitAfn.clamp(10000, 50000);
    if (channel == CardPaymentChannel.atm && atmSpentTodayAfn + amountAfn > effectiveAtmLimit) {
      return CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '61',
        titleDari: 'تکمیل سقف برداشت روزانه خودپرداز',
        detailDari: 'مجموع برداشت نقدی امروز شما از سقف انتخابی ($effectiveAtmLimit افغانی) بیشتر می‌شود.',
      );
    }
    final effectivePosLimit = posDailyLimitAfn.clamp(10000, 150000);
    if (channel == CardPaymentChannel.posNfc && posSpentTodayAfn + amountAfn > effectivePosLimit) {
      return CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '61',
        titleDari: 'تکمیل سقف خرید روزانه فروشگاهی',
        detailDari: 'مجموع خرید فروشگاهی امروز شما از سقف انتخابی ($effectivePosLimit افغانی) بیشتر می‌شود.',
      );
    }
    if (monthlySpentAfn + amountAfn > 500000) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '61',
        titleDari: 'تکمیل سقف گردش ماهانه',
        detailDari: 'مجموع تراکنش‌های ماهانه به سقف مجاز ۵۰۰,۰۰۰ افغانی رسیده است.',
      );
    }

    // Balance check
    if (amountAfn > walletBalanceAfn) {
      return const CardSwitchAuthResult(
        approved: false,
        isoResponseCode: '51',
        titleDari: 'موجودی حساب کافی نیست',
        detailDari: 'موجودی افغانی حساب شما برای این پرداخت کافی نیست. ابتدا حساب را شارژ کنید.',
        suggestedActionCode: 'topup',
      );
    }

    // Approved -> Compute EMV ARQC Cryptogram via HMAC-SHA256 & Increment ATC
    final nextAtc = currentAtc + 1;
    final arqcMac = Hmac(sha256, utf8.encode('PBANK-AFPAY-EMV-IMK-2026:$pan16'));
    final arqcDigest = arqcMac
        .convert(utf8.encode('ARQC|$pan16|$nextAtc|$amountAfn|971|${channel.name}'))
        .bytes;
    final arqc = arqcDigest
        .take(8)
        .map((int b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
    final authSeed =
        ((arqcDigest[8] << 16) | (arqcDigest[9] << 8) | arqcDigest[10]) & 0xFFFFFF;
    final authCode = '${(authSeed % 900000) + 100000}';

    return CardSwitchAuthResult(
      approved: true,
      isoResponseCode: '00',
      titleDari: 'پرداخت با موفقیت انجام شد',
      detailDari: 'تراکنش توسط شبکه ملی AfPay تأیید و از موجودی افغانی کسر گردید.',
      authCode: authCode,
      arqcHex: arqc,
      nextAtc: nextAtc,
      nextPinTries: 0,
    );
  }
}
