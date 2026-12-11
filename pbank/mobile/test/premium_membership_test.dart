import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbank_mobile/entities/banking_models.dart';
import 'package:pbank_mobile/features/home/presentation/home_screen.dart';
import 'package:pbank_mobile/features/home/presentation/wallet_controller.dart';
import 'package:pbank_mobile/features/premium/domain/premium_plan_usecase.dart';
import 'package:pbank_mobile/features/premium/presentation/premium_sheet.dart';

void main() {
  group('PBank Premium 2026 Domain Use Cases', () {
    test('non-premium recipient sees sender special theme, gift envelope, and viral invite CTA', () {
      const resolver = ResolvePremiumReceiptPresentationUseCase();
      const inboundPremiumTx = TransactionRecordEntity(
        id: 'tx-in-1',
        counterpartyName: 'یوسف احمدی',
        counterpartyAlias: '@yousef_af',
        amountAfn: 3500,
        isInbound: true,
        status: TransferPhaseStatus.posted,
        isSeenByRecipient: true,
        isVerifiedRecipient: true,
        solarDateLabel: 'امروز — ۱۴:۱۰',
        referenceCode: 'PB-771204',
        issuerIsPremium: true,
        issuerReceiptThemeId: 'emerald',
        issuerAuraColorId: 'emerald',
        giftEnvelopeId: 'eid',
        giftNoteDari: 'عیدتان مبارک باشد!',
      );

      final decision = resolver.resolve(
        tx: inboundPremiumTx,
        viewerIsPremium: false,
        viewerSettings: const PremiumSettingsEntity(),
      );

      expect(decision.isSpecialPremiumReceipt, isTrue);
      expect(decision.themeId, equals('emerald'));
      expect(decision.auraColorId, equals('emerald'));
      expect(decision.hasGiftEnvelope, isTrue);
      expect(decision.giftEnvelopeId, equals('eid'));
      expect(decision.showViralPremiumInvite, isTrue);
    });

    test('non-premium viewer opening standard transaction sees normal receipt with no viral invite', () {
      const resolver = ResolvePremiumReceiptPresentationUseCase();
      const standardTx = TransactionRecordEntity(
        id: 'tx-std-1',
        counterpartyName: 'مریم رحیمی',
        counterpartyAlias: '@maryam',
        amountAfn: 400,
        isInbound: true,
        status: TransferPhaseStatus.posted,
        isSeenByRecipient: true,
        isVerifiedRecipient: true,
        solarDateLabel: 'امروز — ۱۱:۲۰',
        referenceCode: 'PB-441201',
      );

      final decision = resolver.resolve(
        tx: standardTx,
        viewerIsPremium: false,
        viewerSettings: const PremiumSettingsEntity(),
      );

      expect(decision.isSpecialPremiumReceipt, isFalse);
      expect(decision.showViralPremiumInvite, isFalse);
      expect(decision.hasGiftEnvelope, isFalse);
    });

    test('loyalty renewal waiver computes 0%, 50%, and 100% free renewal thresholds accurately', () {
      const engine = EvaluatePremiumLoyaltyWaiverUseCase();

      final low = engine.evaluate(const <TransactionRecordEntity>[]);
      expect(low.discountPercent, equals(0));
      expect(low.progressToFree, equals(0.0));

      final half = engine.evaluate(
        const <TransactionRecordEntity>[
          TransactionRecordEntity(
            id: 'tx-1',
            counterpartyName: 'تاجر کابل',
            counterpartyAlias: '@kabul',
            amountAfn: 60000,
            isInbound: false,
            status: TransferPhaseStatus.posted,
            isSeenByRecipient: true,
            isVerifiedRecipient: true,
            solarDateLabel: 'امروز',
            referenceCode: 'PB-100001',
          ),
        ],
      );
      expect(half.discountPercent, equals(50));
      expect(half.monthlyVolumeAfn, equals(60000));

      final free = engine.evaluate(
        const <TransactionRecordEntity>[
          TransactionRecordEntity(
            id: 'tx-2',
            counterpartyName: 'تاجر هرات',
            counterpartyAlias: '@herat',
            amountAfn: 120000,
            isInbound: false,
            status: TransferPhaseStatus.posted,
            isSeenByRecipient: true,
            isVerifiedRecipient: true,
            solarDateLabel: 'امروز',
            referenceCode: 'PB-100002',
          ),
        ],
      );
      expect(free.discountPercent, equals(100));
      expect(free.progressToFree, equals(1.0));
    });

    test('official stamped monthly statement aggregates inflow, outflow, categories, and deterministic seal code', () {
      const builder = BuildPremiumStatementUseCase();
      const txs = <TransactionRecordEntity>[
        TransactionRecordEntity(
          id: 'tx-in',
          counterpartyName: 'معاش ماهانه',
          counterpartyAlias: '@company',
          amountAfn: 25000,
          isInbound: true,
          status: TransferPhaseStatus.posted,
          isSeenByRecipient: true,
          isVerifiedRecipient: true,
          solarDateLabel: 'امروز',
          referenceCode: 'PB-200001',
        ),
        TransactionRecordEntity(
          id: 'tx-bill',
          counterpartyName: 'برشنا کابل',
          counterpartyAlias: 'DABS-11',
          amountAfn: 2000,
          isInbound: false,
          status: TransferPhaseStatus.posted,
          isSeenByRecipient: true,
          isVerifiedRecipient: true,
          solarDateLabel: 'امروز',
          referenceCode: 'PB-200002',
          category: 'breshna_bill',
        ),
        TransactionRecordEntity(
          id: 'tx-p2p',
          counterpartyName: 'نصیر احمدی',
          counterpartyAlias: '@nasir',
          amountAfn: 3000,
          isInbound: false,
          status: TransferPhaseStatus.posted,
          isSeenByRecipient: true,
          isVerifiedRecipient: true,
          solarDateLabel: 'امروز',
          referenceCode: 'PB-200003',
        ),
      ];

      final report = builder.build(
        transactions: txs,
        accountIban: 'AF4800010000001234567890',
      );
      final reportRepeat = builder.build(
        transactions: txs,
        accountIban: 'AF4800010000001234567890',
      );

      expect(report.totalInboundAfn, equals(25000));
      expect(report.totalOutboundAfn, equals(5000));
      expect(report.netFlowAfn, equals(20000));
      expect(report.transactionCount, equals(3));
      expect(report.utilitiesTotalAfn, equals(2000));
      expect(report.p2pTotalAfn, equals(28000));
      expect(report.certificateHash, startsWith('PB-STMT-'));
      expect(report.certificateHash, equals(reportRepeat.certificateHash));
    });

    test('short 3-5 char @aliases require Premium while standard aliases require 6+ chars', () {
      const validator = ValidateCustomPBankAliasUseCase();
      expect(validator.isValidAlias('kbl', isPremium: false), isFalse);
      expect(validator.isValidAlias('kbl', isPremium: true), isTrue);
      expect(validator.isValidAlias('yousef_af', isPremium: false), isTrue);
    });
  });

  group('WalletController Premium Transfer & Aura Stamping', () {
    test('Premium sender stamps theme & gift envelope onto transfers and per-contact aura on gifted contacts', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(pbankWalletProvider.notifier);

      controller.topUpAccount(amountAfn: 20000, sourceMask: 'کارت بانک');
      controller.updateProfileDetails(kycStatus: 'verified', kycTier: DabKycTierEntity.tier2Verified);
      final activated = controller.activatePremiumPlan(
        planId: 'semiannual',
        priceAfn: 890,
        titleDari: 'پریمیوم ۶ ماهه',
      );
      expect(activated, isTrue);

      controller.updatePremiumSettings(
        container.read(pbankWalletProvider).premium.copyWith(
              auraColorId: 'lapis',
              receiptThemeId: 'lapis',
              goldenReceiptEnabled: true,
            ),
      );

      final txId = controller.submitTransferWithUndo(
        1500,
        recipientName: 'مریم رحیمی',
        recipientAlias: '@maryam_af',
        memoDari: 'تبریک فراغت',
        giftEnvelopeId: 'celebration',
        giftNoteDari: 'موفقیت تان مبارک باشد',
      );
      expect(txId, isNotEmpty);

      final stateAfterSend = container.read(pbankWalletProvider);
      final tx = stateAfterSend.transactions.firstWhere((TransactionRecordEntity t) => t.id == txId);
      expect(tx.issuerIsPremium, isTrue);
      expect(tx.issuerReceiptThemeId, equals('lapis'));
      expect(tx.issuerAuraColorId, equals('lapis'));
      expect(tx.giftEnvelopeId, equals('celebration'));
      expect(tx.giftNoteDari, equals('موفقیت تان مبارک باشد'));

      // Gift premium to a contact -> receives distinct per-contact aura entry
      final contact = controller.addBeneficiary(nameDari: 'فرهاد نادری', phone: '0774190822');
      final gifted = controller.giftPremiumToContact(contact, 199);
      expect(gifted, isTrue);
      final stateAfterGift = container.read(pbankWalletProvider);
      expect(stateAfterGift.premium.premiumContactIds, contains(contact.id));
      expect(stateAfterGift.premium.contactAuraColors.containsKey(contact.id), isTrue);
    });
  });

  group('Premium Widget & Receipt Recipient Visibility Tests', () {
    testWidgets('non-premium recipient sees sender special receipt, gift envelope reveal, and viral invite CTA', (
      WidgetTester tester,
    ) async {
      const nonPremiumWallet = WalletAccountEntity(
        accountId: 'acc-std-1',
        fullNameDari: 'احمد ولی قاسمی',
        pbankAlias: '@ahmad_af',
        phone: '0799241890',
        afghanIban: 'AF4800010000001234567890',
        balanceAfn: 4500,
        monthlySpentAfn: 0,
        kycTier: DabKycTierEntity.tier2Verified,
        isPremium: false,
      );
      const inboundPremiumTx = TransactionRecordEntity(
        id: 'tx-rx-prem',
        counterpartyName: 'یوسف احمدی',
        counterpartyAlias: '@yousef_af',
        amountAfn: 2500,
        isInbound: true,
        status: TransferPhaseStatus.posted,
        isSeenByRecipient: true,
        isVerifiedRecipient: true,
        solarDateLabel: 'امروز — ۱۵:۳۰',
        referenceCode: 'PB-998877',
        issuerIsPremium: true,
        issuerReceiptThemeId: 'lapis',
        issuerAuraColorId: 'lapis',
        giftEnvelopeId: 'eid',
        giftNoteDari: 'عیدی شما با بهترین آرزوها!',
      );
      var openedPremiumCta = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (BuildContext ctx) => ElevatedButton(
                  onPressed: () => HomeScreen.showOfficialReceiptSheet(
                    context: ctx,
                    tx: inboundPremiumTx,
                    wallet: nonPremiumWallet,
                    premium: const PremiumSettingsEntity(),
                    onOpenPremium: () => openedPremiumCta = true,
                  ),
                  child: const Text('باز کردن رسید'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('باز کردن رسید'));
      await tester.pumpAndSettle();

      expect(find.text('رسید ویژه از عضو پی‌بانک پریمیوم'), findsOneWidget);
      expect(find.byKey(const Key('receipt_viral_premium_invite')), findsOneWidget);
      expect(find.byKey(const Key('receipt_gift_envelope_card')), findsOneWidget);

      // Tap gift envelope to reveal sender's personal greeting
      await tester.tap(find.byKey(const Key('receipt_gift_envelope_card')));
      await tester.pumpAndSettle();
      expect(find.text('عیدی شما با بهترین آرزوها!'), findsOneWidget);

      // Tap viral invite CTA
      await tester.ensureVisible(find.text('مشاهده مزایا'));
      await tester.tap(find.text('مشاهده مزایا'));
      await tester.pumpAndSettle();
      expect(openedPremiumCta, isTrue);
    });

    testWidgets('PremiumSubscriptionSheet toggles Sender/Recipient preview, excludes stealth/voice/hide-phone, and opens Official Statement', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(430 * 2.0, 932 * 2.0);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PremiumSubscriptionSheet(
                isActive: false,
                walletBalanceAfn: 5000,
                onActivateSixMonth: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default view is non-premium recipient perspective
      expect(find.text('ارسال‌شده با پی‌بانک پریمیوم'), findsOneWidget);

      // Switch to Emerald theme and verify Sender preview toggle
      await tester.tap(find.byKey(const Key('premium_aura_swatch_emerald')));
      await tester.pumpAndSettle();
      expect(find.textContaining('زمرد پنجشیر'), findsOneWidget);

      await tester.tap(find.byKey(const Key('premium_preview_sender_btn')));
      await tester.pumpAndSettle();
      expect(find.text('ارسال‌شده با پی‌بانک پریمیوم'), findsNothing);

      // Verify excluded features NEVER appear
      expect(find.textContaining('حالت مخفی'), findsNothing);
      expect(find.textContaining('مخفی کردن شماره'), findsNothing);
      expect(find.textContaining('اعلام صوتی'), findsNothing);

      // Scroll down to Official Statement row and open it
      await tester.scrollUntilVisible(
        find.byKey(const Key('premium_open_statement_btn')),
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('premium_open_statement_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('premium_open_statement_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('premium_official_statement_sheet')), findsOneWidget);
      expect(find.text('صورت‌حساب رسمی مهرشده ماهانه'), findsOneWidget);
    });
  });
}
