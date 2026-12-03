import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// 1:1 Pixel-Exact Clone of `src/components/MissionsTab.tsx` + `src/utils/missionsLogic.ts`.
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

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  String _activeView = 'missions'; // 'missions' | 'referrals'
  bool _copied = false;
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

  void _showToast(String msg) {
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
        (s.streakClaimedAfn * 1.5).floor().clamp(0, 28);

    final (tierId, tierName, cashback, nextName, toNext) = points >= 100
        ? ('gold', 'پیشگام طلایی', '۳.۱۴٪', null, 0)
        : points >= 45
            ? ('silver', 'پیشگام نقره‌ای', '۱.۵٪', 'پیشگام طلایی', 100 - points)
            : ('bronze', 'پیشگام برنزی', '۰.۵٪', 'پیشگام نقره‌ای', 45 - points);

    final allFiveClaimed = s.missions.every((BankingMissionEntity m) => m.isClaimed);
    final readyQuestBonus = (allFiveClaimed && !s.questBonusClaimed) ? 20 : 0;
    final readyRefBonus = (rewardedRefs.length >= 5 && !s.referralMilestoneClaimed) ? 25 : 0;
    final readyDaily = s.checkedInToday ? 0 : 2;
    final instantVault = readyMissionAfn + readyRefAfn + readyQuestBonus + readyRefBonus + readyDaily;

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
      '+۲ افغانی پاداش حضور روز ${AfghanDariFormatters.toDariDigits(nextDay.toString())} واریز شد',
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
      _showToast('+${AfghanDariFormatters.toDariDigits(m.rewardAfn.toString())} افغانی به کیف‌پول واریز شد');
      return;
    }

    // Mark action completed & navigate to corresponding flow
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
                    Row(
                      children: <Widget>[
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: p.pistachioSoft, shape: BoxShape.circle),
                          child: Icon(Icons.verified_user_outlined, size: 20, color: p.pistachioInk),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'سپر محافظ پیوستگی',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              'فعال و رایگان برای حساب شما',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: p.pistachioInk,
                              ),
                            ),
                          ],
                        ),
                      ],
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
                  'اگر به دلیل قطع اینترنت یا مشغله یک روز نتوانید حضور خود را ثبت کنید، سپر محافظ به‌صورت خودکار رکورد ۷ روزه شما را حفظ می‌کند تا هیچ پاداشی از دست نرود.',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13.5,
                    height: 1.6,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                PBankPrimaryPillButton(
                  height: 52,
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
        const tiers = <(String, String, String, String, String)>[
          (
            'bronze',
            'پیشگام برنزی',
            '۰.۵٪',
            '۰ تا ۴۴ امتیاز · بل برق برشنا: معمولی',
            'فعالسازی کیف‌پول و ۰.۵٪ پاداش خرید کریدت',
          ),
          (
            'silver',
            'پیشگام نقره‌ای',
            '۱.۵٪',
            '۴۵ تا ۹۹ امتیاز · بل برق برشنا: ۵۰٪ تخفیف',
            '۱.۵٪ پاداش نقدی کریدت و اولویت تسویه حساب',
          ),
          (
            'gold',
            'پیشگام طلایی',
            '۳.۱۴٪',
            '۱۰۰+ امتیاز · بل برق برشنا: رایگان (۰ ؋)',
            '۳.۱۴٪ پاداش ویژه ماهانه و کارمزد صفر بل برق برشنا',
          ),
        ];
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'سطوح پیشگام و چرخه π',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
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
                    PBankCircleIconButton(
                      size: 38,
                      backgroundColor: p.subtle,
                      onTap: () => Navigator.of(ctx).pop(),
                      child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // 3-1-4 Pulse Summary Strip
                Row(
                  children: <Widget>[
                    for (final ring in <(String, String)>[
                      (
                        'تراکنش',
                        '${AfghanDariFormatters.toDariDigits(metrics.completedMissionsCount.clamp(0, 3).toString())} از ۳ تکمیل'
                      ),
                      ('حضور', widget.snapshot.checkedInToday ? 'امروز ثبت شد' : 'آماده ثبت'),
                      ('دعوت', '۲ از ۴ فعال'),
                    ]) ...<Widget>[
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.subtle,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: <Widget>[
                              Text(
                                ring.$1,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: p.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                ring.$2,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.pistachioInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < tiers.length; i++) ...<Widget>[
                  if (i > 0) Divider(height: 1, color: p.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Text(
                                  tiers[i].$2,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                if (tiers[i].$1 == metrics.tierId) ...<Widget>[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.pistachioSoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'سطح فعلی',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              '${tiers[i].$3} پاداش',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: p.pistachioInk,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tiers[i].$4,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
                        ),
                        Text(
                          tiers[i].$5,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.pistachioInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'مجموع پاداش نقدی فصل اول',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      Text(
                        '۱۶۴ افغانی',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                PBankPrimaryPillButton(
                  height: 52,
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

  IconData _missionIcon(String category) => switch (category) {
        'security' => Icons.verified_user_outlined,
        'transfer' => Icons.send_rounded,
        'qr' => Icons.qr_code_rounded,
        _ => Icons.bolt_rounded,
      };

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
        child: CustomScrollView(
          slivers: <Widget>[
            // ==================== TOP PLATINUM CANVAS (`MissionsTab.tsx` lines 357–569) ====================
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (_toastMessage != null) ...<Widget>[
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
                                style: const TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFF3F5F2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 1. Hero Reward Balance
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              InkWell(
                                onTap: _openPioneerTiersSheet,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Text(
                                        metrics.tierNameFa,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        ' · ${metrics.cashbackRateFa} پاداش',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: p.pistachioInk,
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 16,
                                        color: p.textTertiary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: <Widget>[
                                    Directionality(
                                      textDirection: TextDirection.rtl,
                                      child: Text(
                                        'افغانی',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          color: p.pistachioInk,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      AfghanDariFormatters.toDariDigits(
                                        metrics.totalEarnedAfn.toString(),
                                      ),
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 44,
                                        height: 1.0,
                                        fontWeight: FontWeight.w900,
                                        color: p.textPrimary,
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                metrics.nextTierNameFa != null
                                    ? '${AfghanDariFormatters.toDariDigits(metrics.pointsToNextTier.toString())} امتیاز تا ${metrics.nextTierNameFa} · مانده فصل ${AfghanDariFormatters.toDariDigits(metrics.remainingSeasonAfn.toString())} ؋'
                                    : 'بالاترین سطح پیشگام · سقف ۳.۱۴٪ پاداش فعال است',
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
                          tooltip: 'سطوح پیشگام و فرمول پاداش',
                          onTap: _openPioneerTiersSheet,
                          child: Icon(
                            Icons.workspace_premium_outlined,
                            size: 20,
                            color: p.pistachioInk,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 2. Dual Pill Actions (`دریافت +... ؋` / `سطوح پیشگام` + `دعوت دوستان`)
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: metrics.totalInstantClaimableAfn > 0
                              ? PBankPrimaryPillButton(
                                  height: 52,
                                  usePistachio: true,
                                  icon: Icons.auto_awesome_outlined,
                                  label:
                                      'دریافت +${AfghanDariFormatters.toDariDigits(metrics.totalInstantClaimableAfn.toString())} ؋',
                                  onPressed: () {
                                    final amt = metrics.totalInstantClaimableAfn;
                                    widget.onInstantClaim();
                                    _showToast(
                                      '+${AfghanDariFormatters.toDariDigits(amt.toString())} افغانی به موجودی کیف‌پول واریز شد',
                                    );
                                  },
                                )
                              : PBankPrimaryPillButton(
                                  height: 52,
                                  usePistachio: true,
                                  icon: Icons.workspace_premium_outlined,
                                  label: 'سطوح پیشگام',
                                  onPressed: _openPioneerTiersSheet,
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: false,
                            icon: Icons.share_outlined,
                            label: 'دعوت دوستان',
                            onPressed: () => setState(
                              () => _activeView =
                                  _activeView == 'referrals' ? 'missions' : 'referrals',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 3. Ultra-Clean 7-Day Daily Pulse Card
                    PBankSurfaceCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.local_fire_department_outlined,
                                        size: 18,
                                        color: p.pistachioInk,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'حضور ۷ روزه ',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        '(${AfghanDariFormatters.toDariDigits(s.streakDays.toString())} از ۷)',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      GestureDetector(
                                        onTap: _openShieldSheet,
                                        child: Row(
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
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: p.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!s.checkedInToday) ...<Widget>[
                                        const SizedBox(width: 10),
                                        GestureDetector(
                                          onTap: _handleDailyCheckIn,
                                          child: Text(
                                            'ثبت (+۲ ؋)',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: p.pistachioInk,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              for (final day in _weekDays)
                                Builder(
                                  builder: (_) {
                                    final isDone = day.$1 <= s.streakDays;
                                    final isToday = !s.checkedInToday && day.$1 == s.streakDays + 1;
                                    final isDay7 = day.$1 == 7;
                                    return GestureDetector(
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
                                                        size: 16,
                                                        color: isToday
                                                            ? p.pistachioOnFill
                                                            : p.textTertiary,
                                                      )
                                                    : Directionality(
                                                        textDirection: TextDirection.ltr,
                                                        child: Text(
                                                          '+۲',
                                                          style: TextStyle(
                                                            fontFamily: 'Vazirmatn',
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.w900,
                                                            color: isToday
                                                                ? p.pistachioOnFill
                                                                : p.textTertiary,
                                                          ),
                                                        ),
                                                      ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            day.$2,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: isToday ? p.textPrimary : p.textTertiary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ==================== BOTTOM WHITE HAIRLINE SHEET (`MissionsTab.tsx` lines 572–855) ====================
            SliverFillRemaining(
              hasScrollBody: false,
              child: Material(
                color: p.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  side: BorderSide(color: p.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Clean Pill Segmented Switcher (`چالش‌ها ۵۰ ؋` | `دعوت دوستان ۱۰۰ ؋`)
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _activeView = 'missions'),
                                child: Container(
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _activeView == 'missions'
                                        ? p.surface
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Text(
                                            'چالش‌ها ',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: _activeView == 'missions'
                                                  ? p.textPrimary
                                                  : p.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            '۵۰ ؋',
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
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _activeView = 'referrals'),
                                child: Container(
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _activeView == 'referrals'
                                        ? p.surface
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Text(
                                            'دعوت دوستان ',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: _activeView == 'referrals'
                                                  ? p.textPrimary
                                                  : p.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            '۱۰۰ ؋',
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
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (_activeView == 'missions') ...<Widget>[
                        // Quiet Linear Milestone Bar
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'جایزه تکمیل ۵ چالش (+۲۰ ؋)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              s.questBonusClaimed
                                  ? 'دریافت شد ✓'
                                  : '${AfghanDariFormatters.toDariDigits(metrics.completedMissionsCount.toString())} از ۵',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: s.questBonusClaimed ? p.pistachioInk : p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: (metrics.completedMissionsCount / 5.0).clamp(0.08, 1.0),
                            minHeight: 6,
                            backgroundColor: p.subtle,
                            valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // 5 Hairline Quest Rows
                        for (var i = 0; i < s.missions.length; i++) ...<Widget>[
                          if (i > 0) Divider(height: 1, color: p.border),
                          InkWell(
                            onTap: s.missions[i].isClaimed
                                ? null
                                : () => _handleMissionTap(s.missions[i]),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: (s.missions[i].isClaimed || s.missions[i].isCompleted)
                                          ? p.pistachioSoft
                                          : p.subtle,
                                    ),
                                    child: Icon(
                                      s.missions[i].isClaimed
                                          ? Icons.check_rounded
                                          : _missionIcon(s.missions[i].category),
                                      size: 20,
                                      color: (s.missions[i].isClaimed || s.missions[i].isCompleted)
                                          ? p.pistachioInk
                                          : p.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          s.missions[i].titleDari,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          s.missions[i].subtitleDari,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 12.5,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (s.missions[i].isClaimed)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Icon(Icons.check_rounded, size: 15, color: p.pistachioInk),
                                        const SizedBox(width: 4),
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            '+${AfghanDariFormatters.toDariDigits(s.missions[i].rewardAfn.toString())} ؋',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: p.textTertiary,
                                            ),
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
                                        'دریافت +${AfghanDariFormatters.toDariDigits(s.missions[i].rewardAfn.toString())} ؋',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: p.pistachioOnFill,
                                        ),
                                      ),
                                    )
                                  else
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            '+${AfghanDariFormatters.toDariDigits(s.missions[i].rewardAfn.toString())} ؋',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              color: p.pistachioInk,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: p.textTertiary,
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ] else ...<Widget>[
                        // VIEW B: Referral Network
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              'دعوت ۵ دوست = ۱۰۰ افغانی نقدی',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              '${AfghanDariFormatters.toDariDigits(metrics.rewardedReferralsCount.toString())} از ۵ نفر',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: (metrics.rewardedReferralsCount / 5.0).clamp(0.10, 1.0),
                            minHeight: 6,
                            backgroundColor: p.subtle,
                            valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '۱۵ افغانی بابت اولین تراکنش هر دوست + ۲۵ افغانی جایزه تکمیل ۵ دعوت',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Copyable Referral Link Pill
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.subtle,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      referralLink,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: 'https://$referralLink'));
                                  setState(() => _copied = true);
                                  _showToast('لینک دعوت کپی شد');
                                },
                                child: Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.surface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    _copied ? 'کپی شد' : 'کپی',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: 'https://$referralLink'));
                                  _showToast('لینک دعوت برای ارسال در تلگرام کپی شد');
                                },
                                child: Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.pistachioFill,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'ارسال',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: p.pistachioOnFill,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Friends List
                        if (s.referrals.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                            decoration: BoxDecoration(
                              color: p.subtle,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              children: <Widget>[
                                Icon(Icons.group_add_outlined, size: 28, color: p.pistachioInk),
                                const SizedBox(height: 8),
                                Text(
                                  'هنوز دوستی دعوت نشده است',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'لینک اختصاصی بالا را برای دوستانتان بفرستید؛ با اولین تراکنش هر دوست، ۱۵ افغانی هدیه مستقیم به حسابتان واریز می‌شود.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12.5,
                                    height: 1.55,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        for (var i = 0; i < s.referrals.length; i++) ...<Widget>[
                          if (i > 0) Divider(height: 1, color: p.border),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 44,
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.subtle,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    s.referrals[i].nameDari.characters.first,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        s.referrals[i].nameDari,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 15,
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
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (s.referrals[i].status == 'rewarded')
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      '+۱۵ ؋ ✓',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  )
                                else if (s.referrals[i].status == 'ready')
                                  InkWell(
                                    onTap: () {
                                      final friend = s.referrals[i];
                                      final nextRefs = s.referrals
                                          .map(
                                            (ReferralFriendEntity r) => r.id == friend.id
                                                ? r.copyWith(status: 'rewarded')
                                                : r,
                                          )
                                          .toList();
                                      widget.onClaimRewardAmount?.call(
                                        friend.rewardAfn,
                                        'پاداش دعوت ${friend.nameDari}',
                                      );
                                      widget.onUpdateSnapshot?.call(s.copyWith(referrals: nextRefs));
                                      _showToast(
                                        '+۱۵ افغانی پاداش دعوت ${friend.nameDari} واریز شد',
                                      );
                                    },
                                    child: Container(
                                      height: 36,
                                      padding: const EdgeInsets.symmetric(horizontal: 13),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: p.pistachioFill,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'دریافت +۱۵ ؋',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: p.pistachioOnFill,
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
                                      _showToast(
                                        '${friend.nameDari} فعال شد — ۱۵ افغانی آماده دریافت است',
                                      );
                                    },
                                    child: Text(
                                      'پیگیری',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13,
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
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
