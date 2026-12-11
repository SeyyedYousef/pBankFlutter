import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';

/// Pure Dart Domain Model & Rules for PBank 2026 Private-Banking Premium Membership.
/// Covers:
/// - Unified 3-Tier Transparent Pricing (Monthly 199 AFN, 6-Month 890 AFN, Annual 1,490 AFN)
/// - 4 Curated Afghan-Luxury Receipt Themes visible to BOTH sender & non-premium recipients
/// - Digital Gift Envelopes (Eid, Celebration, Appreciation) for Premium transfers
/// - Recipient-Visible Special Receipt Presentation Engine (Viral Growth Loop)
/// - Nubank-Style Loyalty Renewal Waiver (50% off at 50k AFN / Free at 100k AFN monthly volume)
/// - Official Stamped Monthly Statement Aggregator (Merkle Root + Benford Forensics + Verhoeff D5)
/// - Short Custom `@alias` Validation
/// Zero Flutter UI imports.
enum PremiumTierPlan {
  monthly(
    id: 'monthly',
    durationTitleDari: 'ماهانه',
    subtitleDari: 'تمدید ماه‌به‌ماه انعطاف‌پذیر',
    priceAfn: 199,
    durationDays: 30,
    isRecommendedAnchor: false,
  ),
  sixMonth(
    id: 'semiannual',
    durationTitleDari: '۶ ماهه',
    subtitleDari: 'ماهی ۱۴۸ افغانی (۲۵٪ صرفه‌جویی)',
    priceAfn: 890,
    durationDays: 180,
    isRecommendedAnchor: true,
  ),
  annual(
    id: 'annual',
    durationTitleDari: 'سالانه',
    subtitleDari: 'ماهی ۱۲۴ افغانی و نام کاربری کوتاه',
    priceAfn: 1490,
    durationDays: 365,
    isRecommendedAnchor: false,
  );

  const PremiumTierPlan({
    required this.id,
    required this.durationTitleDari,
    required this.subtitleDari,
    required this.priceAfn,
    required this.durationDays,
    required this.isRecommendedAnchor,
  });

  final String id;
  final String durationTitleDari;
  final String subtitleDari;
  final int priceAfn;
  final int durationDays;
  final bool isRecommendedAnchor;

  int get effectiveMonthlyAfn {
    final months = (durationDays / 30).round().clamp(1, 12);
    return priceAfn ~/ months;
  }

  static PremiumTierPlan fromId(String id) {
    for (final plan in values) {
      if (plan.id == id) return plan;
    }
    return sixMonth;
  }
}

class PremiumReceiptThemeSpec {
  const PremiumReceiptThemeSpec({
    required this.id,
    required this.titleDari,
    required this.certificateTitleDari,
    required this.shortLabelDari,
  });

  final String id;
  final String titleDari;
  final String certificateTitleDari;
  final String shortLabelDari;
}

class PremiumGiftEnvelopeSpec {
  const PremiumGiftEnvelopeSpec({
    required this.id,
    required this.titleDari,
    required this.shortLabelDari,
    required this.defaultGreetingDari,
  });

  final String id;
  final String titleDari;
  final String shortLabelDari;
  final String defaultGreetingDari;
}

class ReceiptPresentationDecision {
  const ReceiptPresentationDecision({
    required this.isSpecialPremiumReceipt,
    required this.themeId,
    required this.auraColorId,
    required this.showViralPremiumInvite,
    required this.certificateHeaderDari,
    required this.issuerSealDari,
    required this.hasGiftEnvelope,
    required this.giftEnvelopeId,
    required this.giftEnvelopeTitleDari,
  });

  final bool isSpecialPremiumReceipt;
  final String themeId;
  final String auraColorId;
  final bool showViralPremiumInvite;
  final String certificateHeaderDari;
  final String issuerSealDari;
  final bool hasGiftEnvelope;
  final String? giftEnvelopeId;
  final String giftEnvelopeTitleDari;
}

class LoyaltyWaiverStatus {
  const LoyaltyWaiverStatus({
    required this.monthlyVolumeAfn,
    required this.discountPercent,
    required this.progressToFree,
    required this.headlineDari,
    required this.detailDari,
  });

  final int monthlyVolumeAfn;
  final int discountPercent;
  final double progressToFree;
  final String headlineDari;
  final String detailDari;
}

