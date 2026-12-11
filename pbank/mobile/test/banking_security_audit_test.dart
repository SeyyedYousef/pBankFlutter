import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pbank_mobile/entities/banking_models.dart';
import 'package:pbank_mobile/features/home/presentation/wallet_controller.dart';
import 'package:pbank_mobile/features/transfer/domain/transfer_usecase.dart';
import 'package:pbank_mobile/features/white_card/domain/white_card_validator.dart';
import 'package:pbank_mobile/shared/algorithms/fintech_innovations_2026.dart';
import 'package:pbank_mobile/shared/network/offline_sync_engine.dart';
import 'package:pbank_mobile/shared/security/afghan_banking_compliance.dart';
import 'package:pbank_mobile/shared/security/banking_security_guard.dart';
import 'package:pbank_mobile/shared/security/store_compliance_policy.dart';
import 'package:pbank_mobile/shared/security/threat_defense_2026.dart';

void main() {
  group('2026 Core Banking Security & Anti-Double-Spend Suite', () {
    test('Blocks P2P double-spend via identical Idempotency-Key and rapid double-tap', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(pbankWalletProvider.notifier);
      ctrl.topUpAccount(amountAfn: 5000);
      expect(container.read(pbankWalletProvider).wallet.balanceAfn, 5000);

      // First transfer succeeds
      final tx1 = ctrl.submitTransferWithUndo(
        2000,
        recipientName: 'احمد ولی',
        recipientAlias: '@ahmad_qasemi',
        memoDari: 'کرایه خانه',
        idempotencyKey: '0195f1b2-7b4c-7000-8000-000000000101',
      );
      expect(tx1.isNotEmpty, isTrue);
      expect(container.read(pbankWalletProvider).wallet.balanceAfn, 3000);

      // Replay with exact same idempotency key does NOT debit again
      final txReplay = ctrl.submitTransferWithUndo(
        2000,
        recipientName: 'احمد ولی',
        recipientAlias: '@ahmad_qasemi',
        memoDari: 'کرایه خانه',
        idempotencyKey: '0195f1b2-7b4c-7000-8000-000000000101',
      );
      expect(txReplay, tx1);
      expect(container.read(pbankWalletProvider).wallet.balanceAfn, 3000);

      // Rapid double-tap with a NEW key for identical transfer is blocked inside 4s window
      final txDoubleTap = ctrl.submitTransferWithUndo(
        2000,
        recipientName: 'احمد ولی',
        recipientAlias: '@ahmad_qasemi',
        memoDari: 'کرایه خانه',
      );
      expect(txDoubleTap, isEmpty);
      expect(container.read(pbankWalletProvider).wallet.balanceAfn, 3000);
    });

    test('Blocks self-transfers, overdrafts, Bidi override spoofing, and monthly cap bypass', () {
      const validator = ValidateP2PTransferUseCase();
      const sender = WalletAccountEntity(
        accountId: 'acc-1',
        fullNameDari: 'پیشگام',
        pbankAlias: '@pioneer_af',
        afghanIban: 'AF93001200004821904000000000',
        balanceAfn: 200000,
        kycTier: DabKycTierEntity.tier1Basic,
        isPremium: false,
        phone: '0799 000 000',
        monthlySpentAfn: 90000,
      );

      // Self-transfer via handle or phone is blocked
      expect(
        validator
            .execute(sender: sender, recipientHandleOrPhone: '@pioneer_af', amountAfn: 500)
            .isValid,
        isFalse,
      );
      expect(
        validator
            .execute(sender: sender, recipientHandleOrPhone: '+93799000000', amountAfn: 500)
            .isValid,
        isFalse,
      );

      // Bidi RLO override injection in recipient or memo is blocked
      expect(
        validator
            .execute(
              sender: sender,
              recipientHandleOrPhone: '@ahmad\u202Efake',
              amountAfn: 500,
            )
            .isValid,
        isFalse,
      );
      expect(
        validator
            .execute(
              sender: sender,
              recipientHandleOrPhone: '@ahmad_qasemi',
              amountAfn: 500,
              memoDari: 'test\u202Ememo',
            )
            .isValid,
        isFalse,
      );

      // Monthly Tier 1 cap (100,000 AFN) cannot be exceeded (90,000 + 15,000 > 100,000)
      expect(
        validator
            .execute(
              sender: sender,
              recipientHandleOrPhone: '@ahmad_qasemi',
              amountAfn: 15000,
            )
            .isValid,
        isFalse,
      );
    });

    test('Eliminates Send -> Undo -> Claim reward-farming exploit and enforces 164 AFN Season 1 cap', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(pbankWalletProvider.notifier);
      ctrl.topUpAccount(amountAfn: 5000);

      final txId = ctrl.submitTransferWithUndo(
        1000,
        recipientName: 'مریم رحیمی',
        recipientAlias: '@maryam_rahimi',
      );
      expect(txId.isNotEmpty, isTrue);
      expect(
        container
            .read(pbankWalletProvider)
            .rewards
            .missions
            .firstWhere((BankingMissionEntity m) => m.id == 'first_send')
            .isCompleted,
        isTrue,
      );

      // Undo transfer must roll back p2pDone and un-complete first_send mission
      ctrl.undoTransfer(txId);
      final afterUndo = container.read(pbankWalletProvider);
      expect(afterUndo.wallet.balanceAfn, 5000);
      expect(afterUndo.rewards.p2pDone, 0);
      expect(
        afterUndo.rewards.missions
            .firstWhere((BankingMissionEntity m) => m.id == 'first_send')
            .isCompleted,
        isFalse,
      );

      // Season 1 cap (164 AFN) cannot be exceeded even with huge claim requests
      ctrl.claimRewardAmount(9999, 'تلاش دور زدن سقف پاداش');
      final afterCap = container.read(pbankWalletProvider);
      expect(afterCap.rewards.season1ClaimedAfn, 164);
      expect(afterCap.wallet.balanceAfn, 5164);

      // Further claims yield 0 AFN
      ctrl.claimRewardAmount(50, 'تلاش دوم');
      expect(container.read(pbankWalletProvider).wallet.balanceAfn, 5164);
    });

    test('Prevents double payment of Breshna electricity bill and 0-balance free Premium exploit', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(pbankWalletProvider.notifier);

      // 0-balance Premium activation & gifting MUST be rejected
      expect(ctrl.activatePremiumPlan(planId: '6m', priceAfn: 590), isFalse);
      expect(container.read(pbankWalletProvider).wallet.isPremium, isFalse);
      expect(
        ctrl.giftPremiumToContact(
          container.read(pbankWalletProvider).beneficiaries.first,
          590,
        ),
        isFalse,
      );

      // Fund wallet and test Breshna double-payment protection
      ctrl.topUpAccount(amountAfn: 5000);
      ctrl.addBreshnaMeter(nicknameDari: 'خانه کابل', meterDigits: '44890211');
      final meter = container.read(pbankWalletProvider).breshnaMeters.first;
      expect(ctrl.payBreshnaBill(meter), isTrue);
      final balAfterFirstPay = container.read(pbankWalletProvider).wallet.balanceAfn;
      expect(balAfterFirstPay, 5000 - meter.payableAfn);

      // Passing stale unpaid meter entity MUST still be blocked by authoritative state check
      expect(ctrl.payBreshnaBill(meter), isFalse);
      expect(container.read(pbankWalletProvider).wallet.balanceAfn, balAfterFirstPay);

      // Funded Premium activation succeeds and debits exact price
      expect(ctrl.activatePremiumPlan(planId: '6m', priceAfn: 590), isTrue);
      expect(container.read(pbankWalletProvider).wallet.isPremium, isTrue);
      expect(container.read(pbankWalletProvider).wallet.balanceAfn, balAfterFirstPay - 590);
    });

    test('Enforces card freeze, channel toggle, daily cap, and HMAC-SHA256 ARQC', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(pbankWalletProvider.notifier);
      ctrl.topUpAccount(amountAfn: 20000);

      // Unlinked card cannot make purchases
      expect(
        ctrl.recordCardPurchase(
          amountAfn: 500,
          merchantNameDari: 'فروشگاه',
          channelLabelDari: 'POS',
          authCode: '123456',
          channelKey: 'pos',
        ),
        isFalse,
      );

      // Activate card, then freeze -> blocked
      ctrl.updatePhysicalCardState(
        isCardLinked: true,
        cardStatus: 'active',
        cardFrozen: true,
      );
      expect(
        ctrl.recordCardPurchase(
          amountAfn: 500,
          merchantNameDari: 'فروشگاه',
          channelLabelDari: 'POS',
          authCode: '123456',
          channelKey: 'pos',
        ),
        isFalse,
      );

      // Unfreeze, disable online channel -> online blocked, POS allowed
      ctrl.updatePhysicalCardState(cardFrozen: false, cardOnlineEnabled: false);
      expect(
        ctrl.recordCardPurchase(
          amountAfn: 500,
          merchantNameDari: 'سایت',
          channelLabelDari: 'Online',
          authCode: '123456',
          channelKey: 'online',
        ),
        isFalse,
      );
      expect(
        ctrl.recordCardPurchase(
          amountAfn: 500,
          merchantNameDari: 'فروشگاه شهرنو',
          channelLabelDari: 'POS',
          authCode: '123456',
          channelKey: 'pos',
        ),
        isTrue,
      );

      // Validator rejects overflow amounts > 500,000 AFN and produces 16-hex HMAC ARQC
      const validator = WhiteCardValidator();
      final profile = validator.buildBinaryProfile(
        pan16: '9704100048219040',
        pin4: '4829',
      );
      final overflowRes = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 999999,
        walletBalanceAfn: 2000000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 100000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: profile.pinBlockFormat0Hex,
        pan16: '9704100048219040',
        enteredPin4: '4829',
      );
      expect(overflowRes.approved, isFalse);
      expect(overflowRes.isoResponseCode, '13');

      final validRes = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 1500,
        walletBalanceAfn: 20000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 100000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: profile.pinBlockFormat0Hex,
        pan16: '9704100048219040',
      );
      expect(validRes.approved, isTrue);
      expect(validRes.arqcHex?.length, 16);
    });

    test('Verifies EMVCo HMAC-SHA256 signed QR, FinTRACA smurfing, FAPI 2.0 DPoP, OfflineSync dedup, and Ledger conservation', () async {
      // 1. EMVCo QR authentic vs tampered amount (even with recomputed CRC-16)
      final qr = EmvCoSignedQrCodec.encodePBankQr(
        username: '@pioneer_af',
        iban: 'AF930012000048219040',
        amountAfn: 1500,
      );
      expect(EmvCoSignedQrCodec.verifyEmvCoSignedQr(qr), isTrue);

      // Attacker modifies amount from 1500 to 9500 and recomputes CRC-16 without knowing HMAC key
      final bodyTampered = qr.substring(0, qr.length - 4).replaceFirst('54041500', '54049500');
      final forgedQr = '$bodyTampered${EmvCoSignedQrCodec.computeCrc16Hex(bodyTampered)}';
      expect(EmvCoSignedQrCodec.verifyEmvCoCrc16(forgedQr), isTrue);
      expect(EmvCoSignedQrCodec.verifyEmvCoSignedQr(forgedQr), isFalse);

      // 2. FinTRACA CTR 100,000 AFN structuring/smurfing detection
      final now = DateTime.utc(2026, 12, 9, 12, 0);
      final smurf = SmurfingVelocityMonitor.evaluate(
        recentOutbound: <({int amountAfn, DateTime timestamp})>[
          (amountAfn: 40000, timestamp: now.subtract(const Duration(hours: 2))),
          (amountAfn: 35000, timestamp: now.subtract(const Duration(hours: 1))),
        ],
        candidateAmountAfn: 30000,
        now: now,
      );
      expect(smurf.flagged, isTrue);
      expect(smurf.rollingWindowSumAfn, 105000);

      // 3. FAPI 2.0 DPoP token binding prevents stolen bearer token replay
      const secret = 'pbank-secure-enclave-dpop-key-2026';
      const token = 'pbank_v1.eyJzdWIiOiJ1c2VyMSJ9.abcdef';
      final proof = FapiDpopEngine.createProof(
        deviceKeySecret: secret,
        keyId: 'hw-key-1',
        httpMethod: 'POST',
        httpUri: 'https://api.pbank.af/v1/transfers',
        jti: '0195f1b2-7b4c-7000-8000-000000000999',
        accessToken: token,
        now: now,
      );
      expect(
        FapiDpopEngine.verifyProof(
          proofJwt: proof,
          deviceKeySecret: secret,
          expectedMethod: 'POST',
          expectedUri: 'https://api.pbank.af/v1/transfers',
          accessToken: token,
          now: now,
        ),
        isTrue,
      );
      // Wrong URI or stolen token fails
      expect(
        FapiDpopEngine.verifyProof(
          proofJwt: proof,
          deviceKeySecret: secret,
          expectedMethod: 'POST',
          expectedUri: 'https://api.pbank.af/v1/rewards/claim',
          accessToken: token,
          now: now,
        ),
        isFalse,
      );
      // Expired skew (> 30s) fails
      expect(
        FapiDpopEngine.verifyProof(
          proofJwt: proof,
          deviceKeySecret: secret,
          expectedMethod: 'POST',
          expectedUri: 'https://api.pbank.af/v1/transfers',
          accessToken: token,
          now: now.add(const Duration(seconds: 90)),
        ),
        isFalse,
      );

      // 4. OfflineSyncEngine deduplicates already-delivered keys & preserves FIFO
      final deliveredKeys = <String>[];
      final sync = OfflineSyncEngine(
        transport: (String endpoint, String idemKey, Map<String, Object?> payload) async {
          deliveredKeys.add(idemKey);
          return true;
        },
      );
      final k1 = sync.enqueue(
        endpoint: '/v1/transfers',
        payload: const <String, Object?>{'a': 1},
        explicitIdempotencyKey: 'fixed-idem-key-1',
      );
      sync.enqueue(
        endpoint: '/v1/transfers',
        payload: const <String, Object?>{'a': 1},
        explicitIdempotencyKey: 'fixed-idem-key-1',
      );
      expect(sync.pendingCount, 1);
      expect(await sync.flushQueue(), 1);
      // Re-enqueueing an already-delivered key is silently dropped
      sync.enqueue(
        endpoint: '/v1/transfers',
        payload: const <String, Object?>{'a': 1},
        explicitIdempotencyKey: k1,
      );
      expect(sync.pendingCount, 0);
      expect(deliveredKeys.length, 1);

      // 5. Ledger Conservation Auditor
      expect(
        LedgerConservationAuditor.verifyBalanceConservation(
          openingBalanceAfn: 0,
          ledgerEntries: const <({int signedAmountAfn, bool isVoided})>[
            (signedAmountAfn: 5000, isVoided: false),
            (signedAmountAfn: -1200, isVoided: false),
            (signedAmountAfn: -800, isVoided: true),
          ],
          reportedBalanceAfn: 3800,
        ),
        isTrue,
      );
      expect(
        LedgerConservationAuditor.verifyBalanceConservation(
          openingBalanceAfn: 0,
          ledgerEntries: const <({int signedAmountAfn, bool isVoided})>[
            (signedAmountAfn: 5000, isVoided: false),
          ],
          reportedBalanceAfn: 9999,
        ),
        isFalse,
      );
    });
  });

  group('Afghanistan Banking Compliance (DAB / AIB / FinTRACA / Shariah)', () {
    test('Enforces FinTRACA 500,000 AFN LCTR, 3-working-day STR SLA, and 10-year retention', () {
      // Wednesday 2026-12-09 -> +3 working days skipping Friday = Sunday 2026-12-13
      final wed = DateTime.utc(2026, 12, 9, 10, 0);
      final deadline = AfghanBankingComplianceEngine.computeStrFilingDeadlineUtc(wed);
      expect(deadline, DateTime.utc(2026, 12, 13, 10, 0));

      // Single 520,000 AFN transfer triggers statutory 500k LCTR + 10-year retention + EDD
      final lctrVerdict = AfghanBankingComplianceEngine.evaluateTransactionCompliance(
        amountAfn: 520000,
        kycTierLevel: 3,
        counterpartyName: 'شرکت تجارتی کابل',
        nowUtc: wed,
      );
      expect(lctrVerdict.allowed, isTrue);
      expect(lctrVerdict.requiresLctr, isTrue);
      expect(lctrVerdict.dueDiligenceLevel, AfghanDueDiligenceLevel.enhancedEdd);
      expect(lctrVerdict.retentionYears, 10);
      expect(lctrVerdict.retainUntilUtc.year, 2036);

      // Split structuring below 500k LCTR triggers both LCTR and 3-day STR
      final splitStructuring = AfghanBankingComplianceEngine.evaluateTransactionCompliance(
        amountAfn: 260000,
        kycTierLevel: 3,
        counterpartyName: 'احمد ولی قاسمی',
        recent24hOutbound: <({int amountAfn, DateTime timestamp})>[
          (amountAfn: 260000, timestamp: wed.subtract(const Duration(hours: 3))),
        ],
        nowUtc: wed,
      );
      expect(splitStructuring.requiresLctr, isTrue);
      expect(splitStructuring.requiresStr, isTrue);
      expect(splitStructuring.strFilingDeadlineUtc, DateTime.utc(2026, 12, 13, 10, 0));
    });

    test('Enforces AIB/Wolfsberg fuzzy UNSC/OFAC sanctions, PEP EDD, DAB 200k SDD & 150k EMI cap', () {
      final now = DateTime.utc(2026, 12, 9, 12, 0);

      // Fuzzy UNSC/OFAC sanctions hit blocked immediately and queued for STR
      final sanctioned = AfghanBankingComplianceEngine.evaluateTransactionCompliance(
        amountAfn: 5000,
        kycTierLevel: 2,
        counterpartyName: 'Lazarus Grup Treasury',
        nowUtc: now,
      );
      expect(sanctioned.allowed, isFalse);
      expect(sanctioned.requiresStr, isTrue);
      expect(sanctioned.riskFlags.any((String f) => f.startsWith('SANCTIONS_MATCH')), isTrue);

      // PEP without EDD approval is blocked; with EDD approval is permitted
      final pepBlocked = AfghanBankingComplianceEngine.evaluateTransactionCompliance(
        amountAfn: 20000,
        kycTierLevel: 2,
        counterpartyName: 'وزیر سابق تجارت',
        eddApproved: false,
        nowUtc: now,
      );
      expect(pepBlocked.allowed, isFalse);
      expect(pepBlocked.dueDiligenceLevel, AfghanDueDiligenceLevel.enhancedEdd);

      final pepApproved = AfghanBankingComplianceEngine.evaluateTransactionCompliance(
        amountAfn: 20000,
        kycTierLevel: 2,
        counterpartyName: 'وزیر سابق تجارت',
        eddApproved: true,
        nowUtc: now,
      );
      expect(pepApproved.allowed, isTrue);

      // DAB EMI international mobile-money remittance ceiling (150,000 AFN)
      final overRemittance = AfghanBankingComplianceEngine.evaluateTransactionCompliance(
        amountAfn: 180000,
        kycTierLevel: 3,
        counterpartyName: 'فرهاد نادری',
        isInternationalRemittance: true,
        nowUtc: now,
      );
      expect(overRemittance.allowed, isFalse);
      expect(overRemittance.riskFlags, contains('DAB_EMI_REMITTANCE_CAP_EXCEEDED'));

      // DAB Tier 1 SDD ceiling (<= 200,000 AFN)
      final overSdd = AfghanBankingComplianceEngine.evaluateTransactionCompliance(
        amountAfn: 250000,
        kycTierLevel: 1,
        counterpartyName: 'مریم رحیمی',
        nowUtc: now,
      );
      expect(overSdd.allowed, isFalse);
      expect(overSdd.riskFlags, contains('DAB_SDD_CEILING_EXCEEDED'));
    });

    test('Enforces DAB National Shariah Governance Framework zero-riba validation', () {
      // Interest rate bps forbidden
      final riba = AfghanBankingComplianceEngine.auditShariahCompliance(
        contract: AfghanShariaContract.wadiah,
        principalAfn: 10000,
        interestRateBps: 500,
      );
      expect(riba.compliant, isFalse);
      expect(riba.violationCode, 'RIBA_INTEREST_FORBIDDEN');

      // Compounding penalty forbidden
      final penalty = AfghanBankingComplianceEngine.auditShariahCompliance(
        contract: AfghanShariaContract.qardHasan,
        principalAfn: 10000,
        hasCompoundingLatePenalty: true,
      );
      expect(penalty.compliant, isFalse);
      expect(penalty.violationCode, 'COMPOUNDING_PENALTY_FORBIDDEN');

      // Guaranteed return on Wadiah custody forbidden
      final wadiahReturn = AfghanBankingComplianceEngine.auditShariahCompliance(
        contract: AfghanShariaContract.wadiah,
        principalAfn: 50000,
        guaranteesFixedReturnOnCustody: true,
      );
      expect(wadiahReturn.compliant, isFalse);

      // Valid zero-riba Wakalah with flat disclosed Ujrah & zero-fee Hawalah pass
      expect(
        AfghanBankingComplianceEngine.auditShariahCompliance(
          contract: AfghanShariaContract.wakalah,
          principalAfn: 10000,
          flatServiceFeeAfn: 10,
        ).compliant,
        isTrue,
      );
      expect(
        AfghanBankingComplianceEngine.auditShariahCompliance(
          contract: AfghanShariaContract.hawalah,
          principalAfn: 25000,
        ).compliant,
        isTrue,
      );
    });
  });

  group('2026 Dark-Web & Mobile Banking Threat Defense Suite', () {
    test('Blocks NFC GhostTap/NGate relay attacks via APDU latency & impossible geographic travel', () {
      const validator = WhiteCardValidator();
      final profile = validator.buildBinaryProfile(
        pan16: '9704100048219040',
        pin4: '4829',
      );

      // Normal local contactless tap (38ms APDU RTT) succeeds
      final localTap = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 1200,
        walletBalanceAfn: 20000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 100000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: profile.pinBlockFormat0Hex,
        pan16: '9704100048219040',
        isContactlessTap: true,
        nfcApduRoundTripMs: 38,
      );
      expect(localTap.approved, isTrue);

      // GhostTap relay over internet (285ms APDU RTT) blocked with RC 63
      final relayTap = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 1200,
        walletBalanceAfn: 20000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 100000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: profile.pinBlockFormat0Hex,
        pan16: '9704100048219040',
        isContactlessTap: true,
        nfcApduRoundTripMs: 285,
      );
      expect(relayTap.approved, isFalse);
      expect(relayTap.isoResponseCode, '63');

      // Impossible travel: Kabul (34.55, 69.20) -> Dubai (25.20, 55.27) in 10 minutes
      final t1 = DateTime.utc(2026, 12, 9, 10, 0);
      final impossibleTravel = validator.authorizeCardTransaction(
        status: CardLifecycleStatus.active,
        channel: CardPaymentChannel.posNfc,
        amountAfn: 1200,
        walletBalanceAfn: 20000,
        atmEnabled: true,
        posNfcEnabled: true,
        onlineEnabled: true,
        onlineDailyLimitAfn: 100000,
        monthlySpentAfn: 0,
        expectedPinBlockHex: profile.pinBlockFormat0Hex,
        pan16: '9704100048219040',
        isContactlessTap: true,
        nfcApduRoundTripMs: 42,
        previousTapLocation: (lat: 34.5553, lon: 69.2075, timestampUtc: t1),
        currentTapLocation: (
          lat: 25.2048,
          lon: 55.2708,
          timestampUtc: t1.add(const Duration(minutes: 10)),
        ),
      );
      expect(impossibleTravel.approved, isFalse);
      expect(impossibleTravel.isoResponseCode, '63');
    });

    test('Blocks Android RAT/ATS screen-share & accessibility takeover and warns on active voice-call vishing', () {
      // Active RAT screen-share + accessibility -> hardBlock
      final rat = ThreatDefense2026Engine.evaluateDeviceRuntime(
        telemetry: const DeviceRuntimeTelemetry(
          screenSharingOrCastingActive: true,
          accessibilityAutomationActive: true,
        ),
        amountAfn: 15000,
      );
      expect(rat.isBlocked, isTrue);
      expect(rat.signals, containsAll(<String>['SCREEN_SHARE_ACTIVE', 'ACCESSIBILITY_ATS_RISK']));

      // Active voice call to new payee -> step-up biometric + Dari vishing warning
      final vishing = ThreatDefense2026Engine.evaluateDeviceRuntime(
        telemetry: const DeviceRuntimeTelemetry(activeVoiceCallInProgress: true),
        amountAfn: 12000,
        recipientIsNew: true,
      );
      expect(vishing.requiresStepUp, isTrue);
      expect(vishing.signals, contains('ACTIVE_VOICE_CALL_VISHING_RISK'));
      expect(vishing.warningDari, isNotNull);
    });

    test('Blocks pass-through money mule bursts, enforces SIM-swap 24h cap & Duress PIN silent cap in WalletController', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(pbankWalletProvider.notifier);

      // 1. Pass-through mule burst: 100,000 AFN inbound -> attempting to drain 92,000 AFN immediately is blocked
      ctrl.receiveInstantPayment(amountAfn: 100000);
      final muleAttempt = ctrl.submitTransferWithUndo(
        92000,
        recipientName: 'حساب ناشناس',
        recipientAlias: '@mule_exit',
      );
      expect(muleAttempt, isEmpty);
      expect(container.read(pbankWalletProvider).wallet.balanceAfn, 100000);
      expect(ctrl.lastSecurityWarningDari, isNotNull);

      // 2. SIM-swap / new-device 24-hour cooling-off caps outflows at 15,000 AFN
      ctrl.registerNewDeviceOrSimSwap();
      final overSimCap = ctrl.submitTransferWithUndo(
        20000,
        recipientName: 'احمد ولی قاسمی',
        recipientAlias: '@ahmad_qasemi',
      );
      expect(overSimCap, isEmpty);
      final underSimCap = ctrl.submitTransferWithUndo(
        10000,
        recipientName: 'احمد ولی قاسمی',
        recipientAlias: '@ahmad_qasemi',
      );
      expect(underSimCap.isNotEmpty, isTrue);
      ctrl.clearNewDeviceCoolingOff();

      // 3. RAT telemetry passed to submitTransferWithUndo hard-blocks the transfer
      final ratBlocked = ctrl.submitTransferWithUndo(
        5000,
        recipientName: 'مریم رحیمی',
        recipientAlias: '@maryam_rahimi',
        telemetry: const DeviceRuntimeTelemetry(overlayTapjackingDetected: true),
      );
      expect(ratBlocked, isEmpty);

      // 4. Duress / Panic PIN silent protection caps coerced outflows at 2,000 AFN
      final normalHash = ThreatDefense2026Engine.hashPinForStorage('4829');
      final duressHash = ThreatDefense2026Engine.hashPinForStorage('9191');
      final duressCheck = ThreatDefense2026Engine.evaluateDuressPin(
        enteredPin: '9191',
        normalPinHashHex: normalHash,
        duressPinHashHex: duressHash,
      );
      expect(duressCheck.authenticated, isTrue);
      expect(duressCheck.isDuressMode, isTrue);
      expect(duressCheck.silentOutflowCapAfn, 2000);

      ctrl.setDuressSessionActive(true);
      expect(
        ctrl.submitTransferWithUndo(
          5000,
          recipientName: 'مریم رحیمی',
          recipientAlias: '@maryam_rahimi',
        ),
        isEmpty,
      );
      expect(
        ctrl
            .submitTransferWithUndo(
              1500,
              recipientName: 'مریم رحیمی',
              recipientAlias: '@maryam_rahimi',
            )
            .isNotEmpty,
        isTrue,
      );
    });

    test('Detects clipboard IBAN hijacking & enforces progressive BIN/OTP velocity lockout', () {
      // Valid MOD-97 IBAN copy & untampered paste passes
      const validIban = 'GB82WEST12345698765432';
      final expectedDigest = ThreatDefense2026Engine.computeClipboardDigest(validIban);
      final cleanPaste = ThreatDefense2026Engine.verifyClipboardPaste(
        pastedText: validIban,
        expectedCopyDigest: expectedDigest,
      );
      expect(cleanPaste.safe, isTrue);
      expect(cleanPaste.ibanChecksumValid, isTrue);

      // Malware silently swaps clipboard to attacker IBAN -> swapDetected!
      final hijacked = ThreatDefense2026Engine.verifyClipboardPaste(
        pastedText: 'GB29NWBK60161331926819',
        expectedCopyDigest: expectedDigest,
      );
      expect(hijacked.safe, isFalse);
      expect(hijacked.swapDetected, isTrue);

      // Invalid MOD-97 checksum fails
      final badIban = ThreatDefense2026Engine.verifyClipboardPaste(
        pastedText: 'GB82WEST12345698765439',
      );
      expect(badIban.safe, isFalse);
      expect(badIban.ibanChecksumValid, isFalse);

      // Progressive exponential lockout against dark-web carding/OTP bots
      final limiter = CredentialVelocityLimiter();
      final t0 = DateTime.utc(2026, 12, 9, 12, 0, 0);
      expect(limiter.recordFailure('otp:+93799123456', nowUtc: t0).allowed, isTrue);
      expect(limiter.recordFailure('otp:+93799123456', nowUtc: t0).allowed, isTrue);
      final lock3 = limiter.recordFailure('otp:+93799123456', nowUtc: t0);
      expect(lock3.allowed, isFalse);
      expect(lock3.retryAfterSeconds, 30);
      expect(
        limiter.checkAllowed('otp:+93799123456', nowUtc: t0.add(const Duration(seconds: 10))).allowed,
        isFalse,
      );
      expect(
        limiter.checkAllowed('otp:+93799123456', nowUtc: t0.add(const Duration(seconds: 31))).allowed,
        isTrue,
      );
      limiter.recordSuccess('otp:+93799123456');
      expect(limiter.checkAllowed('otp:+93799123456', nowUtc: t0).failedAttempts, 0);
    });
  });

  group('Google Play & Apple App Store 2026 Mobile Compliance Suite', () {
    test('Audits Android 16 (API 36), 16KB page alignment & restricted permissions', () {
      // Compliant PBank Android configuration yields zero findings
      final clean = StoreCompliancePolicyAuditor.auditAndroidConfig(
        targetSdk: 36,
        supports16KbPageSize: true,
        allowBackup: false,
        usesCleartextTraffic: false,
        declaredPermissions: const <String>[
          'android.permission.INTERNET',
          'android.permission.USE_BIOMETRIC',
          'android.permission.CAMERA',
          'android.permission.NFC',
          'android.permission.HIDE_OVERLAY_WINDOWS',
          'android.permission.DETECT_SCREEN_CAPTURE',
          'android.permission.DETECT_SCREEN_RECORDING',
        ],
      );
      expect(clean, isEmpty);

      // Outdated targetSdk, missing 16KB alignment, and restricted READ_SMS/READ_CONTACTS fail
      final violations = StoreCompliancePolicyAuditor.auditAndroidConfig(
        targetSdk: 34,
        supports16KbPageSize: false,
        allowBackup: true,
        usesCleartextTraffic: true,
        declaredPermissions: const <String>[
          'android.permission.READ_SMS',
          'android.permission.READ_CONTACTS',
          'android.permission.QUERY_ALL_PACKAGES',
        ],
      );
      expect(violations.length, 7);
    });

    test('Audits iOS 18/26 ATS dual SPKI pins, PrivacyInfo.xcprivacy & Guideline 5.1.1(v) account deletion', () {
      final cleanIos = StoreCompliancePolicyAuditor.auditIosConfig(
        allowsArbitraryLoads: false,
        pinnedSpkiKeyCount: 2,
        hasPrivacyManifest: true,
        privacyTrackingEnabled: false,
        hasFaceIdDescription: true,
        hasCameraDescription: true,
        hasNfcDescription: true,
        hasExportComplianceKey: true,
      );
      expect(cleanIos, isEmpty);

      final badIos = StoreCompliancePolicyAuditor.auditIosConfig(
        allowsArbitraryLoads: true,
        pinnedSpkiKeyCount: 1,
        hasPrivacyManifest: false,
        privacyTrackingEnabled: true,
        hasFaceIdDescription: true,
        hasCameraDescription: false,
        hasNfcDescription: false,
        hasExportComplianceKey: false,
      );
      expect(badIos.length, 6);

      // Account deletion blocked when balance > 0 or pending transfer exists; allowed at 0 AFN with 10y DAB disclosure
      final blockedBal = StoreCompliancePolicyAuditor.evaluateAccountDeletion(
        walletBalanceAfn: 500,
        pendingUndoTransferCount: 0,
        hasActiveDispute: false,
      );
      expect(blockedBal.eligible, isFalse);
      expect(blockedBal.statutoryRetentionYears, 10);

      final eligible = StoreCompliancePolicyAuditor.evaluateAccountDeletion(
        walletBalanceAfn: 0,
        pendingUndoTransferCount: 0,
        hasActiveDispute: false,
      );
      expect(eligible.eligible, isTrue);
      expect(eligible.retentionDisclosureDari, contains('۱۰ سال'));
    });
  });
}

