import 'package:flutter/material.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// 1:1 Pixel-Exact Clone of `src/components/TelegramPremiumSheet.tsx`.
class PremiumSubscriptionSheet extends StatefulWidget {
  const PremiumSubscriptionSheet({
    super.key,
    required this.onActivateSixMonth,
    this.isActive = false,
    this.userDisplayName = 'یوسف معتمدی',
    this.username = 'yousef_af',
    this.userPhone = '0799 123 456',
    this.userAvatarAsset = '',
    this.beneficiaries = const <BeneficiaryEntity>[],
    this.currentSettings = const PremiumSettingsEntity(),
    this.onUpdateSettings,
    this.onSelectPlan,
    this.onGiftPremiumToContact,
  });

  final VoidCallback onActivateSixMonth;
  final bool isActive;
  final String userDisplayName;
  final String username;
  final String userPhone;
  final String userAvatarAsset;
  final List<BeneficiaryEntity> beneficiaries;
  final PremiumSettingsEntity currentSettings;
  final ValueChanged<PremiumSettingsEntity>? onUpdateSettings;
  final void Function(String planId, int priceAfn, String titleDari)? onSelectPlan;
  final void Function(BeneficiaryEntity contact, int priceAfn)? onGiftPremiumToContact;

  @override
  State<PremiumSubscriptionSheet> createState() => _PremiumSubscriptionSheetState();
}

class _PremiumSubscriptionSheetState extends State<PremiumSubscriptionSheet> {
  late PremiumSettingsEntity _settings = widget.currentSettings;
  late String _selectedPlanId = widget.currentSettings.activePlanId;
  late bool _isSubscribed = widget.isActive;
  String? _expandedKey;
  String _activationBanner = '';
  String _voiceDemoBanner = '';
  String _giftBanner = '';

  static const List<({
    String id,
    String durationTitle,
    int months,
    int totalAfn,
    int anchorAfn,
    int monthlyEqAfn,
    int discountPct,
    bool isHero,
  })> _plans = <({
    String id,
    String durationTitle,
    int months,
    int totalAfn,
    int anchorAfn,
    int monthlyEqAfn,
    int discountPct,
    bool isHero,
  })>[
    (
      id: 'semiannual',
      durationTitle: '۶ ماهه',
      months: 6,
      totalAfn: 590,
      anchorAfn: 1320,
      monthlyEqAfn: 98,
      discountPct: 55,
      isHero: true,
    ),
    (
      id: 'quarterly',
      durationTitle: '۳ ماهه',
      months: 3,
      totalAfn: 490,
      anchorAfn: 660,
      monthlyEqAfn: 163,
      discountPct: 26,
      isHero: false,
    ),
    (
      id: 'monthly',
      durationTitle: '۱ ماهه',
      months: 1,
      totalAfn: 220,
      anchorAfn: 220,
      monthlyEqAfn: 220,
      discountPct: 0,
      isHero: false,
    ),
  ];

