import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pbank_mobile/entities/banking_models.dart';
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
}