class OfficialStatementSummary {
  const OfficialStatementSummary({
    required this.totalInboundAfn,
    required this.totalOutboundAfn,
    required this.netFlowAfn,
    required this.transactionCount,
    required this.p2pTotalAfn,
    required this.utilitiesTotalAfn,
    required this.rewardsTotalAfn,
    required this.certificateHash,
    this.merkleRootHex = '',
    this.chainHeadHex = '',
    this.benfordConforming = true,
    this.benfordStatusDari = 'دفترکل تمیز — آماده ثبت اولین تراکنش‌ها',
  });

  final int totalInboundAfn;
  final int totalOutboundAfn;
  final int netFlowAfn;
  final int transactionCount;
  final int p2pTotalAfn;
  final int utilitiesTotalAfn;
  final int rewardsTotalAfn;
  final String certificateHash;
  final String merkleRootHex;
  final String chainHeadHex;
  final bool benfordConforming;
  final String benfordStatusDari;
}

class PremiumCatalog {
  const PremiumCatalog._();

  static const List<PremiumReceiptThemeSpec> receiptThemes = <PremiumReceiptThemeSpec>[
    PremiumReceiptThemeSpec(
      id: 'gold',
      titleDari: 'طلایی سلطنتی',
      certificateTitleDari: 'رسید رسمی سلطنتی پی‌بانک پریمیوم',
      shortLabelDari: 'طلایی',
    ),
    PremiumReceiptThemeSpec(
      id: 'emerald',
      titleDari: 'زمرد پنجشیر',
      certificateTitleDari: 'رسید ویژه زمردین پی‌بانک پریمیوم',
      shortLabelDari: 'زمرد',
    ),
    PremiumReceiptThemeSpec(
      id: 'lapis',
      titleDari: 'لاجورد بدخشان',
      certificateTitleDari: 'رسید ویژه لاجوردی پی‌بانک پریمیوم',
      shortLabelDari: 'لاجورد',
    ),
    PremiumReceiptThemeSpec(
      id: 'obsidian',
      titleDari: 'ابسیدین پلاتینیوم',
      certificateTitleDari: 'رسید ویژه پلاتینیوم پی‌بانک پریمیوم',
      shortLabelDari: 'ابسیدین',
    ),
  ];

  static const List<PremiumGiftEnvelopeSpec> giftEnvelopes = <PremiumGiftEnvelopeSpec>[
    PremiumGiftEnvelopeSpec(
      id: 'eid',
      titleDari: 'پاکت عیدی و شاباش',
      shortLabelDari: 'پاکت عیدی',
      defaultGreetingDari: 'عیدتان مبارک، با آرزوی برکت و خوشی برای شما',
    ),
    PremiumGiftEnvelopeSpec(
      id: 'celebration',
      titleDari: 'پاکت تبریکی و جشن',
      shortLabelDari: 'پاکت تبریکی',
      defaultGreetingDari: 'مبارک باشد! بهترین آرزوها همراه این هدیه',
    ),
    PremiumGiftEnvelopeSpec(
      id: 'thanks',
      titleDari: 'پاکت هدیه و قدردانی',
      shortLabelDari: 'پاکت قدردانی',
      defaultGreetingDari: 'با سپاس فراوان از همکاری و محبت شما',
    ),
  ];

  static PremiumReceiptThemeSpec resolveTheme(String id) {
    final normalized = id == 'telegram_blue' ? 'lapis' : id;
    for (final t in receiptThemes) {
      if (t.id == normalized) return t;
    }
    return receiptThemes.first;
  }

  static PremiumGiftEnvelopeSpec? resolveEnvelope(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final e in giftEnvelopes) {
      if (e.id == id) return e;
    }
    return null;
  }

  static String normalizeAuraId(String id) {
    if (id == 'telegram_blue') return 'lapis';
    if (id == 'gold' || id == 'emerald' || id == 'lapis' || id == 'obsidian') {
      return id;
    }
    return 'gold';
  }
}

/// Core Recipient-Visible Premium Receipt Engine:
/// Guarantees that when a Premium member sends money, a NON-PREMIUM recipient
/// still sees the sender's luxury themed receipt, verified seal, gift envelope,
/// and a tasteful viral invitation to join PBank Premium.
class ResolvePremiumReceiptPresentationUseCase {
  const ResolvePremiumReceiptPresentationUseCase();

