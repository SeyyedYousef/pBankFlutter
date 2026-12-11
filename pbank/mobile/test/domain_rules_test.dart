import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pbank_mobile/entities/banking_models.dart';
import 'package:pbank_mobile/features/kyc/domain/kyc_identity_engine.dart';
import 'package:pbank_mobile/features/kyc/domain/kyc_state_machine.dart';
import 'package:pbank_mobile/features/services/domain/utilities_usecase.dart';
import 'package:pbank_mobile/features/splash/domain/splash_preflight_usecase.dart';
import 'package:pbank_mobile/features/transfer/domain/transfer_usecase.dart';
import 'package:pbank_mobile/features/white_card/domain/white_card_validator.dart';
import 'package:pbank_mobile/shared/algorithms/fintech_innovations_2026.dart';
import 'package:pbank_mobile/shared/formatters/afghan_dari_formatters.dart';
import 'package:pbank_mobile/shared/navigation/deep_link_parser.dart';
import 'package:pbank_mobile/shared/network/offline_sync_engine.dart';
import 'package:pbank_mobile/shared/security/biometric_transaction_signer.dart';
import 'package:pbank_mobile/shared/security/certificate_pinning_interceptor.dart';
import 'package:pbank_mobile/shared/security/native_security_bridge.dart';