  void _patch(PremiumSettingsEntity next) {
    setState(() => _settings = next);
    widget.onUpdateSettings?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final selectedPlan = _plans.firstWhere(
      (pl) => pl.id == _selectedPlanId,
      orElse: () => _plans.first,
    );

    const features = <(String, String, String, IconData)>[
      (
        'blue_tick',
        'تیک آبی رسمی پیشگام',
        'نشان اعتبار رسمی کنار نام شما در خانه، انتقال پول و رسیدها',
        Icons.verified_rounded,
      ),
      (
        'aura_glow',
        'پرتاب نور و هاله درخشان دور عکس پروفایل',
        'حلقه نورانی طلایی، لاجوردی یا زمرد دور عکس شما و مخاطبین',
        Icons.auto_awesome_outlined,
      ),
      (
        'ghost_mode',
        'مشاهده آنلاین بودن دیگران در حالت مخفی',
        'مخفی ماندن بازدید شما همراه با مشاهده آنلاین بودن مخاطبین',
        Icons.visibility_outlined,
      ),
      (
        'read_receipt',
        'دو تیک مشاهده رسید توسط گیرنده',
        'ثبت ساعت دقیق باز شدن رسید توسط گیرنده برای شفافیت معاملات',
        Icons.done_all_rounded,
      ),
      (
        'golden_receipt',
        'رسید تراکنش سلطنتی و طلایی',
        'صدور رسید رسمی متالیک با نشان تیک آبی و گواهی مشاهده گیرنده',
        Icons.workspace_premium_outlined,
      ),
      (
        'phone_privacy',
        'مخفی‌سازی شماره موبایل در رسید غریبه‌ها',
        'نمایش شماره به‌صورت محرمانه (۰۷۹۹ ••• •••) در پرداخت به ناشناس',
        Icons.shield_outlined,
      ),
      (
        'voice_announcer',
        'سخنگوی صوتی دری ویژه دکان‌داران',
        'اعلام صوتی مبلغ دریافتی با صدای بلند به زبان دری هنگام اسکن QR',
        Icons.volume_up_outlined,
      ),
      (
        'business_qr',
        'پروفایل کسب‌وکار و آدرس دکان روی کارت QR',
        'نمایش نام فروشگاه، آدرس و ساعت کاری با تیک آبی بالای کد QR',
        Icons.storefront_outlined,
      ),
      (
        'gift_friends',
        'هدیه دادن اشتراک پریمیوم به دوستان و خانواده',
        'فعال‌سازی فوری تیک آبی و هاله نورانی برای مخاطبین با هدیه اشتراک',
        Icons.card_giftcard_rounded,
      ),
    ];

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: p.border)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          // 1. Minimal Platinum Header (`TelegramPremiumSheet.tsx` lines 214–259)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: p.surface,
              border: Border(bottom: BorderSide(color: p.border)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Row(
                    children: <Widget>[
                      PremiumAvatarAura(
                        isPremium: true,
                        auraColorId: _settings.auraColorId,
                        sizePreset: 'sm',
                        showCornerBlueTick: true,
                        showOnlineDot: true,
                        isOnline: true,
                        cutoutBackgroundColor: p.surface,
                        child: UserAvatarRender(
                          avatarAsset: widget.userAvatarAsset,
                          fallbackName: widget.userDisplayName,
                          size: 40,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  'پی‌بانک پریمیوم',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const TelegramVerifiedBadgeSvg(size: 17),
                                if (_isSubscribed) ...<Widget>[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: p.pistachioSoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'فعال',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              '۹ قابلیت ویژه حساب‌های پیشگام',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: p.textSecondary,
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
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.close_rounded, size: 18, color: p.textPrimary),
                ),
              ],
            ),
          ),

          // 2. Scrollable Canvas
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: <Widget>[
                if (_activationBanner.isNotEmpty) ...<Widget>[
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.pistachioInk.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.check_rounded, size: 16, color: p.pistachioInk),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _activationBanner,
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
                ],

                // SECTION 1: 3-Row Decoy Plan Selector (`۶ ماهه`, `۳ ماهه`, `۱ ماهه`)
                PBankSurfaceCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: <Widget>[
                      for (var i = 0; i < _plans.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(height: 8),
                        Builder(
                          builder: (_) {
                            final pl = _plans[i];
                            final selected = pl.id == _selectedPlanId;
                            return InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => setState(() => _selectedPlanId = pl.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: selected ? p.pistachioSoft : p.subtle.withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: selected ? p.pistachioInk : p.border,
                                    width: selected ? 2 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Container(
                                          width: 20,
                                          height: 20,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: selected ? p.pistachioInk : Colors.transparent,
                                            border: Border.all(
                                              color: selected ? p.pistachioInk : p.textTertiary,
                                              width: 2,
                                            ),
                                          ),
                                          child: selected
                                              ? Icon(
                                                  Icons.check_rounded,
                                                  size: 13,
                                                  color: p.surface,
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 10),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Row(
                                              children: <Widget>[
                                                Text(
                                                  pl.durationTitle,
                                                  style: TextStyle(
                                                    fontFamily: 'Vazirmatn',
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: p.textPrimary,
                                                  ),
                                                ),
                                                if (pl.discountPct > 0) ...<Widget>[
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: pl.isHero
                                                          ? p.pistachioFill
                                                          : p.border,
                                                      borderRadius: BorderRadius.circular(999),
                                                    ),
                                                    child: Text(
                                                      '${AfghanDariFormatters.toDariDigits(pl.discountPct.toString())}٪ تخفیف',
                                                      style: TextStyle(
                                                        fontFamily: 'Vazirmatn',
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.w800,
                                                        color: pl.isHero
                                                            ? p.pistachioOnFill
                                                            : p.textSecondary,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            Text(
                                              pl.isHero
                                                  ? 'ماهی ۹۸ افغانی · ۳ ماه رایگان'
                                                  : pl.months == 3
                                                      ? 'ماهی ۱۶۳ افغانی'
                                                      : 'ماهی ۲۲۰ افغانی · بدون تخفیف',
                                              style: TextStyle(
                                                fontFamily: 'Vazirmatn',
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: pl.isHero
                                                    ? p.pistachioInk
                                                    : p.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: <Widget>[
                                        Text(
                                          '${AfghanDariFormatters.formatWebAfn(pl.totalAfn)} افغانی',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          pl.anchorAfn > pl.totalAfn
                                              ? '${AfghanDariFormatters.formatWebAfn(pl.anchorAfn)} افغانی'
                                              : 'تعرفه پایه',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            decoration: pl.anchorAfn > pl.totalAfn
                                                ? TextDecoration.lineThrough
                                                : null,
                                            color: p.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // SECTION 2: All 9 Capabilities
                PBankSurfaceCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'امکانات پی‌بانک پریمیوم',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            'لمس برای پیش‌نمایش',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.pistachioInk,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < features.length; i++) ...<Widget>[
                        if (i > 0) Divider(height: 1, color: p.border),
                        InkWell(
                          onTap: () => setState(
                            () => _expandedKey =
                                _expandedKey == features[i].$1 ? null : features[i].$1,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Column(
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: p.pistachioSoft,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Center(
                                        child: features[i].$1 == 'blue_tick'
                                            ? const TelegramVerifiedBadgeSvg(size: 20)
                                            : Icon(
                                                features[i].$4,
                                                size: 18,
                                                color: p.pistachioInk,
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            features[i].$2,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                              color: p.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            features[i].$3,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 12,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      _expandedKey == features[i].$1
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      size: 18,
                                      color: p.textSecondary,
                                    ),
                                  ],
                                ),
                                if (_expandedKey == features[i].$1) ...<Widget>[
                                  const SizedBox(height: 10),
                                  _buildExpandedDrawer(p, features[i].$1),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Sticky Thumb-Zone Footer (`فعال‌سازی اشتراک ...`)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            decoration: BoxDecoration(
              color: p.surface,
              border: Border(top: BorderSide(color: p.border)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: PBankPrimaryPillButton(
                height: 52,
                usePistachio: true,
                label: _isSubscribed
                    ? 'تمدید اشتراک ${selectedPlan.durationTitle} · ${AfghanDariFormatters.formatWebAfn(selectedPlan.totalAfn)} افغانی'
                    : 'فعال‌سازی اشتراک ${selectedPlan.durationTitle} · ${AfghanDariFormatters.formatWebAfn(selectedPlan.totalAfn)} افغانی',
                onPressed: () {
                  widget.onSelectPlan?.call(
                    selectedPlan.id,
                    selectedPlan.totalAfn,
                    'اشتراک پی‌بانک پریمیوم (${selectedPlan.durationTitle})',
                  );
                  setState(() {
                    _isSubscribed = true;
                    _activationBanner =
                        'اشتراک ${selectedPlan.durationTitle} با موفقیت فعال شد و تمامی ۹ قابلیت ویژه به حساب شما اضافه گردید.';
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedDrawer(PBankPalette p, String key) {
    if (key == 'aura_glow') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.canvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: <Widget>[
            for (final opt in const <(String, String)>[
              ('gold', 'طلایی'),
              ('telegram_blue', 'لاجوردی'),
              ('emerald', 'زمرد'),
            ]) ...<Widget>[
              if (opt.$1 != 'gold') const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _patch(_settings.copyWith(auraColorId: opt.$1)),
                  child: Container(
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _settings.auraColorId == opt.$1 ? p.pistachioSoft : p.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _settings.auraColorId == opt.$1 ? p.pistachioInk : p.border,
                      ),
                    ),
                    child: Text(
                      opt.$2,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _settings.auraColorId == opt.$1 ? p.pistachioInk : p.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (key == 'voice_announcer') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.canvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PBankPrimaryPillButton(
              height: 40,
              fontSize: 12.5,
              usePistachio: true,
              icon: Icons.volume_up_rounded,
              label: 'پخش نمونه صدای سخنگوی دری',
              onPressed: () => setState(
                () => _voiceDemoBanner =
                    'پی‌بانک بیزینس: مبلغ ۱,۵۰۰ افغانی از طرف احمد ولی قاسمی به حساب شما دریافت شد.',
              ),
            ),
            if (_voiceDemoBanner.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'در حال پخش: «$_voiceDemoBanner»',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (key == 'gift_friends' && widget.beneficiaries.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.canvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_giftBanner.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _giftBanner,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: p.pistachioInk,
                  ),
                ),
              ),
            for (final c in widget.beneficiaries.take(4))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      c.nameDari,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    InkWell(
                      onTap: _settings.premiumContactIds.contains(c.id)
                          ? null
                          : () {
                              widget.onGiftPremiumToContact?.call(c, 220);
                              final nextIds = <String>[..._settings.premiumContactIds, c.id];
                              setState(() {
                                _settings = _settings.copyWith(premiumContactIds: nextIds);
                                _giftBanner = 'اشتراک پریمیوم برای «${c.nameDari}» فعال شد.';
                              });
                            },
                      child: Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _settings.premiumContactIds.contains(c.id)
                              ? p.pistachioSoft
                              : p.pistachioFill,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _settings.premiumContactIds.contains(c.id)
                              ? 'دارای پریمیوم'
                              : 'هدیه (۲۲۰ افغانی)',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _settings.premiumContactIds.contains(c.id)
                                ? p.pistachioInk
                                : p.pistachioOnFill,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Text(
        'این قابلیت بلافاصله پس از فعال‌سازی روی حساب @${widget.username} روشن می‌شود.',
        style: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: p.pistachioInk,
        ),
      ),
    );
  }
}