  ReceiptPresentationDecision resolve({
    required TransactionRecordEntity tx,
    required bool viewerIsPremium,
    required PremiumSettingsEntity viewerSettings,
  }) {
    final envelope = PremiumCatalog.resolveEnvelope(tx.giftEnvelopeId);

    // Case 1: Incoming transfer sent by a Premium issuer -> ALWAYS special, even for non-premium viewers!
    if (tx.isInbound && tx.issuerIsPremium) {
      final theme = PremiumCatalog.resolveTheme(
        tx.issuerReceiptThemeId.isNotEmpty ? tx.issuerReceiptThemeId : 'gold',
      );
      final aura = PremiumCatalog.normalizeAuraId(
        tx.issuerAuraColorId.isNotEmpty ? tx.issuerAuraColorId : theme.id,
      );
      return ReceiptPresentationDecision(
        isSpecialPremiumReceipt: true,
        themeId: theme.id,
        auraColorId: aura,
        showViralPremiumInvite: !viewerIsPremium,
        certificateHeaderDari: theme.certificateTitleDari,
        issuerSealDari: 'صادرشده توسط عضو ویژه پی‌بانک پریمیوم',
        hasGiftEnvelope: envelope != null,
        giftEnvelopeId: envelope?.id,
        giftEnvelopeTitleDari: envelope?.titleDari ?? '',
      );
    }

    // Case 2: Outbound transfer issued by a Premium sender (stamped on tx OR active viewer setting)
    final outboundIsSpecial =
        !tx.isInbound && (tx.issuerIsPremium || (viewerIsPremium && viewerSettings.goldenReceiptEnabled));
    if (outboundIsSpecial) {
      final rawThemeId =
          tx.issuerReceiptThemeId.isNotEmpty ? tx.issuerReceiptThemeId : viewerSettings.receiptThemeId;
      final theme = PremiumCatalog.resolveTheme(rawThemeId);
      final aura = PremiumCatalog.normalizeAuraId(
        tx.issuerAuraColorId.isNotEmpty ? tx.issuerAuraColorId : viewerSettings.auraColorId,
      );
      return ReceiptPresentationDecision(
        isSpecialPremiumReceipt: true,
        themeId: theme.id,
        auraColorId: aura,
        showViralPremiumInvite: false,
        certificateHeaderDari: theme.certificateTitleDari,
        issuerSealDari: 'صادرشده توسط عضو ویژه پی‌بانک پریمیوم',
        hasGiftEnvelope: envelope != null,
        giftEnvelopeId: envelope?.id,
        giftEnvelopeTitleDari: envelope?.titleDari ?? '',
      );
    }

    // Case 3: Standard official receipt
    return ReceiptPresentationDecision(
      isSpecialPremiumReceipt: false,
      themeId: 'standard',
      auraColorId: 'emerald',
      showViralPremiumInvite: false,
      certificateHeaderDari: 'رسید رسمی پی‌بانک',
      issuerSealDari: 'تأییدشده در شبکه تسویه داخلی پی‌بانک',
      hasGiftEnvelope: envelope != null,
      giftEnvelopeId: envelope?.id,
      giftEnvelopeTitleDari: envelope?.titleDari ?? '',
    );
  }
}

/// Nubank Ultravioleta-style Loyalty Renewal Waiver Engine (zero-riba, volume-based).
class EvaluatePremiumLoyaltyWaiverUseCase {
  const EvaluatePremiumLoyaltyWaiverUseCase();

  static const int halfDiscountThresholdAfn = 50000;
  static const int freeRenewalThresholdAfn = 100000;

  LoyaltyWaiverStatus evaluate(List<TransactionRecordEntity> transactions) {
    final activeVolume = transactions
        .where((TransactionRecordEntity t) => t.status != TransferPhaseStatus.voidedByUndo)
        .fold<int>(0, (int sum, TransactionRecordEntity t) => sum + t.amountAfn);

    final progress = (activeVolume / freeRenewalThresholdAfn).clamp(0.0, 1.0);
    if (activeVolume >= freeRenewalThresholdAfn) {
      return LoyaltyWaiverStatus(
        monthlyVolumeAfn: activeVolume,
        discountPercent: 100,
        progressToFree: 1.0,
        headlineDari: 'تمدید ماه آینده شما رایگان شد',
        detailDari: 'بابت گردش ماهانه بیش از ۱۰۰,۰۰۰ افغانی، اشتراک دوره بعدی بدون هزینه تمدید می‌شود',
      );
    }
    if (activeVolume >= halfDiscountThresholdAfn) {
      final remaining = freeRenewalThresholdAfn - activeVolume;
      return LoyaltyWaiverStatus(
        monthlyVolumeAfn: activeVolume,
        discountPercent: 50,
        progressToFree: progress,
        headlineDari: '۵۰٪ تخفیف وفاداری فعال شد',
        detailDari:
            'تنها ${_formatDariNumber(remaining)} افغانی گردش بیشتر تا تمدید کاملاً رایگان دوره بعدی',
      );
    }
    final remainingHalf = halfDiscountThresholdAfn - activeVolume;
    return LoyaltyWaiverStatus(
      monthlyVolumeAfn: activeVolume,
      discountPercent: 0,
      progressToFree: progress,
      headlineDari: 'معافیت تمدید با فعالیت ماهانه',
      detailDari:
          '${_formatDariNumber(remainingHalf)} افغانی گردش دیگر تا ۵۰٪ تخفیف تمدید (یا ۱۰۰,۰۰۰ افغانی برای رایگان)',
    );
  }

