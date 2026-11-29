import 'package:flutter_test/flutter_test.dart';
import 'package:pbank_mobile/entities/banking_models.dart';
import 'package:pbank_mobile/features/kyc/domain/kyc_state_machine.dart';
import 'package:pbank_mobile/features/splash/domain/splash_preflight_usecase.dart';
import 'package:pbank_mobile/features/transfer/domain/transfer_usecase.dart';
import 'package:pbank_mobile/features/white_card/domain/white_card_validator.dart';
import 'package:pbank_mobile/shared/formatters/afghan_dari_formatters.dart';
import 'package:pbank_mobile/shared/navigation/deep_link_parser.dart';
import 'package:pbank_mobile/shared/network/offline_sync_engine.dart';
import 'package:pbank_mobile/shared/security/biometric_transaction_signer.dart';
import 'package:pbank_mobile/shared/security/certificate_pinning_interceptor.dart';

void main() {
  group('AfghanDariFormatters', () {
    test('formats AFN amounts with Dari digits and official Solar Hijri months', () {
      expect(AfghanDariFormatters.formatAfn(48750), '۴۸٬۷۵۰ افغانی');
      expect(
        AfghanDariFormatters.formatAfghanSolarDate(day: 7, monthIndex1Based: 9, year: 1405),
        '۷ قوس ۱۴۰۵',
      );
      expect(AfghanDariFormatters.solarHijriMonths.first, 'حمل');
      expect(AfghanDariFormatters.solarHijriMonths.last, 'حوت');
    });
  });

  group('ValidateP2PTransferUseCase', () {
    const useCase = ValidateP2PTransferUseCase();
    const sender = WalletAccountEntity(
      accountId: 'acc-1',
      fullNameDari: 'احمد فواد صافی',
      pbankAlias: '@ahmad',
      afghanIban: 'AF48PBK000010000000048291032',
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
  });

  group('WhiteCardValidator & KycFlowState', () {
    test('validates AfPay 9704 Luhn checksum and auto-detects factory color', () {
      const validator = WhiteCardValidator();
      final ok = validator.validatePan('9704 1000 0000 0009');
      expect(ok.isValid, isTrue);
      expect(ok.last4, '0009');
      expect(ok.finish, WhiteCardFinish.pistachioGlow);
    });

    test('skips Stage 4 (docBack) automatically for Passport KYC', () {
      const passportFlow = KycFlowState(
        docKind: KycDocumentKind.passport,
        currentStage: KycStage.docFront,
      );
      expect(passportFlow.nextStage(), KycStage.liveSelfie);
    });
  });

  group('DeepLinkPaymentParser & OfflineSyncEngine', () {
    test('parses verified pbank:// and https://pay.pbank.af QR links and rejects untrusted hosts', () {
      final ok = DeepLinkPaymentParser.tryParse(
        'https://pay.pbank.af/send?to=@maryam.kabul&amount=2500&memo=%D8%A8%D9%84',
      );
      expect(ok, isNotNull);
      expect(ok!.recipientAliasOrPhone, '@maryam.kabul');
      expect(ok.amountAfn, 2500);

      // Reject phishing domain and negative amounts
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

    test('CanonicalTransferSignRequest builds deterministic pipe-delimited ECDSA P-256 payload', () {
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
}