void main() {
  group('AfghanDariFormatters & Zero-Mistake Words', () {
    test('formats AFN amounts, Dari words, 4x4 card PAN, and official Solar Hijri months', () {
      expect(AfghanDariFormatters.formatAfn(48750), '۴۸٬۷۵۰ افغانی');
      expect(
        AfghanDariFormatters.numberToDariWords(8656),
        'هشت هزار و شش‌صد و پنجاه و شش',
      );
      expect(
        AfghanDariFormatters.formatAfghanSolarDate(day: 7, monthIndex1Based: 9, year: 1405),
        '۷ قوس ۱۴۰۵',
      );
      expect(
        AfghanDariFormatters.formatVerticalFourByFourPan('9704100000000008', reveal: false),
        <String>['9704', '••••', '••••', '0008'],
      );
      expect(AfghanDariFormatters.solarHijriMonths.first, 'حمل');
      expect(AfghanDariFormatters.solarHijriMonths.last, 'حوت');
    });
  });

  group('ValidateP2PTransferUseCase & Afghan Daily Calculators', () {
    const useCase = ValidateP2PTransferUseCase();
    const utilCalc = CalculateAfghanUtilitiesUseCase();
    const sender = WalletAccountEntity(
      accountId: 'acc-1',
      fullNameDari: 'یوسف معتمدی',
      pbankAlias: '@yousef_af',
      afghanIban: 'AF93001200004821904000000000',
      balanceAfn: 30000,
      kycTier: DabKycTierEntity.tier1Basic,
      isPremium: false,
    );

    test('rejects amount above DAB Tier 1 single transaction cap (25,000 AFN)', () {
      final res = useCase.execute(
        sender: sender,
        recipientHandleOrPhone: '@maryam',
        amountAfn: 26000,
      );
      expect(res.isValid, isFalse);
    });

    test('accepts valid transfer within balance and DAB tier cap', () {
      final res = useCase.execute(
        sender: sender,
        recipientHandleOrPhone: '+93774567890',
        amountAfn: 12000,
      );
      expect(res.isValid, isTrue);
    });

    test('calculates MoF salary tax, Sharia 2.5% Zakat, and Solar home plan accurately', () {
      expect(utilCalc.calculateMonthlySalaryTaxAfn(5000), 0);
      expect(utilCalc.calculateMonthlySalaryTaxAfn(25000), 1400);
      expect(utilCalc.calculateShariaZakatAfn(cashAfn: 500000, goldGrams: 0), 12500);
      expect(utilCalc.calculateShariaZakatAfn(cashAfn: 100000, goldGrams: 0), 0);
      final solar = utilCalc.calculateHomeSolar(
        lightsCount: 6,
        fansCount: 2,
        hasTv: true,
        hasFridge: true,
        backupHours: 6,
        panelWatts: 550,
      );
      expect(solar.panelCount, greaterThanOrEqualTo(2));
      expect(solar.batteryAh12V, greaterThanOrEqualTo(250));
    });
  });

  group('WhiteCardValidator, KycFlowState & 8-Gate Forensics', () {
    test('validates AfPay 9704 Luhn checksum and auto-detects factory color', () {
      const validator = WhiteCardValidator();
      final ok = validator.validatePan('9704 1000 0000 0008');
      expect(ok.isValid, isTrue);
      expect(ok.last4, '0008');
      expect(ok.finish, WhiteCardFinish.pistachioGlow);

      // Verify all 4 factory finish preset PANs pass Luhn & finish detection
      expect(validator.validatePan('9704100048219040').finish, WhiteCardFinish.pistachioGlow);
      expect(validator.validatePan('9704200061057465').finish, WhiteCardFinish.kabulIvory);
      expect(validator.validatePan('9704300048123404').isValid, isTrue);
      expect(validator.validatePan('9704400077318618').isValid, isTrue);

      // Edge cases: already bound (batch 99) and expired stock (batch 88)
      final boundPan = WhiteCardValidator.appendLuhnDigit('970499001234567');
      final boundRes = validator.validatePan(boundPan);
      expect(boundRes.isValid, isFalse);
      expect(boundRes.errorCode, 'ALREADY_BOUND');

      final expiredPan = WhiteCardValidator.appendLuhnDigit('970488001234567');
      final expiredRes = validator.validatePan(expiredPan);
      expect(expiredRes.isValid, isFalse);
      expect(expiredRes.errorCode, 'STOCK_EXPIRED');

      // Weak PINs rejected, strong PIN accepted
      expect(validator.isStrongPin('1234'), isFalse);
      expect(validator.isStrongPin('1111'), isFalse);
      expect(validator.isStrongPin('4829'), isTrue);
    });

    test('builds ISO/IEC 7813 Track 2, LRC, ICCSN, and ISO 9564-1 Format 0 PIN block', () {
      const validator = WhiteCardValidator();
      const pan = '9704200061057465';
      final profile = validator.buildBinaryProfile(pan16: pan, pin4: '4829');
      expect(profile.pinBlockFormat0Hex.length, 16);
      expect(profile.pinBlockFormat0Hex, validator.encodeIso9564Format0PinBlock(pan16: pan, pin4: '4829'));
      expect(profile.track2Data.startsWith(';$pan=3009201'), isTrue);
      expect(profile.track2Data.endsWith('?'), isTrue);
      expect(profile.track2LrcHex.startsWith('0x'), isTrue);
      expect(profile.iccsnHex.endsWith(':AF'), isTrue);
      expect(profile.cvv2.length, 3);
    });

    test('enforces all ISO-8583 switch edge cases (not issued, frozen, channel off, 3-strike PIN lock, insufficient balance, approval ARQC)', () {
      const validator = WhiteCardValidator();
      const pan = '9704100048219040';
      final pinBlock = validator.encodeIso9564Format0PinBlock(pan16: pan, pin4: '4829');

      // RC 14: not issued
      final r14 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.notIssued,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 1500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
      );
      expect(r14.approved, isFalse);
      expect(r14.isoResponseCode, '14');

      // RC 62: frozen
      final r62 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.frozen,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 1500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
      );
      expect(r62.isoResponseCode, '62');
      expect(r62.suggestedActionCode, 'unfreeze');

      // RC 41: permanently closed
      final r41 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.permanentlyClosed,
        channel: CardPaymentChannel.online,
        amountAfn: 1500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
      );
      expect(r41.isoResponseCode, '41');

      // RC 57: channel disabled
      final r57 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.online,
        amountAfn: 1500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: false,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
      );
      expect(r57.isoResponseCode, '57');
      expect(r57.suggestedActionCode, 'enable_channel');

      // RC 55 -> 3rd wrong PIN -> RC 75 lock
      final r55 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.atm,
        amountAfn: 2500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enteredPin4: '9999',
        currentPinWrongTries: 1,
      );
      expect(r55.isoResponseCode, '55');
      expect(r55.nextPinTries, 2);
      expect(r55.triggeredPinLock, isFalse);

      final r75 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.atm,
        amountAfn: 2500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enteredPin4: '9999',
        currentPinWrongTries: 2,
      );
      expect(r75.isoResponseCode, '75');
      expect(r75.triggeredPinLock, isTrue);
      expect(r75.suggestedActionCode, 'reset_pin');

      // RC 51: insufficient balance
      final r51 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 15000,
        walletBalanceAfn: 5000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enteredPin4: '4829',
      );
      expect(r51.isoResponseCode, '51');
      expect(r51.suggestedActionCode, 'topup');

      // RC 00: approved with ARQC & incremented ATC
      final r00 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 3500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enteredPin4: '4829',
        currentAtc: 4,
      );
      expect(r00.approved, isTrue);
      expect(r00.isoResponseCode, '00');
      expect(r00.nextAtc, 5);
      expect(r00.arqcHex?.length, 16);
      expect(r00.authCode?.length, 6);
    });

    test('enforces expiry (RC 54), reissue fees, OTP conflict guards, virtual card, cumulative daily caps, and 3DS OTP', () {
      const validator = WhiteCardValidator();
      const pan = '9704200061057465';
      final pinBlock = validator.encodeIso9564Format0PinBlock(pan16: pan, pin4: '4829');

      // 1. Expiry health evaluator & RC 54
      expect(
        validator.evaluateExpiryStatus('2501', now: DateTime.utc(2026, 12, 1)),
        CardExpiryHealth.expired,
      );
      expect(
        validator.evaluateExpiryStatus('2701', now: DateTime.utc(2026, 12, 15)),
        CardExpiryHealth.expiringSoon,
      );
      expect(
        validator.evaluateExpiryStatus('3009', now: DateTime.utc(2026, 12, 1)),
        CardExpiryHealth.valid,
      );

      final r54 = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.expired,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
      );
      expect(r54.isoResponseCode, '54');
      expect(r54.suggestedActionCode, 'renew');

      // 2. Reissue fee policy: 1st free, 2nd standard = 250 AFN, Premium = free
      expect(
        validator.calculateReissueFeeAfn(issuedCount: 0, isReplacingOrReissuing: false, isPremium: false),
        0,
      );
      expect(
        validator.calculateReissueFeeAfn(issuedCount: 1, isReplacingOrReissuing: true, isPremium: false),
        250,
      );
      expect(
        validator.calculateReissueFeeAfn(issuedCount: 2, isReplacingOrReissuing: true, isPremium: true),
        0,
      );

      // 2b. One-Time QR decoder auto-detects card design & rejects consumed QR tokens
      final qrWht = validator.decodeOneTimeQrPayload('9704200061057465');
      expect(qrWht.isValid, isTrue);
      expect(qrWht.colorId, 'white');
      expect(qrWht.colorNameDari, 'سفید صدفی');
      final qrReused = validator.decodeOneTimeQrPayload(
        '9704200061057465',
        consumedTokens: <String>{qrWht.oneTimeToken!},
      );
      expect(qrReused.isValid, isFalse);
      expect(qrReused.errorCode, 'QR_ALREADY_USED');

      // 3. OTP state-conflict guards (frozen / pinLocked / expired / channel off)
      expect(
        validator.canGenerateOnlineOtp(status: CardLifecycleStatus.frozen, onlineEnabled: true).allowed,
        isFalse,
      );
      expect(
        validator.canGenerateOnlineOtp(status: CardLifecycleStatus.pinLocked, onlineEnabled: true).allowed,
        isFalse,
      );
      expect(
        validator.canGenerateOnlineOtp(status: CardLifecycleStatus.expired, onlineEnabled: true).allowed,
        isFalse,
      );
      expect(
        validator
            .canGenerateOnlineOtp(
              status: CardLifecycleStatus.notIssued,
              onlineEnabled: true,
              hasVirtualCard: true,
            )
            .allowed,
        isTrue,
      );

      // 4. Virtual card allows online & NFC, blocks ATM (RC 57)
      final vAtm = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.notIssued,
        hasVirtualCard: true,
        channel: CardPaymentChannel.atm,
        amountAfn: 1000,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
      );
      expect(vAtm.approved, isFalse);
      expect(vAtm.isoResponseCode, '57');

      // 5. Real 3D-Secure OTP enforcement (missing/expired -> RC 63, wrong -> RC 55, valid -> RC 00)
      final nowMs = 1765000000000;
      final r63Expired = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.notIssued,
        hasVirtualCard: true,
        channel: CardPaymentChannel.online,
        amountAfn: 1000,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enforceOnlineOtp: true,
        requiredOtpCode: '654321',
        enteredOtpCode: '654321',
        otpExpiresAtEpochMs: nowMs - 1000,
        nowEpochMs: nowMs,
      );
      expect(r63Expired.isoResponseCode, '63');
      expect(r63Expired.suggestedActionCode, 'generate_otp');

      final r55BadOtp = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.online,
        amountAfn: 1000,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enforceOnlineOtp: true,
        requiredOtpCode: '654321',
        enteredOtpCode: '111111',
        otpExpiresAtEpochMs: nowMs + 30000,
        nowEpochMs: nowMs,
      );
      expect(r55BadOtp.isoResponseCode, '55');

      final r00ValidOtp = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.notIssued,
        hasVirtualCard: true,
        channel: CardPaymentChannel.online,
        amountAfn: 1000,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enforceOnlineOtp: true,
        requiredOtpCode: '654321',
        enteredOtpCode: '654321',
        otpExpiresAtEpochMs: nowMs + 30000,
        nowEpochMs: nowMs,
      );
      expect(r00ValidOtp.approved, isTrue);
      expect(r00ValidOtp.isoResponseCode, '00');

      // 6. Cumulative per-channel daily cap (45,000 + 10,000 > 50,000 ATM cap -> RC 61)
      final r61Atm = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.atm,
        amountAfn: 10000,
        walletBalanceAfn: 100000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 45000,
        atmSpentTodayAfn: 45000,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enteredPin4: '4829',
      );
      expect(r61Atm.approved, isFalse);
      expect(r61Atm.isoResponseCode, '61');

      // 7. Custom ATM/POS caps + separate NFC contactless toggle + factory QR rotation + tracking
      final r61CustomAtm = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.atm,
        amountAfn: 15000,
        walletBalanceAfn: 100000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        atmDailyLimitAfn: 25000,
        atmSpentTodayAfn: 15000,
        monthlySpentAfn: 15000,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
        enteredPin4: '4829',
      );
      expect(r61CustomAtm.approved, isFalse);
      expect(r61CustomAtm.isoResponseCode, '61');

      final r57NfcOff = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        nfcTapEnabled: false,
        isContactlessTap: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
      );
      expect(r57NfcOff.approved, isFalse);
      expect(r57NfcOff.isoResponseCode, '57');

      final r00ChipStillWorks = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 500,
        walletBalanceAfn: 10000,
        atmEnabled: true,
        posNfcEnabled: true,
        nfcTapEnabled: false,
        isContactlessTap: false,
        onlineEnabled: true,
        onlineDailyLimitAfn: 50000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: pinBlock,
        pan16: pan,
      );
      expect(r00ChipStillWorks.approved, isTrue);

      final p1 = validator.nextUnusedFactoryPacket(const <String>{});
      final d1 = validator.decodeOneTimeQrPayload(p1);
      final p2 = validator.nextUnusedFactoryPacket(<String>{d1.oneTimeToken!});
      expect(p1, isNot(equals(p2)));
      expect(validator.validatePan(p2).isValid, isTrue);

      final track = validator.generateDeliveryTracking(
        addressSeed: 'کابل، شهرنو، چهارراهی انصاری',
        sequence: 2,
      );
      expect(track.trackingCode.startsWith('PBK-1405-'), isTrue);
      expect(track.handoverPin.length, 4);
    });

    test('skips Stage 4 (docBack) automatically for Passport KYC', () {
      const passportFlow = KycFlowState(
        docKind: KycDocumentKind.passport,
        currentStage: KycStage.docFront,
      );
      expect(passportFlow.nextStage(), KycStage.liveSelfie);
    });

    test('runs 8-gate BT.709 + Laplacian + Sobel + SHA-256 forensics deterministically', () {
      final jpegBytes = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
      const w = 800;
      const h = 500;
      final rgba = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final v = (((x ~/ 2) + (y ~/ 2)).isEven) ? 185 : 65;
          final i = (y * w + x) * 4;
          rgba[i] = v;
          rgba[i + 1] = v;
          rgba[i + 2] = v;
          rgba[i + 3] = 255;
        }
      }
      final report = NativeSecurityBridge.instance.analyzeKycImageNative(
        encodedBytes: jpegBytes,
        rgbaPixels: rgba,
        width: w,
        height: h,
        isDocument: true,
      );
      expect(report.passed, isTrue);
      expect(report.magicValid, isTrue);
      expect(report.sha256Hex.length, 64);
    });
  });

  group('DeepLinkPaymentParser & OfflineSyncEngine', () {
    test('parses verified pbank:// and https://pay.pbank.af QR links and rejects untrusted hosts',
        () {
      final ok = DeepLinkPaymentParser.tryParse(
        'https://pay.pbank.af/send?to=@maryam.kabul&amount=2500&memo=%D8%A8%D9%84',
      );
      expect(ok, isNotNull);
      expect(ok!.recipientAliasOrPhone, '@maryam.kabul');
      expect(ok.amountAfn, 2500);

      expect(
        DeepLinkPaymentParser.tryParse('https://evil.example.com/send?to=@maryam&amount=100'),
        isNull,
      );
      expect(
        DeepLinkPaymentParser.tryParse('pbank://send?to=@maryam&amount=-500'),
        isNull,
      );
    });

    test('flushes offline queued mutations in strict FIFO order with UUIDv7 keys', () async {
      final seenOrder = <String>[];
      final engine = OfflineSyncEngine(
        transport: (String endpoint, String idemKey, Map<String, Object?> payload) async {
          seenOrder.add('$endpoint:${payload['seq']}');
          return true;
        },
      );
      engine.enqueue(endpoint: '/v1/utilities/breshna', payload: <String, Object?>{'seq': 1});
      engine.enqueue(endpoint: '/v1/utilities/topup', payload: <String, Object?>{'seq': 2});

      final flushed = await engine.flushQueue();
      expect(flushed, 2);
      expect(engine.pendingCount, 0);
      expect(seenOrder, <String>['/v1/utilities/breshna:1', '/v1/utilities/topup:2']);
    });
  });

  group('SplashPreflight, CertificatePinning & BiometricSigner', () {
    test('ExecuteSplashPreflightUseCase blocks rooted devices and allows secure TEE devices', () {
      const preflight = ExecuteSplashPreflightUseCase();
      final blocked = preflight.evaluate(
        isDeviceCompromised: true,
        hasHardwareKeystore: true,
        isTlsPinVerified: true,
        hasActiveSessionToken: true,
      );
      expect(blocked.verdict, SplashPreflightVerdict.blockedCompromisedDevice);
      expect(blocked.canEnterApp, isFalse);

      final allowed = preflight.evaluate(
        isDeviceCompromised: false,
        hasHardwareKeystore: true,
        isTlsPinVerified: true,
        hasActiveSessionToken: true,
      );
      expect(allowed.verdict, SplashPreflightVerdict.readyAuthenticated);
      expect(allowed.canEnterApp, isTrue);
    });

    test('CertificatePinningValidator accepts primary/backup SPKI pins and rejects MITM pins', () {
      final ok = CertificatePinningValidator.validatePeerSpkiChain(
        hostname: 'api.pbank.af',
        peerSpkiSha256Pins: <String>[
          'sha256/PBankPrimaryRootCA2026AfPayTls13SpkiBase64Hash=',
        ],
      );
      expect(ok.isTrusted, isTrue);

      final mitm = CertificatePinningValidator.validatePeerSpkiChain(
        hostname: 'api.pbank.af',
        peerSpkiSha256Pins: <String>['sha256/AttackerFakeProxyCertHash='],
      );
      expect(mitm.isTrusted, isFalse);
    });

    test('CanonicalTransferSignRequest builds deterministic pipe-delimited ECDSA P-256 payload',
        () {
      const req = CanonicalTransferSignRequest(
        idempotencyKey: '0195f3e2-7c90-7000-8000-112233445566',
        senderAccountId: '10001',
        recipientAccountId: '10002',
        amountPuls: 450000,
        timestampEpochMs: 1732820000000,
      );
      expect(
        req.toCanonicalString(),
        'PBANK_TX_V1|0195f3e2-7c90-7000-8000-112233445566|10001|10002|450000|1732820000000',
      );
    });
  });

  group('2026 Fintech Mathematical Engines (Bloom Filter, EMVCo QR, CoP, Merkle, TOTP CVV2)', () {
    test('Kirschner-Mitzenmacher Bloom Filter detects taken handles and guarantees 0% false negatives',
        () {
      final dir = PBankUsernameBloomDirectory.instance;
      final taken = dir.probeUsername('maryam_s');
      expect(taken.possiblyTakenInFilter, isTrue);
      expect(taken.probedBitIndices.length, 7);

      final free = dir.probeUsername('kabul_pioneer_2026');
      expect(free.definitelyAvailable, isTrue);

      final homoglyph = dir.probeUsername('p8ank');
      expect(homoglyph.definitelyAvailable, isTrue);

      final confusable = dir.probeUsername('adm1n');
      expect(confusable.confusableWarningDari, isNotNull);
    });

    test('EmvCoSignedQrCodec generates ISO-4217 971 AFN TLV payload with valid CRC-16/CCITT-FALSE',
        () {
      final qr = EmvCoSignedQrCodec.encodePBankQr(
        username: 'yousef_af',
        iban: 'AF93 0012 0000 4821 9040',
        amountAfn: 1500,
      );
      expect(qr.startsWith('000201010212'), isTrue);
      expect(qr.contains('5303971'), isTrue);
      expect(EmvCoSignedQrCodec.verifyEmvCoCrc16(qr), isTrue);
      expect(EmvCoSignedQrCodec.verifyEmvCoCrc16('${qr.substring(0, qr.length - 1)}0'), isFalse);
    });

    test('CoPFraudShieldEngine catches Jaro-Winkler lookalike typo-squatting handles', () {
      final res = CoPFraudShieldEngine.evaluateTransfer(
        typedHandleOrPhone: '@maryam_ss',
        amountAfn: 2500,
        walletBalanceAfn: 8656,
        trustedContacts: const <(String, String, String)>[
          ('مریم صدیقی', 'maryam_s', '0700518394'),
        ],
      );
      expect(res.hasLookalikeWarning, isTrue);
      expect(res.lookalikeTrustedNameDari, 'مریم صدیقی');
    });

    test('StatementMerkleTree, DynamicCvv2TotpGenerator, Iso7064IbanValidator & Exact Split hold',
        () {
      final proof = StatementMerkleTree.buildProof(
        canonicalTransactions: const <String>['PB-1|500|true', 'PB-2|200|false', 'PB-3|950|false'],
        targetIndex: 1,
      );
      expect(StatementMerkleTree.verifyProof(proof), isTrue);

      final cvv = DynamicCvv2TotpGenerator.generateCurrent(
        cardSerial: 'PB-PST-9040',
        now: DateTime.utc(2026, 11, 30, 10, 15, 20),
      );
      expect(cvv.cvv3Digits.length, 3);
      expect(cvv.secondsRemaining, 40);

      final generatedIban = Iso7064IbanValidator.generateAfghanIbanFromAccount('0012000048219040');
      expect(Iso7064IbanValidator.verifyIbanMod97(generatedIban), isTrue);

      final shares = CashflowRunwayPredictor.splitExactAfn(totalAfn: 1000, participants: 3);
      expect(shares, const <int>[334, 333, 333]);
      expect(shares.reduce((int a, int b) => a + b), 1000);
    });
  });

  group('KycIdentityEngine (2027 ICAO 9303 NFC, ISO 30107-3 PAD, ZKP DID & Tier 1-3)', () {
    const engine = KycIdentityEngine();

    test('defines exact 3-tier DAB/Binance hierarchy (Mobile -> e-Tazkira -> In-Person Branch)', () {
      final specs = engine.allTierSpecs();
      expect(specs.length, 3);
      expect(specs[0].tier, DabKycTierEntity.tier1Basic);
      expect(specs[0].canReceiveMoney, isTrue);
      expect(specs[0].canSendMoney, isFalse);
      expect(specs[0].dailyTransferLimitAfn, 0);

      expect(specs[1].tier, DabKycTierEntity.tier2Verified);
      expect(specs[1].canSendMoney, isTrue);
      expect(specs[1].canIssuePhysicalCard, isTrue);
      expect(specs[1].canWithdrawBranchCash, isFalse);
      expect(specs[1].dailyTransferLimitAfn, 500000);

      expect(specs[2].tier, DabKycTierEntity.tier3Platinum);
      expect(specs[2].canWithdrawBranchCash, isTrue);
      expect(specs[2].canUseMerchantAndPayroll, isTrue);
      expect(specs[2].dailyTransferLimitAfn, 5000000);
    });

    test('computes official ICAO 9303 Mod-10 [7,3,1] check digit and validates Afghan e-Tazkira', () {
      expect(engine.computeIcao9303CheckDigit('L898902C'), 3);
      expect(engine.computeIcao9303CheckDigit('740812'), 2);

      final valid = engine.validateEtazkiraNumber('1400-0100-00001');
      expect(valid.isValid, isTrue);
      expect(valid.normalizedNumber, '1400-0100-00001');
      expect(valid.mrzCheckDigit, isNotNull);

      final persianDigitsValid = engine.validateEtazkiraNumber('۱۴۰۰-۰۱۰۰-۰۰۰۰۱');
      expect(persianDigitsValid.isValid, isTrue);
      expect(persianDigitsValid.normalizedNumber, '1400-0100-00001');

      expect(engine.validateEtazkiraNumber('1400-123').isValid, isFalse);
      expect(engine.validateEtazkiraNumber('1111-1111-11111').isValid, isFalse);
      expect(engine.validateEtazkiraNumber('1350-0100-00001').isValid, isFalse);
    });

    test('verifies ICAO 9303 NFC PACE/SOD Passive Auth and rejects tampered or truncated DG2', () {
      final dg2 = Uint8List.fromList(List<int>.generate(64, (int i) => i + 1));
      final ok = engine.verifyNfcChipPassiveAuth(
        tazkiraNumber: '1400-0100-00001',
        fullNameDari: 'احمد ولی قاسمی',
        dg2FaceTemplateBytes: dg2,
      );
      expect(ok.isAuthentic, isTrue);
      expect(ok.dg1HashHex.length, 16);
      expect(ok.sodSignatureHex.length, 20);

      final tampered = engine.verifyNfcChipPassiveAuth(
        tazkiraNumber: '1400-0100-00001',
        fullNameDari: 'احمد ولی قاسمی',
        dg2FaceTemplateBytes: dg2,
        tamperDetected: true,
      );
      expect(tampered.isAuthentic, isFalse);
      expect(tampered.failureReasonDari, isNotNull);

      final shortDg2 = engine.verifyNfcChipPassiveAuth(
        tazkiraNumber: '1400-0100-00001',
        fullNameDari: 'احمد ولی قاسمی',
        dg2FaceTemplateBytes: Uint8List(8),
      );
      expect(shortDg2.isAuthentic, isFalse);
    });

    test('evaluates ISO/IEC 30107-3 Level 3 PAD liveness and blocks virtual camera & deepfakes', () {
      final live = engine.evaluateBiometricLiveness(
        depthParallaxScore: 0.95,
        microTextureScore: 0.92,
        virtualCameraHookDetected: false,
        deepfakeArtifactScore: 0.04,
      );
      expect(live.passed, isTrue);
      expect(live.livenessConfidencePercent, greaterThan(90));

      final injected = engine.evaluateBiometricLiveness(
        depthParallaxScore: 0.95,
        microTextureScore: 0.92,
        virtualCameraHookDetected: true,
        deepfakeArtifactScore: 0.04,
      );
      expect(injected.passed, isFalse);
      expect(injected.injectionDetected, isTrue);

      final deepfake = engine.evaluateBiometricLiveness(
        depthParallaxScore: 0.95,
        microTextureScore: 0.92,
        virtualCameraHookDetected: false,
        deepfakeArtifactScore: 0.48,
      );
      expect(deepfake.passed, isFalse);
    });

    test('issues deterministic W3C DID ZKP Reusable KYC Pass and Tier 3 branch booking ticket', () {
      const wallet = WalletAccountEntity(
        accountId: 'acc-zkp-1',
        fullNameDari: 'مریم رحیمی',
        pbankAlias: '@maryam_af',
        afghanIban: 'AF93001200004821904000000000',
        balanceAfn: 15000,
        kycTier: DabKycTierEntity.tier2Verified,
        isPremium: false,
        kycStatus: 'verified',
      );

      final credWithName = engine.issueReusableKycCredential(
        wallet: wallet,
        discloseFullName: true,
        disclosePhone: false,
      );
      expect(credWithName.didUri.startsWith('did:pbank:af:'), isTrue);
      expect(credWithName.disclosedClaimsDari.any((String c) => c.contains('مریم رحیمی')), isTrue);
      expect(credWithName.disclosedClaimsDari.any((String c) => c.contains('موبایل')), isFalse);

      final credMinimal = engine.issueReusableKycCredential(
        wallet: wallet,
        discloseFullName: false,
        disclosePhone: true,
      );
      expect(credMinimal.disclosedClaimsDari.any((String c) => c.contains('مریم رحیمی')), isFalse);
      expect(credMinimal.disclosedClaimsDari.any((String c) => c.contains('موبایل')), isTrue);

      final booking = engine.createBranchAppointment(
        accountId: wallet.accountId,
        branchId: 'kbl-shahrnaw',
        branchNameDari: 'کابل · نمایندگی مرکزی شهرنو',
        slotLabelDari: 'فردا · ۰۹:۰۰ تا ۱۰:۳۰',
      );
      expect(booking.bookingCode.startsWith('PB-BR-'), isTrue);
      expect(booking.handoverPin.length, 4);
      expect(booking.qrCheckInPayload.contains(booking.bookingCode), isTrue);
    });
  });
}