  static String _formatDariNumber(int value) {
    final raw = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(raw[i]);
    }
    const dariDigits = <String>['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    return buf.toString().replaceAllMapped(
          RegExp(r'[0-9]'),
          (Match m) => dariDigits[int.parse(m.group(0)!)],
        );
  }
}

/// Official Stamped Monthly Financial Statement Aggregator for VIP members.
class BuildPremiumStatementUseCase {
  const BuildPremiumStatementUseCase();

  OfficialStatementSummary build({
    required List<TransactionRecordEntity> transactions,
    required String accountIban,
  }) {
    var inbound = 0;
    var outbound = 0;
    var p2p = 0;
    var utilities = 0;
    var rewards = 0;

    final posted = transactions
        .where((TransactionRecordEntity t) => t.status != TransferPhaseStatus.voidedByUndo)
        .toList();

    for (final tx in posted) {
      if (tx.isInbound) {
        inbound += tx.amountAfn;
      } else {
        outbound += tx.amountAfn;
      }
      if (tx.category == 'breshna' ||
          tx.category == 'breshna_bill' ||
          tx.category == 'electricity' ||
          tx.category == 'telecom' ||
          tx.category == 'mobile_topup' ||
          tx.category == 'mobile_credit') {
        utilities += tx.amountAfn;
      } else if (tx.category == 'rewards' || tx.category == 'reward') {
        rewards += tx.amountAfn;
      } else {
        p2p += tx.amountAfn;
      }
    }

    final canonicalTxs = posted
        .map(
          (TransactionRecordEntity tx) =>
              '${tx.referenceCode}|${tx.isInbound ? 'IN' : 'OUT'}|${tx.amountAfn}|${tx.counterpartyAlias}',
        )
        .toList();
    final commitment = PremiumReceiptCryptoProofEngine.computeLedgerCommitment(
      canonicalTxs.isEmpty ? <String>['$accountIban|EMPTY'] : canonicalTxs,
    );
    final benford = BenfordLedgerForensicsEngine.analyzeAmounts(
      posted.map((TransactionRecordEntity tx) => tx.amountAfn).toList(),
    );

    // Deterministic cryptographic verification seal with Verhoeff D_5 check digit
    final shortRoot = commitment.merkleRootHex.substring(0, 8);
    final numericRoot = BigInt.parse(shortRoot, radix: 16).toString().padLeft(10, '0');
    final verhoeffCheck = VerhoeffD5CheckDigitEngine.computeCheckDigit(numericRoot);
    final certCode = 'PB-STMT-$shortRoot-$verhoeffCheck';

    return OfficialStatementSummary(
      totalInboundAfn: inbound,
      totalOutboundAfn: outbound,
      netFlowAfn: inbound - outbound,
      transactionCount: posted.length,
      p2pTotalAfn: p2p,
      utilitiesTotalAfn: utilities,
      rewardsTotalAfn: rewards,
      certificateHash: certCode,
      merkleRootHex: commitment.merkleRootHex,
      chainHeadHex: commitment.chainHeadHex,
      benfordConforming: benford.isConforming,
      benfordStatusDari: benford.statusDari,
    );
  }
}

class ValidateCustomPBankAliasUseCase {
  const ValidateCustomPBankAliasUseCase();

  bool isValidAlias(String rawAlias, {bool isPremium = true}) {
    final clean = rawAlias.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    final minLen = isPremium ? 3 : 6;
    return RegExp('^[a-z0-9._]{$minLen,20}\$').hasMatch(clean);
  }
}
