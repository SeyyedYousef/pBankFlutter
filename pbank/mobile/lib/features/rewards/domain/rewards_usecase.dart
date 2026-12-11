import '../../../entities/banking_models.dart';

/// Pure Dart Domain Rules for PBank 2026 Rewards & Gamification Engine:
/// - π-Cycle 3.14% Cashback & 3-1-4 Weekly Habit Pulse (3 Transfers, 1 Bill/Credit, 4 Active Days)
/// - 3-Tier Pioneer Hierarchy (Bronze 0.5%, Silver 1.5%, Gold 3.14%)
/// - Instant Cashback Category Boosts (Revolut RevPoints / Wise / Apple Daily Cash style)
/// - Deterministic Mystery Vault Drops (`صندوقچه شانس پی‌بانک`)
/// - White-Hat 7-Day Streak Shield (`سپر محافظ پیوستگی`)
/// Zero Flutter UI imports.
class PioneerTierSpec {
  const PioneerTierSpec({
    required this.id,
    required this.titleDari,
    required this.cashbackRateDari,
    required this.cashbackBps,
    required this.minPoints,
    required this.breshnaPerkDari,
    required this.summaryPerkDari,
  });

  final String id;
  final String titleDari;
  final String cashbackRateDari;
  final int cashbackBps;
  final int minPoints;
  final String breshnaPerkDari;
  final String summaryPerkDari;
}

class CashbackBoostOffer {
  const CashbackBoostOffer({
    required this.id,
    required this.titleDari,
    required this.subtitleDari,
    required this.rateLabelDari,
    required this.maxCashbackAfn,
    required this.category,
  });

  final String id;
  final String titleDari;
  final String subtitleDari;
  final String rateLabelDari;
  final int maxCashbackAfn;
  final String category;
}

class MysteryBoxDropResult {
  const MysteryBoxDropResult({
    required this.rewardAfn,
    required this.xpBonus,
    required this.rarityTitleDari,
    required this.messageDari,
  });

  final int rewardAfn;
  final int xpBonus;
  final String rarityTitleDari;
  final String messageDari;
}

class EvaluateRewardsVaultUseCase {
  const EvaluateRewardsVaultUseCase();

  static const int season1MaxCapAfn = 164;

  static const List<PioneerTierSpec> pioneerTiers = <PioneerTierSpec>[
    PioneerTierSpec(
      id: 'bronze',
      titleDari: 'پیشگام برنزی',
      cashbackRateDari: '۰.۵٪',
      cashbackBps: 50,
      minPoints: 0,
      breshnaPerkDari: 'کارمزد بل برق: معمولی',
      summaryPerkDari: '۰.۵٪ کش‌بک آنی خرید کریدیت و فعال‌سازی صندوقچه شانس',
    ),
    PioneerTierSpec(
      id: 'silver',
      titleDari: 'پیشگام نقره‌ای',
      cashbackRateDari: '۱.۵٪',
      cashbackBps: 150,
      minPoints: 45,
      breshnaPerkDari: '۵۰٪ تخفیف کارمزد بل برق برشنا',
      summaryPerkDari: '۱.۵٪ کش‌بک آنی، ۲ بوست هفتگی همزمان و سپر محافظ رایگان',
    ),
    PioneerTierSpec(
      id: 'gold',
      titleDari: 'پیشگام طلایی',
      cashbackRateDari: '۳.۱۴٪',
      cashbackBps: 314,
      minPoints: 100,
      breshnaPerkDari: 'کارمزد بل برق برشنا: ۰ افغانی (رایگان)',
      summaryPerkDari: '۳.۱۴٪ کش‌بک ویژه چرخه π، بل برق رایگان و اولویت VIP',
    ),
  ];

  static const List<CashbackBoostOffer> weeklyBoostOffers = <CashbackBoostOffer>[
    CashbackBoostOffer(
      id: 'boost_telecom',
      titleDari: 'بوست کریدیت و اینترنت',
      subtitleDari: 'روشن، اتصالات، افغان بیسیم، اتوما و سلام',
      rateLabelDari: '۳.۱۴٪ کش‌بک',
      maxCashbackAfn: 35,
      category: 'telecom',
    ),
    CashbackBoostOffer(
      id: 'boost_breshna',
      titleDari: 'بوست صرفیه برق برشنا',
      subtitleDari: 'پرداخت آنی بل برق رهایشی و تجارتی',
      rateLabelDari: '۱۵ افغانی هدیه',
      maxCashbackAfn: 15,
      category: 'breshna',
    ),
    CashbackBoostOffer(
      id: 'boost_qr_bazaar',
      titleDari: 'بوست خرید با اسکن QR',
      subtitleDari: 'فروشگاه‌ها، سوپرمارکت‌ها و رستورانت‌های کابل و ولایات',
      rateLabelDari: '۲.۵٪ کش‌بک',
      maxCashbackAfn: 50,
      category: 'qr',
    ),
  ];

  bool isPulse314Complete(RewardsSnapshotEntity snapshot) {
    return snapshot.p2pDone >= 3 && snapshot.billsDone >= 1 && snapshot.activeDaysDone >= 4;
  }

  int remainingSeasonCapAfn(RewardsSnapshotEntity snapshot) {
    final rem = season1MaxCapAfn - (snapshot.season1ClaimedAfn + snapshot.claimableVaultAfn);
    return rem < 0 ? 0 : rem;
  }

  PioneerTierSpec resolveTierForPoints(int points) {
    if (points >= 100) return pioneerTiers[2];
    if (points >= 45) return pioneerTiers[1];
    return pioneerTiers[0];
  }

  /// Deterministic cryptographically-seeded Mystery Box drop (`صندوقچه شانس پی‌بانک`).
  MysteryBoxDropResult openMysteryVault({
    required int streakDays,
    required int completedMissions,
    required int seedIndex,
  }) {
    final score = (streakDays * 17 + completedMissions * 23 + seedIndex * 31) % 100;
    if (score >= 70) {
      return const MysteryBoxDropResult(
        rewardAfn: 15,
        xpBonus: 25,
        rarityTitleDari: 'جایزه طلایی پیشگام',
        messageDari: '۱۵ افغانی نقدی و ۲۵ امتیاز به خزانه شما اضافه شد',
      );
    }
    if (score >= 30) {
      return const MysteryBoxDropResult(
        rewardAfn: 10,
        xpBonus: 15,
        rarityTitleDari: 'جایزه نقره‌ای چرخه π',
        messageDari: '۱۰ افغانی نقدی و ۱۵ امتیاز به خزانه شما اضافه شد',
      );
    }
    return const MysteryBoxDropResult(
      rewardAfn: 5,
      xpBonus: 10,
      rarityTitleDari: 'هدیه نقدی روزانه',
      messageDari: '۵ افغانی نقدی و ۱۰ امتیاز به خزانه شما اضافه شد',
    );
  }
}
