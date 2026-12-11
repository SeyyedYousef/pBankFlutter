import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/rewards_usecase.dart';

/// 2026 Quiet-Luxury Rewards & Gamification Hub (`خزانه پاداش و چرخه π`)
/// Inspired by Revolut RevPoints (2026), Apple Card Daily Cash, Binance Rewards Hub, and Nubank Coin:
/// 1. Sculpted Obsidian-Platinum Cashback Vault Hero with live `۳·۱·۴` concentric pulse rings
///    & 1-tap instant AFN liquidity (`دریافت +... افغانی`).
/// 2. Interactive 7-Day Streak Bar (`حضور ۷ روزه`) + White-Hat Streak Shield (`سپر فعال`)
///    + 1-Tap Mystery Box Drop (`صندوقچه شانس پی‌بانک`).
/// 3. 3-Segment Minimal Switcher:
///    - `چالش‌ها` (Action Quests with 1-tap completion/claim + 20 AFN milestone)
///    - `بوست کش‌بک` (Instant Category Cashback Boosts for Telecom, Breshna, and QR Bazaar)
///    - `دعوت دوستان` (100 AFN Referral Engine with 1-tap claim/follow-up & Telegram link)
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({
    super.key,
    required this.snapshot,
    required this.onInstantClaim,
    this.username = 'yousef_af',
    this.onClaimRewardAmount,
    this.onUpdateSnapshot,
    this.onNavigateToServices,
    this.onOpenKycFlow,
    this.onOpenSend,
    this.onOpenScanner,
    this.onGuideOpenChanged,
    this.isPremium = false,
  });

  final RewardsSnapshotEntity snapshot;
  final VoidCallback onInstantClaim;
  final String username;
  final void Function(int amountAfn, String labelDari)? onClaimRewardAmount;
  final ValueChanged<RewardsSnapshotEntity>? onUpdateSnapshot;
  final VoidCallback? onNavigateToServices;
  final VoidCallback? onOpenKycFlow;
  final VoidCallback? onOpenSend;
  final VoidCallback? onOpenScanner;
  final ValueChanged<bool>? onGuideOpenChanged;
  final bool isPremium;

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  static const EvaluateRewardsVaultUseCase _engine = EvaluateRewardsVaultUseCase();

  String _activeTab = 'missions'; // 'missions' | 'boosts' | 'referrals'
  bool _copied = false;
  bool _mysteryBoxOpenedToday = false;
  int _mysterySeed = 1;
  final Set<String> _activatedBoostIds = <String>{'boost_telecom'};
  String? _toastMessage;

  static const List<(int, String)> _weekDays = <(int, String)>[
    (1, 'ش'),
    (2, 'ی'),
    (3, 'د'),
    (4, 'س'),
    (5, 'چ'),
    (6, 'پ'),
    (7, 'ج'),
  ];

  String _signedPlus(int amount) =>
      '\u2066+${AfghanDariFormatters.toDariDigits(amount.toString())}\u2069';

  String _signedPlusAfn(int amount) => '${_signedPlus(amount)} افغانی';

  void _showToast(String msg) {
    HapticFeedback.lightImpact();
    setState(() => _toastMessage = msg);
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted && _toastMessage == msg) {
        setState(() => _toastMessage = null);
      }
    });
  }

  ({
    int totalEarnedAfn,
    int remainingSeasonAfn,
    int pioneerPoints,
    String tierId,
    String tierNameFa,
    String cashbackRateFa,
    String? nextTierNameFa,
    int pointsToNextTier,
    int totalInstantClaimableAfn,
    int completedMissionsCount,
    int rewardedReferralsCount,
    double tierProgress,
  }) _computeMetrics() {
    final s = widget.snapshot;
    final claimedMissionAfn = s.missions
        .where((BankingMissionEntity m) => m.isClaimed)
        .fold<int>(0, (int sum, BankingMissionEntity m) => sum + m.rewardAfn);
    final readyMissionAfn = s.missions
        .where((BankingMissionEntity m) => m.isCompleted && !m.isClaimed)
        .fold<int>(0, (int sum, BankingMissionEntity m) => sum + m.rewardAfn);
    final completedCount =
        s.missions.where((BankingMissionEntity m) => m.isCompleted || m.isClaimed).length;
    final missionPoints = s.missions
        .where((BankingMissionEntity m) => m.isCompleted || m.isClaimed)
        .fold<int>(0, (int sum, BankingMissionEntity m) => sum + m.xpPoints);

    final rewardedRefs =
        s.referrals.where((ReferralFriendEntity r) => r.status == 'rewarded').toList();
    final readyRefs =
        s.referrals.where((ReferralFriendEntity r) => r.status == 'ready').toList();
    final claimedRefAfn =
        rewardedRefs.fold<int>(0, (int sum, ReferralFriendEntity r) => sum + r.rewardAfn);
    final readyRefAfn =
        readyRefs.fold<int>(0, (int sum, ReferralFriendEntity r) => sum + r.rewardAfn);

    final totalEarned = claimedMissionAfn +
        claimedRefAfn +
        s.streakClaimedAfn +
        (s.questBonusClaimed ? 20 : 0) +
        (s.referralMilestoneClaimed ? 25 : 0);
    final remaining = (164 - totalEarned).clamp(0, 164);

    final points = missionPoints +
        (rewardedRefs.length + readyRefs.length) * 15 +
        (s.streakClaimedAfn * 1.5).floor().clamp(0, 28) +
        (_mysteryBoxOpenedToday ? 15 : 0);

    final (tierId, tierName, cashback, nextName, toNext, progress) = points >= 100
        ? ('gold', 'پیشگام طلایی', '۳.۱۴٪', null, 0, 1.0)
        : points >= 45
            ? (
                'silver',
                'پیشگام نقره‌ای',
                '۱.۵٪',
                'پیشگام طلایی',
                100 - points,
                ((points - 45) / 55.0).clamp(0.08, 1.0),
              )
            : (
                'bronze',
                'پیشگام برنزی',
                '۰.۵٪',
                'پیشگام نقره‌ای',
                45 - points,
                (points / 45.0).clamp(0.08, 1.0),
              );

    final allFiveClaimed = s.missions.every((BankingMissionEntity m) => m.isClaimed);
    final readyQuestBonus = (allFiveClaimed && !s.questBonusClaimed) ? 20 : 0;
    final readyRefBonus = (rewardedRefs.length >= 5 && !s.referralMilestoneClaimed) ? 25 : 0;
    final readyDaily = s.checkedInToday ? 0 : 2;
    final instantVault =
        readyMissionAfn + readyRefAfn + readyQuestBonus + readyRefBonus + readyDaily;

    return (
      totalEarnedAfn: totalEarned,
      remainingSeasonAfn: remaining,
      pioneerPoints: points,
      tierId: tierId,
      tierNameFa: tierName,
      cashbackRateFa: cashback,
      nextTierNameFa: nextName,
      pointsToNextTier: toNext,
      totalInstantClaimableAfn: instantVault,
      completedMissionsCount: completedCount,
      rewardedReferralsCount: rewardedRefs.length,
      tierProgress: progress,
    );
  }

  void _handleDailyCheckIn() {
    final s = widget.snapshot;
    if (s.checkedInToday) return;
    final nextDay = (s.streakDays + 1).clamp(1, 7);
    widget.onClaimRewardAmount?.call(
      2,
      'پاداش حضور روز ${AfghanDariFormatters.toDariDigits(nextDay.toString())}',
    );
    widget.onUpdateSnapshot?.call(
      s.copyWith(
        checkedInToday: true,
        streakDays: nextDay,
        streakClaimedAfn: s.streakClaimedAfn + 2,
      ),
    );
    _showToast(
      '+۲ افغانی پاداش حضور روز ${AfghanDariFormatters.toDariDigits(nextDay.toString())} به کیف‌پول واریز شد',
    );
  }

  void _handleMissionTap(BankingMissionEntity m) {
    if (m.isClaimed) return;
    final s = widget.snapshot;
    if (m.isCompleted) {
      final nextList = s.missions
          .map((BankingMissionEntity x) => x.id == m.id ? x.copyWith(isClaimed: true) : x)
          .toList();
      widget.onClaimRewardAmount?.call(m.rewardAfn, 'پاداش چالش: ${m.titleDari}');
      widget.onUpdateSnapshot?.call(s.copyWith(missions: nextList));
      _showToast(
        '+${AfghanDariFormatters.toDariDigits(m.rewardAfn.toString())} افغانی بابت «${m.titleDari}» واریز شد',
      );
      return;
    }

    final nextList = s.missions
        .map((BankingMissionEntity x) => x.id == m.id ? x.copyWith(isCompleted: true) : x)
        .toList();
    widget.onUpdateSnapshot?.call(s.copyWith(missions: nextList));

    if (m.id == 'kyc_verify') {
      widget.onOpenKycFlow?.call();
    } else if (m.id == 'first_send') {
      widget.onOpenSend?.call();
    } else if (m.id == 'mobile_topup' || m.id == 'breshna_bill') {
      widget.onNavigateToServices?.call();
    } else if (m.id == 'qr_payment') {
      widget.onOpenScanner?.call();
    }
  }

  void _handleOpenMysteryBox() {
    if (_mysteryBoxOpenedToday) {
      _showToast('صندوقچه شانس امروز باز شده است؛ فردا دوباره امتحان کنید');
      return;
    }
    final metrics = _computeMetrics();
    final drop = _engine.openMysteryVault(
      streakDays: widget.snapshot.streakDays,
      completedMissions: metrics.completedMissionsCount,
      seedIndex: _mysterySeed,
    );
    setState(() {
      _mysteryBoxOpenedToday = true;
      _mysterySeed++;
    });
    widget.onClaimRewardAmount?.call(drop.rewardAfn, drop.rarityTitleDari);
    widget.onUpdateSnapshot?.call(
      widget.snapshot.copyWith(
        streakClaimedAfn: widget.snapshot.streakClaimedAfn + drop.rewardAfn,
      ),
    );

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 26),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.pistachioFill, width: 1.5),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 30,
                      color: p.pistachioInk,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  drop.rarityTitleDari,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _signedPlusAfn(drop.rewardAfn),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    color: p.pistachioInk,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  drop.messageDari,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                PBankPrimaryPillButton(
                  height: 52,
                  usePistachio: true,
                  label: 'عالی، دریافت شد',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openShieldSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: p.pistachioSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.verified_user_outlined,
                              size: 20,
                              color: p.pistachioInk,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'سپر محافظ پیوستگی',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  'فعال و رایگان برای حساب شما',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: p.pistachioInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    PBankCircleIconButton(
                      size: 38,
                      backgroundColor: p.subtle,
                      onTap: () => Navigator.of(ctx).pop(),
                      child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'اگر به دلیل قطع اینترنت یا مشغله یک روز نتوانید حضور خود را ثبت کنید، سپر محافظ به‌صورت خودکار زنجیره ۷ روزه شما را حفظ می‌کند تا هیچ پاداشی از دست نرود.',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13,
                    height: 1.6,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                PBankPrimaryPillButton(
                  height: 50,
                  usePistachio: true,
                  label: 'متوجه شدم',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPioneerTiersSheet() {
    final metrics = _computeMetrics();
    widget.onGuideOpenChanged?.call(true);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'سطوح پیشگام و چرخه π',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            'امتیاز فعلی شما: ${AfghanDariFormatters.toDariDigits(metrics.pioneerPoints.toString())} امتیاز',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PBankCircleIconButton(
                      size: 38,
                      backgroundColor: p.subtle,
                      onTap: () => Navigator.of(ctx).pop(),
                      child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < EvaluateRewardsVaultUseCase.pioneerTiers.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  Builder(
                    builder: (_) {
                      final tier = EvaluateRewardsVaultUseCase.pioneerTiers[i];
                      final isCurrent = tier.id == metrics.tierId;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isCurrent ? p.pistachioSoft : p.subtle,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isCurrent ? p.pistachioInk.withValues(alpha: 0.45) : p.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Flexible(
                                        child: Text(
                                          tier.titleDari,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (isCurrent) ...<Widget>[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.pistachioFill,
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            'سطح فعلی',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: p.pistachioOnFill,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Text(
                                  '${tier.cashbackRateDari} کش‌بک',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: p.pistachioInk,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tier.breshnaPerkDari,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tier.summaryPerkDari,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                color: p.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 14),
                PBankPrimaryPillButton(
                  height: 50,
                  usePistachio: true,
                  label: 'بستن',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() => widget.onGuideOpenChanged?.call(false));
  }

  IconData _missionIcon(BankingMissionEntity mission) {
    if (mission.id == 'mobile_topup') return Icons.sim_card_rounded;
    if (mission.id == 'breshna_bill') return Icons.bolt_rounded;
    return switch (mission.category) {
      'security' => Icons.verified_user_outlined,
      'transfer' => Icons.send_rounded,
      'qr' => Icons.qr_code_scanner_rounded,
      _ => Icons.bolt_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final s = widget.snapshot;
    final metrics = _computeMetrics();

    final sanitized = widget.username.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '').toLowerCase();
    final codePrefix = (sanitized.isEmpty ? 'pioneer' : sanitized);
    final refCode =
        'PB-${codePrefix.substring(0, codePrefix.length.clamp(0, 5)).toUpperCase()}26';
    final referralLink = 't.me/PBankBot?start=$refCode';

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('rewards-hub-scroll'),
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
          children: <Widget>[
            // Toast Banner
            if (_toastMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF111512),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0x4DA8E66B)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: Color(0xFFA3E063),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _toastMessage!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFF3F5F2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 1. Minimal Top Bar: Title + Refined Pioneer Level Trigger
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Text(
                    'پاداش و کش‌بک',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.2,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: p.surface,
                  shape: StadiumBorder(
                    side: BorderSide(color: p.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('pioneer-tier-pill'),
                    onTap: _openPioneerTiersSheet,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.workspace_premium_rounded,
                            size: 15,
                            color: p.pistachioInk,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            metrics.tierNameFa,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Container(
                              width: 1,
                              height: 11,
                              color: p.border,
                            ),
                          ),
                          Text(
                            metrics.cashbackRateFa,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: p.pistachioInk,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            Icons.chevron_left_rounded,
                            size: 15,
                            color: p.textTertiary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 2. Sculpted Obsidian-Platinum Cashback Vault Hero Card
            PBankPlatinumCard(
              borderRadius: 26,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'خزانه کش‌بک دریافت‌شده',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF9EA9A1),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Text(
                                  AfghanDariFormatters.toDariDigits(
                                    metrics.totalEarnedAfn.toString(),
                                  ),
                                  style: const TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 36,
                                    height: 1.05,
                                    fontWeight: FontWeight.w900,
                                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                                    color: Color(0xFFF3F5F2),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                const Padding(
                                  padding: EdgeInsets.only(top: 6),
                                  child: Text(
                                    'افغانی',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFA6EE76),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              metrics.nextTierNameFa != null
                                  ? '${AfghanDariFormatters.toDariDigits(metrics.pointsToNextTier.toString())} امتیاز تا ${metrics.nextTierNameFa} (${AfghanDariFormatters.toDariDigits(metrics.pioneerPoints.toString())} امتیاز)'
                                  : 'بالاترین سطح فعال — ۳.۱۴٪ کش‌بک چرخه π',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF9EA9A1),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: _openPioneerTiersSheet,
                        behavior: HitTestBehavior.opaque,
                        child: PBankPulse314Rings(
                          size: 76,
                          onDarkSurface: true,
                          actionsProgress: (metrics.completedMissionsCount / 3.0).clamp(0.18, 1.0),
                          habitProgress: s.checkedInToday
                              ? 1.0
                              : ((s.streakDays / 7.0).clamp(0.14, 1.0)),
                          networkProgress:
                              ((metrics.rewardedReferralsCount + 1) / 4.0).clamp(0.22, 1.0),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: metrics.tierProgress,
                      minHeight: 5,
                      backgroundColor: const Color(0xFF232C26),
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFA6EE76)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Material(
                          color: const Color(0xFFA6EE76),
                          borderRadius: BorderRadius.circular(999),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: const Key('rewards-instant-claim-btn'),
                            onTap: metrics.totalInstantClaimableAfn > 0
                                ? () {
                                    final amt = metrics.totalInstantClaimableAfn;
                                    widget.onInstantClaim();
                                    _showToast(
                                      '${_signedPlusAfn(amt)} آنی به کیف‌پول واریز شد',
                                    );
                                  }
                                : _openPioneerTiersSheet,
                            child: SizedBox(
                              height: 46,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Icon(
                                      metrics.totalInstantClaimableAfn > 0
                                          ? Icons.bolt_rounded
                                          : Icons.workspace_premium_outlined,
                                      size: 17,
                                      color: const Color(0xFF0E1410),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        metrics.totalInstantClaimableAfn > 0
                                            ? 'دریافت ${_signedPlusAfn(metrics.totalInstantClaimableAfn)}'
                                            : 'سطوح پیشگام',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0E1410),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: const Color(0xFF1C241F),
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: _mysteryBoxOpenedToday
                                ? const Color(0xFF2E3832)
                                : const Color(0x52A6EE76),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const Key('rewards-mystery-box-btn'),
                          onTap: _handleOpenMysteryBox,
                          child: SizedBox(
                            height: 46,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    _mysteryBoxOpenedToday
                                        ? Icons.check_circle_outline_rounded
                                        : Icons.redeem_rounded,
                                    size: 17,
                                    color: const Color(0xFFA6EE76),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _mysteryBoxOpenedToday ? 'باز شد' : 'صندوقچه شانس',
                                    style: const TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFF3F5F2),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 3. Compact 7-Day Streak Bar (`حضور ۷ روزه`) + Streak Shield
            PBankSurfaceCard(
              borderRadius: 22,
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.local_fire_department_rounded,
                              size: 18,
                              color: p.pistachioInk,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'حضور ۷ روزه (${AfghanDariFormatters.toDariDigits(s.streakDays.toString())} از ۷)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _openShieldSheet,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 14,
                                  color: p.pistachioInk,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'سپر فعال',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.textSecondary,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_left_rounded,
                                  size: 14,
                                  color: p.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Stack(
                    alignment: Alignment.topCenter,
                    children: <Widget>[
                      Positioned(
                        top: 18,
                        left: 22,
                        right: 22,
                        child: Container(
                          height: 1.5,
                          color: p.border.withValues(alpha: 0.7),
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          for (final day in _weekDays)
                            Expanded(
                              child: Builder(
                                builder: (_) {
                                  final isDone = day.$1 <= s.streakDays;
                                  final isToday = !s.checkedInToday && day.$1 == s.streakDays + 1;
                                  final isDay7 = day.$1 == 7;
                                  return GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: isToday ? _handleDailyCheckIn : null,
                                    child: Column(
                                      children: <Widget>[
                                        Container(
                                          width: 36,
                                          height: 36,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isDone
                                                ? p.pistachioSoft
                                                : isToday
                                                    ? p.pistachioFill
                                                    : p.subtle,
                                            border: Border.all(
                                              color: isToday
                                                  ? p.pistachioInk.withValues(alpha: 0.45)
                                                  : isDone
                                                      ? p.pistachioInk.withValues(alpha: 0.25)
                                                      : p.border.withValues(alpha: 0.7),
                                              width: isToday ? 1.5 : 1.0,
                                            ),
                                          ),
                                          child: isDone
                                              ? Icon(
                                                  Icons.check_rounded,
                                                  size: 16,
                                                  color: p.pistachioInk,
                                                )
                                              : isDay7
                                                  ? Icon(
                                                      Icons.card_giftcard_rounded,
                                                      size: 15,
                                                      color: isToday
                                                          ? p.pistachioOnFill
                                                          : p.textSecondary,
                                                    )
                                                  : Directionality(
                                                      textDirection: TextDirection.ltr,
                                                      child: Text(
                                                        '+۲',
                                                        style: TextStyle(
                                                          fontFamily: 'Vazirmatn',
                                                          fontSize: 11,
                                                          height: 1.0,
                                                          fontWeight: FontWeight.w800,
                                                          color: isToday
                                                              ? p.pistachioOnFill
                                                              : p.textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          day.$2,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 11,
                                            fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                                            color: isToday ? p.textPrimary : p.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  if (!s.checkedInToday) ...<Widget>[
                    const SizedBox(height: 12),
                    Material(
                      color: p.pistachioSoft,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: p.pistachioInk.withValues(alpha: 0.2)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _handleDailyCheckIn,
                        child: SizedBox(
                          height: 44,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: p.pistachioInk,
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    'ثبت حضور امروز (${_signedPlusAfn(2)})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: p.pistachioInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      'حضور امروز با موفقیت ثبت شد · فردا برای ادامه زنجیره برگردید',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 4. 3-Segment Minimal Switcher: چالش‌ها | بوست کش‌بک | دعوت دوستان
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: p.subtle,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border.withValues(alpha: 0.75)),
              ),
              child: Row(
                children: <Widget>[
                  _buildSegmentTab(
                    key: const Key('rewards-tab-missions'),
                    p: p,
                    id: 'missions',
                    label: 'چالش‌ها',
                  ),
                  _buildSegmentTab(
                    key: const Key('rewards-tab-boosts'),
                    p: p,
                    id: 'boosts',
                    label: 'بوست کش‌بک',
                  ),
                  _buildSegmentTab(
                    key: const Key('rewards-tab-referrals'),
                    p: p,
                    id: 'referrals',
                    label: 'دعوت دوستان',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 5. Active Tab Content
            if (_activeTab == 'missions')
              _buildMissionsSection(p, s, metrics.completedMissionsCount)
            else if (_activeTab == 'boosts')
              _buildBoostsSection(p)
            else
              _buildReferralsSection(
                p: p,
                s: s,
                rewardedCount: metrics.rewardedReferralsCount,
                referralLink: referralLink,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentTab({
    required Key key,
    required PBankPalette p,
    required String id,
    required String label,
  }) {
    final active = _activeTab == id;
    return Expanded(
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _activeTab = id);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: active ? p.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: active && !p.isDark
                ? const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x0F0E1711),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: active ? p.textPrimary : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMissionsSection(
    PBankPalette p,
    RewardsSnapshotEntity s,
    int completedMissionsCount,
  ) {
    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'جایزه تکمیل ۵ چالش (${_signedPlusAfn(20)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      s.questBonusClaimed
                          ? 'دریافت شد'
                          : '${AfghanDariFormatters.toDariDigits(completedMissionsCount.toString())} از ۵',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: s.questBonusClaimed ? p.pistachioInk : p.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: (completedMissionsCount / 5.0).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: p.subtle,
                    valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < s.missions.length; i++) ...<Widget>[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
              ),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: s.missions[i].isClaimed ? null : () => _handleMissionTap(s.missions[i]),
                borderRadius: BorderRadius.circular(14),
                hoverColor: p.subtle.withValues(alpha: 0.55),
                splashColor: p.pistachioSoft.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          color: (s.missions[i].isClaimed || s.missions[i].isCompleted)
                              ? p.pistachioSoft
                              : p.subtle,
                        ),
                        child: Icon(
                          s.missions[i].isClaimed
                              ? Icons.check_rounded
                              : _missionIcon(s.missions[i]),
                          size: 19,
                          color: (s.missions[i].isClaimed || s.missions[i].isCompleted)
                              ? p.pistachioInk
                              : p.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              s.missions[i].titleDari,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.missions[i].subtitleDari,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (s.missions[i].isClaimed)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.check_circle_rounded,
                              size: 15,
                              color: p.pistachioInk,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _signedPlusAfn(s.missions[i].rewardAfn),
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.textTertiary,
                              ),
                            ),
                          ],
                        )
                      else if (s.missions[i].isCompleted)
                        Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.pistachioFill,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'دریافت ${_signedPlus(s.missions[i].rewardAfn)}',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: p.pistachioOnFill,
                            ),
                          ),
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              _signedPlusAfn(s.missions[i].rewardAfn),
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                                color: p.pistachioInk,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_left_rounded,
                              size: 16,
                              color: p.textTertiary,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBoostsSection(PBankPalette p) {
    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  'بوست‌های کش‌بک آنی این هفته',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${AfghanDariFormatters.toDariDigits(_activatedBoostIds.length.toString())} فعال',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            widget.isPremium
                ? 'با عضویت پریمیوم، می‌توانید هر ۳ بوست کش‌بک هفته را همزمان فعال نگه دارید.'
                : 'بوست دلخواه خود را قبل از پرداخت فعال کنید تا کش‌بک مستقیم به کیف‌پول برگردد.',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12,
              height: 1.55,
              color: p.textSecondary,
            ),
          ),
          if (widget.isPremium && _activatedBoostIds.length < EvaluateRewardsVaultUseCase.weeklyBoostOffers.length) ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    for (final b in EvaluateRewardsVaultUseCase.weeklyBoostOffers) {
                      _activatedBoostIds.add(b.id);
                    }
                  });
                  _showToast('هر ۳ بوست کش‌بک ویژه پریمیوم همزمان فعال شد');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: p.pistachioSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.pistachioInk.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.workspace_premium_rounded, size: 15, color: p.pistachioInk),
                      const SizedBox(width: 6),
                      Text(
                        'فعال‌سازی همزمان هر ۳ بوست پریمیوم',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: p.pistachioInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          for (var i = 0; i < EvaluateRewardsVaultUseCase.weeklyBoostOffers.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
            Builder(
              builder: (_) {
                final boost = EvaluateRewardsVaultUseCase.weeklyBoostOffers[i];
                final isActive = _activatedBoostIds.contains(boost.id);
                final icon = switch (boost.category) {
                  'telecom' => Icons.sim_card_rounded,
                  'breshna' => Icons.bolt_rounded,
                  _ => Icons.qr_code_scanner_rounded,
                };
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isActive ? p.pistachioSoft : p.subtle,
                          borderRadius: BorderRadius.circular(14),
                          border: isActive
                              ? Border.all(color: p.pistachioInk.withValues(alpha: 0.25))
                              : null,
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: isActive ? p.pistachioInk : p.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              boost.titleDari,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              boost.rateLabelDari.contains('٪')
                                  ? '${boost.rateLabelDari} — سقف ${AfghanDariFormatters.toDariDigits(boost.maxCashbackAfn.toString())} افغانی'
                                  : '${boost.rateLabelDari} نقدی مستقیم',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: p.pistachioInk,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              boost.subtitleDari,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                height: 1.45,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: isActive ? p.pistachioSoft : p.pistachioFill,
                        shape: StadiumBorder(
                          side: isActive
                              ? BorderSide(color: p.pistachioInk.withValues(alpha: 0.35))
                              : BorderSide.none,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: Key('toggle-boost-${boost.id}'),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              if (isActive) {
                                _activatedBoostIds.remove(boost.id);
                              } else {
                                _activatedBoostIds.add(boost.id);
                                _showToast('${boost.titleDari} (${boost.rateLabelDari}) فعال شد');
                              }
                            });
                          },
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 78, minHeight: 36),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  if (isActive) ...<Widget>[
                                    Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: p.pistachioInk,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    isActive ? 'فعال' : 'فعال‌سازی',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isActive ? p.pistachioInk : p.pistachioOnFill,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReferralsSection({
    required PBankPalette p,
    required RewardsSnapshotEntity s,
    required int rewardedCount,
    required String referralLink,
  }) {
    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  'دعوت ۵ دوست = ۱۰۰ افغانی نقدی',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${AfghanDariFormatters.toDariDigits(rewardedCount.toString())} از ۵ نفر',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (rewardedCount / 5.0).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: p.subtle,
              valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '۱۵ افغانی بابت اولین تراکنش هر دوست و ۲۵ افغانی جایزه تکمیل ۵ دعوت',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12,
              height: 1.5,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 14),

          // Copyable Referral Link Field
          Container(
            padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border.withValues(alpha: 0.8)),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.link_rounded, size: 17, color: p.textTertiary),
                const SizedBox(width: 8),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      referralLink,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: p.pistachioFill,
                  borderRadius: BorderRadius.circular(10),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: 'https://$referralLink'))
                          .catchError((_) {});
                      setState(() => _copied = true);
                      _showToast('لینک دعوت اختصاصی کپی شد');
                    },
                    child: SizedBox(
                      height: 36,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              _copied ? Icons.check_rounded : Icons.copy_rounded,
                              size: 14,
                              color: p.pistachioOnFill,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _copied ? 'کپی شد' : 'کپی لینک',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: p.pistachioOnFill,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (s.referrals.isEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: _buildReferralStep(
                    p: p,
                    stepNum: '۱',
                    title: 'ارسال لینک',
                    subtitle: 'از طریق تلگرام یا واتساپ',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildReferralStep(
                    p: p,
                    stepNum: '۲',
                    title: 'اولین تراکنش',
                    subtitle: 'دوستتان حساب بسازد',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildReferralStep(
                    p: p,
                    stepNum: '۳',
                    title: _signedPlusAfn(15),
                    subtitle: 'واریز آنی به کیف‌پول',
                  ),
                ),
              ],
            ),
          ] else ...<Widget>[
            const SizedBox(height: 10),
            for (var i = 0; i < s.referrals.length; i++) ...<Widget>[
              if (i > 0) Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.subtle,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        s.referrals[i].nameDari.characters.first,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            s.referrals[i].nameDari,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            s.referrals[i].status == 'rewarded'
                                ? 'پاداش ۱۵ افغانی واریز شد'
                                : s.referrals[i].status == 'ready'
                                    ? 'تراکنش اول انجام شد · آماده دریافت'
                                    : 'در انتظار اولین تراکنش',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (s.referrals[i].status == 'rewarded')
                      Text(
                        _signedPlusAfn(15),
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: p.pistachioInk,
                        ),
                      )
                    else if (s.referrals[i].status == 'ready')
                      Material(
                        color: p.pistachioFill,
                        borderRadius: BorderRadius.circular(999),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            final friend = s.referrals[i];
                            final nextRefs = s.referrals
                                .map(
                                  (ReferralFriendEntity r) =>
                                      r.id == friend.id ? r.copyWith(status: 'rewarded') : r,
                                )
                                .toList();
                            widget.onClaimRewardAmount?.call(
                              friend.rewardAfn,
                              'پاداش دعوت ${friend.nameDari}',
                            );
                            widget.onUpdateSnapshot?.call(s.copyWith(referrals: nextRefs));
                            _showToast(
                              '${_signedPlusAfn(15)} پاداش دعوت ${friend.nameDari} واریز شد',
                            );
                          },
                          child: SizedBox(
                            height: 36,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Center(
                                child: Text(
                                  'دریافت ${_signedPlus(15)}',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: p.pistachioOnFill,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      GestureDetector(
                        onTap: () {
                          final friend = s.referrals[i];
                          final nextRefs = s.referrals
                              .map(
                                (ReferralFriendEntity r) =>
                                    r.id == friend.id ? r.copyWith(status: 'ready') : r,
                              )
                              .toList();
                          widget.onUpdateSnapshot?.call(s.copyWith(referrals: nextRefs));
                          _showToast('${friend.nameDari} فعال شد — ۱۵ افغانی آماده دریافت است');
                        },
                        child: Text(
                          'پیگیری',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioInk,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildReferralStep({
    required PBankPalette p,
    required String stepNum,
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.pistachioSoft,
            shape: BoxShape.circle,
          ),
          child: Text(
            stepNum,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              height: 1.0,
              fontWeight: FontWeight.w800,
              color: p.pistachioInk,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 10.5,
            height: 1.35,
            color: p.textTertiary,
          ),
        ),
      ],
    );
  }
}
