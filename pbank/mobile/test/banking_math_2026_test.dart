import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbank_mobile/entities/banking_models.dart';
import 'package:pbank_mobile/features/premium/domain/premium_plan_usecase.dart';
import 'package:pbank_mobile/features/premium/presentation/premium_sheet.dart';
import 'package:pbank_mobile/features/profile/presentation/profile_screen.dart';
import 'package:pbank_mobile/shared/algorithms/fintech_innovations_2026.dart';

void main() {
  group('Verhoeff Dihedral Group D5 Check-Digit Engine', () {
    test('detects 100% of single-digit substitutions and 100% of adjacent transpositions', () {
      final sealed = VerhoeffD5CheckDigitEngine.appendCheckDigit('482909');
      expect(VerhoeffD5CheckDigitEngine.validateDigits(sealed), isTrue);

      // 100% of all single-digit mutations must fail validation
      for (var pos = 0; pos < sealed.length; pos++) {
        final orig = sealed[pos];
        for (var alt = 0; alt <= 9; alt++) {
          final altChar = alt.toString();
          if (altChar == orig) continue;
          final mutated = '${sealed.substring(0, pos)}$altChar${sealed.substring(pos + 1)}';
          expect(
            VerhoeffD5CheckDigitEngine.validateDigits(mutated),
            isFalse,
            reason: 'Missed single-digit mutation at pos $pos: $mutated',
          );
        }
      }

      // 100% of all adjacent transpositions (including 09 <-> 90 that Luhn misses!) must fail
      for (var pos = 0; pos < sealed.length - 1; pos++) {
        if (sealed[pos] == sealed[pos + 1]) continue;
        final swapped =
            '${sealed.substring(0, pos)}${sealed[pos + 1]}${sealed[pos]}${sealed.substring(pos + 2)}';
        expect(
          VerhoeffD5CheckDigitEngine.validateDigits(swapped),
          isFalse,
          reason: 'Missed adjacent transposition at pos $pos: $swapped',
        );
      }

      final receiptCode = VerhoeffD5CheckDigitEngine.formatVerhoeffReceiptCode(174920184);
      expect(VerhoeffD5CheckDigitEngine.verifyReceiptCode(receiptCode), isTrue);
      final tampered =
          '${receiptCode.substring(0, receiptCode.length - 1)}${(int.parse(receiptCode[receiptCode.length - 1]) + 1) % 10}';
      expect(VerhoeffD5CheckDigitEngine.verifyReceiptCode(tampered), isFalse);
    });
  });

  group('Benford Law + Chi-Square Ledger Forensics Engine', () {
    test('passes natural Benford-distributed ledger and flags synthetic smurfing amounts', () {
      // Natural multi-scale transaction ledger following Benford leading digits
      const naturalLedger = <int>[
        120, 1450, 1890, 11200, 150, 175, 1980, 1340, 160,
        2150, 240, 2890, 2300, 270,
        3450, 310, 3800, 320,
        4500, 410, 490,
        5200, 580,
        6100, 640,
        7300, 790,
        8400,
        9100,
      ];
      final naturalReport = BenfordLedgerForensicsEngine.analyzeAmounts(naturalLedger);
      expect(naturalReport.hasEnoughSamples, isTrue);
      expect(naturalReport.isConforming, isTrue);
      expect(naturalReport.chiSquareStatistic, lessThan(15.5));

      // Structured smurfing attack (20 transfers all starting with digit 9 just below reporting limit)
      final smurfingLedger = List<int>.filled(20, 99500);
      final smurfReport = BenfordLedgerForensicsEngine.analyzeAmounts(smurfingLedger);
      expect(smurfReport.hasEnoughSamples, isTrue);
      expect(smurfReport.isConforming, isFalse);
      expect(smurfReport.chiSquareStatistic, greaterThan(20.09));
    });
  });

  group('Iglewicz-Hoaglin Modified Z-Score (MAD) & Shannon Entropy', () {
    test('flags anomalous transfer spike robustly and scores Shannon entropy accurately', () {
      const history = <int>[500, 650, 720, 580, 610, 690, 540];
      final normal = ModifiedZScoreMadFraudEngine.evaluateAmountAnomaly(
        candidateAmountAfn: 750,
        historicalOutboundAfn: history,
      );
      expect(normal.isAnomalousSpike, isFalse);

      final spike = ModifiedZScoreMadFraudEngine.evaluateAmountAnomaly(
        candidateAmountAfn: 45000,
        historicalOutboundAfn: history,
      );
      expect(spike.isAnomalousSpike, isTrue);
      expect(spike.modifiedZScore, greaterThan(3.5));

      final weakEntropy = ModifiedZScoreMadFraudEngine.shannonEntropy('111111');
      final strongEntropy = ModifiedZScoreMadFraudEngine.shannonEntropy('aB9!xQ2#');
      expect(weakEntropy.totalEntropyBits, equals(0.0));
      expect(strongEntropy.bitsPerChar, equals(3.0));
      expect(strongEntropy.totalEntropyBits, equals(24.0));
    });
  });

  group('Shamir Secret Sharing over GF(256)', () {
    test('reconstructs exact secret from any 2 of 3 shards and rejects single or tampered shard', () {
      const secretText = 'PBANK-REC-2026-AFG-VAULT';
      final secretBytes = Uint8List.fromList(utf8.encode(secretText));
      final shards = ShamirGf256SecretSharingEngine.splitSecret(
        secretBytes: secretBytes,
        threshold: 2,
        totalShares: 3,
        deterministicSeed: 'test-seed-2026',
      );
      expect(shards.length, equals(3));

      // Verify all 3 combinations of 2 shards reconstruct identically
      final pairs = <List<ShamirRecoveryShard>>[
        <ShamirRecoveryShard>[shards[0], shards[1]],
        <ShamirRecoveryShard>[shards[0], shards[2]],
        <ShamirRecoveryShard>[shards[1], shards[2]],
      ];
      for (final pair in pairs) {
        final rec = ShamirGf256SecretSharingEngine.reconstructSecret(pair, minRequired: 2);
        expect(rec, isNotNull);
        expect(utf8.decode(rec!), equals(secretText));
      }

      // Single shard or duplicate shard fails
      expect(
        ShamirGf256SecretSharingEngine.reconstructSecret(<ShamirRecoveryShard>[shards[0]]),
        isNull,
      );
      expect(
        ShamirGf256SecretSharingEngine.reconstructSecret(<ShamirRecoveryShard>[shards[0], shards[0]]),
        isNull,
      );

      // Parse formatted code & reject corrupted checksum
      final parsed = ShamirGf256SecretSharingEngine.parseShardCode(shards[1].formattedCode);
      expect(parsed, isNotNull);
      expect(parsed!.xCoordinate, equals(2));
      final corrupted = '${shards[1].formattedCode.substring(0, shards[1].formattedCode.length - 1)}0';
      final corruptedAlt = corrupted == shards[1].formattedCode
          ? '${shards[1].formattedCode.substring(0, shards[1].formattedCode.length - 1)}1'
          : corrupted;
      expect(ShamirGf256SecretSharingEngine.parseShardCode(corruptedAlt), isNull);
    });
  });

  group('Premium Receipt Crypto Proof & Merkle Official Statement', () {
    test('seals receipts offline and rejects even a 1-Afghani amount tamper', () {
      final refCode = VerhoeffD5CheckDigitEngine.formatVerhoeffReceiptCode(998877);
      final seal = PremiumReceiptCryptoProofEngine.computeReceiptAuthenticitySeal(
        referenceCode: refCode,
        amountAfn: 2500,
        counterpartyAlias: '@ahmad_qasemi',
        isInbound: false,
        themeId: 'gold',
      );
      expect(seal.startsWith('PBV-'), isTrue);
      expect(
        PremiumReceiptCryptoProofEngine.verifyReceiptAuthenticitySeal(
          providedSeal: seal,
          referenceCode: refCode,
          amountAfn: 2500,
          counterpartyAlias: '@ahmad_qasemi',
          isInbound: false,
          themeId: 'gold',
        ),
        isTrue,
      );
      expect(
        PremiumReceiptCryptoProofEngine.verifyReceiptAuthenticitySeal(
          providedSeal: seal,
          referenceCode: refCode,
          amountAfn: 2501,
          counterpartyAlias: '@ahmad_qasemi',
          isInbound: false,
          themeId: 'gold',
        ),
        isFalse,
      );

      const builder = BuildPremiumStatementUseCase();
      final stmt = builder.build(
        transactions: const <TransactionRecordEntity>[
          TransactionRecordEntity(
            id: 'tx-1',
            counterpartyName: 'احمد ولی',
            counterpartyAlias: '@ahmad_qasemi',
            amountAfn: 2500,
            isInbound: false,
            status: TransferPhaseStatus.posted,
            isSeenByRecipient: true,
            isVerifiedRecipient: true,
            solarDateLabel: 'امروز',
            referenceCode: 'PB-4829090',
          ),
        ],
        accountIban: 'AF930012000048219040',
      );
      expect(stmt.merkleRootHex.length, equals(64));
      expect(stmt.chainHeadHex.length, equals(64));
      expect(stmt.certificateHash.startsWith('PB-STMT-'), isTrue);
    });
  });

  group('UI Widget Integration: Bloom Alias Studio, Merkle Statement & Shamir Recovery', () {
    testWidgets('Premium sheet live Bloom alias studio checks taken vs free short handles',
        (WidgetTester tester) async {
      String? reserved;
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PremiumSubscriptionSheet(
                isActive: true,
                onActivateSixMonth: () {},
                onReserveShortAlias: (String h) => reserved = h,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('premium_bloom_alias_input')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Test a reserved system handle -> Bloom filter detects taken
      await tester.enterText(find.byKey(const Key('premium_bloom_alias_input')), 'kabul');
      await tester.pumpAndSettle();
      expect(find.textContaining('اشغال یا رزرو سیستمی'), findsOneWidget);

      // Test a fresh 4-char Premium handle -> Bloom filter confirms 100% available
      await tester.enterText(find.byKey(const Key('premium_bloom_alias_input')), 'zara');
      await tester.pumpAndSettle();
      expect(find.textContaining('۱۰۰٪ آزاد در فیلتر بلوم'), findsOneWidget);

      await tester.tap(find.byKey(const Key('premium_bloom_alias_claim_btn')));
      await tester.pumpAndSettle();
      expect(reserved, equals('zara'));
    });

    testWidgets('Profile Security opens interactive Shamir GF(256) (2-of-3) Recovery Sheet',
        (WidgetTester tester) async {
      const wallet = WalletAccountEntity(
        accountId: '0195f1b2-7b4c-7000-8000-000000000001',
        fullNameDari: 'یوسف احمدی',
        pbankAlias: '@yousef_af',
        afghanIban: 'AF930012000048219040',
        balanceAfn: 0,
        kycTier: DabKycTierEntity.tier2Verified,
        isPremium: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ProfileScreen(
                wallet: wallet,
                selectedThemeIndex: 0,
                onSelectThemeIndex: (_) {},
                onOpenKyc: () {},
                onOpenWhiteCard: () {},
                onOpenPremium: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('حریم خصوصی و امنیت'));
      await tester.tap(find.text('حریم خصوصی و امنیت'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('کلید بازیابی چندبخشی (شامیر ۲ از ۳)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('کلید بازیابی چندبخشی (شامیر ۲ از ۳)'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('shamir_recovery_sheet')), findsOneWidget);
      expect(find.textContaining('آزمون بازسازی موفق'), findsOneWidget);

      // Deselect shard 2 so only 1 shard remains -> must lock reconstruction
      await tester.tap(find.byKey(const Key('shamir_shard_tile_2')));
      await tester.pumpAndSettle();
      expect(find.textContaining('حداقل ۲ بخش را انتخاب کنید'), findsOneWidget);
    });
  });
}
