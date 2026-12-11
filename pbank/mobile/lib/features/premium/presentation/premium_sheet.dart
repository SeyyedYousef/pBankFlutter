import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/premium_plan_usecase.dart';

/// 2026 Private-Banking PBank Premium Hub (`پی‌بانک پریمیوم`):
/// 1. Living Metallic Aura Showcase (`طلایی` | `زمرد` | `لاجورد` | `ابسیدین`)
/// 2. Interactive Special Receipt Studio with live **Sender vs Non-Premium Recipient** toggle
///    showing exactly how a non-premium recipient sees your special receipt + seal + gift envelope + viral invite
/// 3. Unified 3-Plan Selector (199 AFN Monthly / 890 AFN 6-Month / 1,490 AFN Yearly)
/// 4. Nubank-Style Loyalty Renewal Waiver Progress Card (50% off / Free renewal via monthly volume)
/// 5. Banking-First VIP Controls & Official Stamped Monthly Financial Statement sheet
/// 6. Gift Premium to Contacts with distinct per-contact Living Aura
class PremiumSubscriptionSheet extends StatefulWidget {
  const PremiumSubscriptionSheet({
    super.key,
    required this.isActive,
    required this.onActivateSixMonth,
    this.userDisplayName = 'یوسف احمدی',
    this.username = 'yousef_af',
    this.userPhone = '0799 240 812',
    this.userAvatarAsset = '',
    this.beneficiaries = const <BeneficiaryEntity>[],
    this.transactions = const <TransactionRecordEntity>[],
    this.walletBalanceAfn = 0,
    this.currentSettings = const PremiumSettingsEntity(),
    this.onUpdateSettings,
    this.onSelectPlan,
    this.onGiftPremiumToContact,
    this.onReserveShortAlias,
  });

  final bool isActive;
  final VoidCallback onActivateSixMonth;
  final String userDisplayName;
  final String username;
  final String userPhone;
  final String userAvatarAsset;
  final List<BeneficiaryEntity> beneficiaries;
  final List<TransactionRecordEntity> transactions;
  final int walletBalanceAfn;
  final PremiumSettingsEntity currentSettings;
  final ValueChanged<PremiumSettingsEntity>? onUpdateSettings;
  final void Function(String planId, int priceAfn, String titleDari)? onSelectPlan;
  final bool Function(BeneficiaryEntity contact, int priceAfn)? onGiftPremiumToContact;
  final ValueChanged<String>? onReserveShortAlias;

  @override
  State<PremiumSubscriptionSheet> createState() => _PremiumSubscriptionSheetState();
}

class _PremiumSubscriptionSheetState extends State<PremiumSubscriptionSheet> {
  static const EvaluatePremiumLoyaltyWaiverUseCase _loyaltyEngine =
      EvaluatePremiumLoyaltyWaiverUseCase();
  static const BuildPremiumStatementUseCase _statementBuilder =
      BuildPremiumStatementUseCase();
  static const ValidateCustomPBankAliasUseCase _aliasValidator =
      ValidateCustomPBankAliasUseCase();

  late String _selectedPlanId;
  late PremiumSettingsEntity _settings;
  bool _previewAsStandardRecipient = true;
  bool _previewWithGiftEnvelope = true;
  bool _giftedContactIdToast = false;
  String? _statusMessage;
  Timer? _statusTimer;
  late final TextEditingController _shortAliasCtrl;
  String _activeReservedAlias = '';

  @override
  void initState() {
    super.initState();
    _settings = widget.currentSettings;
    _selectedPlanId = widget.currentSettings.activePlanId.isNotEmpty
        ? widget.currentSettings.activePlanId
        : PremiumTierPlan.sixMonth.id;
    _activeReservedAlias = widget.username.trim().replaceFirst(RegExp(r'^@'), '');
    _shortAliasCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _shortAliasCtrl.dispose();
    super.dispose();
  }

  void _updateSettings(PremiumSettingsEntity next) {
    setState(() => _settings = next);
    widget.onUpdateSettings?.call(next);
  }

  void _showStatus(String msg) {
    _statusTimer?.cancel();
    setState(() => _statusMessage = msg);
    _statusTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _statusMessage == msg) {
        setState(() => _statusMessage = null);
      }
    });
  }

  PremiumTierPlan get _selectedPlan => PremiumTierPlan.fromId(_selectedPlanId);

  void _handleActivatePlan() {
    HapticFeedback.mediumImpact();
    final plan = _selectedPlan;
    if (widget.onSelectPlan != null) {
      if (widget.walletBalanceAfn < plan.priceAfn && !widget.isActive) {
        _showStatus(
          'موجودی فعلی برای دوره ${plan.durationTitleDari} (${AfghanDariFormatters.formatWebAfn(plan.priceAfn)} افغانی) کافی نیست. ابتدا حساب خود را شارژ کنید.',
        );
        return;
      }
      widget.onSelectPlan!(
        plan.id,
        plan.priceAfn,
        'پی‌بانک پریمیوم (${plan.durationTitleDari})',
      );
      _showStatus('اشتراک ${plan.durationTitleDari} پی‌بانک پریمیوم با موفقیت فعال شد.');
      return;
    }
    widget.onActivateSixMonth();
  }

  void _openOfficialStatementSheet(PBankPalette p) {
    final report = _statementBuilder.build(
      transactions: widget.transactions,
      accountIban: widget.username,
    );
    final visuals = PremiumReceiptThemeVisuals.of(_settings.receiptThemeId);
    var copiedCode = false;
    final categoryRows = <(String, int)>[
      if (report.p2pTotalAfn > 0) ('انتقالات و واریزها', report.p2pTotalAfn),
      if (report.utilitiesTotalAfn > 0) ('بل برق و کریدت موبایل', report.utilitiesTotalAfn),
      if (report.rewardsTotalAfn > 0) ('پاداش‌ها و کش‌بک', report.rewardsTotalAfn),
    ];
    final totalCategorized = categoryRows.fold<int>(0, (int s, (String, int) e) => s + e.$2);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return StatefulBuilder(
          builder: (BuildContext _, StateSetter setSheetState) {
            return Container(
              key: const Key('premium_official_statement_sheet'),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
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
                          Flexible(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.description_outlined,
                                  size: 20,
                                  color: p.pistachioInk,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'صورت‌حساب رسمی مهرشده ماهانه',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PBankCircleIconButton(
                            size: 38,
                            backgroundColor: p.subtle,
                            onTap: () => Navigator.of(sheetCtx).pop(),
                            child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: visuals.gradient,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: visuals.borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Text(
                                  'صورت‌حساب ماه جاری پی‌بانک',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: visuals.accentColor,
                                  ),
                                ),
                                const TelegramVerifiedBadgeSvg(size: 16),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.userDisplayName,
                              style: const TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFF3F5F2),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'تعداد تراکنش ثبت‌شده: ${AfghanDariFormatters.toDariDigits(report.transactionCount.toString())} مورد',
                              style: const TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                color: Color(0xBFCCD6CF),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _statementMetricTile(
                                    label: 'ورودی کل',
                                    value:
                                        '${AfghanDariFormatters.formatWebAfn(report.totalInboundAfn)} ؋',
                                    color: visuals.secondaryAccentColor,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _statementMetricTile(
                                    label: 'خروجی کل',
                                    value:
                                        '${AfghanDariFormatters.formatWebAfn(report.totalOutboundAfn)} ؋',
                                    color: visuals.accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      PBankSurfaceCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              'تفکیک مخارج و جریان مالی',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (categoryRows.isEmpty)
                              Text(
                                'هنوز تراکنش ثبت‌شده‌ای برای این دوره وجود ندارد. پس از اولین پرداخت، تفکیک دسته‌بندی مخارج شما به‌صورت خودکار اینجا آماده می‌شود.',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  height: 1.55,
                                  color: p.textSecondary,
                                ),
                              )
                            else
                              for (var i = 0; i < categoryRows.length; i++) ...<Widget>[
                                if (i > 0) const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Text(
                                      categoryRows[i].$1,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${AfghanDariFormatters.formatWebAfn(categoryRows[i].$2)} افغانی (${AfghanDariFormatters.toDariDigits(((categoryRows[i].$2 * 100) ~/ (totalCategorized == 0 ? 1 : totalCategorized)).toString())}٪)',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.pistachioInk,
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    'کد اصالت سند (Verhoeff D5)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(text: report.certificateHash),
                                    );
                                    setSheetState(() => copiedCode = true);
                                  },
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          report.certificateHash,
                                          style: TextStyle(
                                            fontFamily: 'JetBrainsMono',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: p.pistachioInk,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        copiedCode ? Icons.check_rounded : Icons.copy_rounded,
                                        size: 15,
                                        color: p.pistachioInk,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (report.merkleRootHex.isNotEmpty) ...<Widget>[
                              Divider(height: 16, color: p.border),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      'ریشه درخت مرکل (SHA-256)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      '${report.merkleRootHex.substring(0, 12)}…',
                                      key: const Key('statement_merkle_root_text'),
                                      style: TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            Divider(height: 16, color: p.border),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Icon(
                                  report.benfordConforming
                                      ? Icons.verified_user_rounded
                                      : Icons.warning_amber_rounded,
                                  size: 16,
                                  color: report.benfordConforming
                                      ? p.pistachioInk
                                      : const Color(0xFFD97706),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    report.benfordStatusDari,
                                    key: const Key('statement_benford_status_text'),
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 11.5,
                                      height: 1.45,
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      PBankPrimaryPillButton(
                        height: 50,
                        usePistachio: true,
                        icon: copiedCode ? Icons.check_rounded : Icons.ios_share_rounded,
                        label: copiedCode
                            ? 'خلاصه صورت‌حساب کپی شد'
                            : 'کپی و اشتراک صورت‌حساب رسمی',
                        onPressed: () {
                          final summary =
                              'صورت‌حساب رسمی پی‌بانک\nدارنده حساب: ${widget.userDisplayName}\nورودی کل: ${AfghanDariFormatters.formatWebAfn(report.totalInboundAfn)} افغانی\nخروجی کل: ${AfghanDariFormatters.formatWebAfn(report.totalOutboundAfn)} افغانی\nکد اصالت: ${report.certificateHash}\nریشه مرکل: ${report.merkleRootHex.length >= 16 ? report.merkleRootHex.substring(0, 16) : report.merkleRootHex}';
                          Clipboard.setData(ClipboardData(text: summary));
                          setSheetState(() => copiedCode = true);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _statementMetricTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11,
              color: Color(0xBFCCD6CF),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final visuals = PremiumReceiptThemeVisuals.of(_settings.receiptThemeId);
    final activeTheme = PremiumCatalog.resolveTheme(_settings.receiptThemeId);
    final loyalty = _loyaltyEngine.evaluate(widget.transactions);
    final pbankContacts = widget.beneficiaries
        .where((BeneficiaryEntity c) => c.isPBankMember)
        .take(5)
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.60,
      maxChildSize: 0.96,
      expand: false,
      builder: (BuildContext _, ScrollController scrollCtrl) {
        return Container(
          decoration: BoxDecoration(
            color: p.canvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            const RefGetPlanCrownBadgeSvg(size: 32),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'پی‌بانک پریمیوم',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    widget.isActive
                                        ? 'عضویت ویژه شما فعال است'
                                        : 'هویت متمایز، رسید ویژه و خدمات اختصاصی',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      PBankCircleIconButton(
                        size: 40,
                        backgroundColor: p.surface,
                        onTap: () => Navigator.of(context).pop(),
                        child: Icon(Icons.close_rounded, size: 18, color: p.textPrimary),
                      ),
                    ],
                  ),
                ),
                if (_statusMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: p.pistachioSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.pistachioInk.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.pistachioInk,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    children: <Widget>[
                      // 1. LIVING METALLIC AURA IDENTITY SHOWCASE
                      _buildLivingAuraShowcase(p, visuals),
                      const SizedBox(height: 14),

                      // 2. INTERACTIVE SPECIAL RECEIPT STUDIO (SENDER vs NON-PREMIUM RECIPIENT)
                      _buildReceiptStudioCard(p, visuals, activeTheme),
                      const SizedBox(height: 14),

                      // 3. LIVE BLOOM FILTER SHORT @ALIAS STUDIO (KIRSCHNER-MITZENMACHER)
                      _buildShortAliasBloomStudio(p),
                      const SizedBox(height: 14),

                      // 4. UNIFIED 3-TIER PLAN SELECTOR
                      _buildPlanSelectorCard(p),
                      const SizedBox(height: 14),

                      // 5. NUBANK-STYLE LOYALTY RENEWAL WAIVER CARD
                      _buildLoyaltyWaiverCard(p, loyalty),
                      const SizedBox(height: 14),

                      // 6. BANKING VIP CONTROLS, OFFICIAL STATEMENT & OFFLINE RECEIPT VERIFIER
                      _buildBankingVipControls(p),
                      const SizedBox(height: 14),

                      // 7. INCLUDED VIP BANKING PERKS
                      _buildIncludedPerksCard(p),

                      // 8. GIFT PREMIUM TO FRIENDS
                      if (pbankContacts.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 14),
                        _buildGiftContactsCard(p, pbankContacts),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLivingAuraShowcase(
    PBankPalette p,
    PremiumReceiptThemeVisuals visuals,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        gradient: visuals.gradient,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: visuals.borderColor, width: 1.25),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              PremiumAvatarAura(
                isPremium: true,
                auraColorId: _settings.auraColorId,
                sizePreset: 'lg',
                showCornerBlueTick: true,
                cutoutBackgroundColor: visuals.surfaceTintColor,
                child: UserAvatarRender(
                  customPhotoAsset:
                      widget.userAvatarAsset.isNotEmpty ? widget.userAvatarAsset : null,
                  fallbackName: widget.userDisplayName,
                  size: 56,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            widget.userDisplayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFF3F5F2),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const TelegramVerifiedBadgeSvg(size: 16),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '@$_activeReservedAlias',
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: visuals.accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'هاله نوری متحرک در خانه، پروفایل، ارسال سریع و بارکد QR',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.5,
                        color: Color(0xBFCCD6CF),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              for (var i = 0; i < PremiumCatalog.receiptThemes.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final t = PremiumCatalog.receiptThemes[i];
                      final tv = PremiumReceiptThemeVisuals.of(t.id);
                      final selected = _settings.auraColorId == t.id;
                      return GestureDetector(
                        key: Key('premium_aura_swatch_${t.id}'),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _updateSettings(
                            _settings.copyWith(
                              auraColorId: t.id,
                              receiptThemeId: t.id,
                            ),
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? tv.badgeFillColor
                                : Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected ? tv.accentColor : Colors.white12,
                              width: selected ? 1.4 : 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: tv.accentColor,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  t.shortLabelDari,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 11.5,
                                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                    color: selected
                                        ? tv.accentColor
                                        : const Color(0xD9E2EBE4),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptStudioCard(
    PBankPalette p,
    PremiumReceiptThemeVisuals visuals,
    PremiumReceiptThemeSpec activeTheme,
  ) {
    final activeEnvelope = PremiumCatalog.giftEnvelopes.first;

    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.receipt_long_rounded, size: 19, color: p.pistachioInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'استودیو رسید ویژه (قابل مشاهده برای گیرنده)',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'وقتی پول می‌فرستید، حتی اگر گیرنده پریمیوم نباشد، رسید شما را با طرح انتخابی، گواهی اصالت و پاکت هدیه می‌بیند.',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12,
              height: 1.5,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 12),

          // Live Perspective Switcher: Non-Premium Recipient vs Sender
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: GestureDetector(
                    key: const Key('premium_preview_recipient_btn'),
                    onTap: () => setState(() => _previewAsStandardRecipient = true),
                    child: Container(
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _previewAsStandardRecipient ? p.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        'نمای گیرنده عادی',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: _previewAsStandardRecipient
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: _previewAsStandardRecipient
                              ? p.textPrimary
                              : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    key: const Key('premium_preview_sender_btn'),
                    onTap: () => setState(() => _previewAsStandardRecipient = false),
                    child: Container(
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: !_previewAsStandardRecipient ? p.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        'نمای شما (فرستنده)',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: !_previewAsStandardRecipient
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: !_previewAsStandardRecipient
                              ? p.textPrimary
                              : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Live Mini Special Receipt Preview Card
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: visuals.gradient,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: visuals.borderColor, width: 1.25),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.workspace_premium_rounded,
                            size: 16,
                            color: visuals.accentColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _previewAsStandardRecipient
                                  ? 'رسید ویژه از عضو پی‌بانک پریمیوم'
                                  : activeTheme.certificateTitleDari,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: visuals.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const TelegramVerifiedBadgeSvg(size: 16),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _previewAsStandardRecipient
                                ? 'واریز از ${widget.userDisplayName}'
                                : 'انتقال به احمد ولی قاسمی',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFF3F5F2),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              widget.userPhone,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 11.5,
                                color: Color(0xBFCCD6CF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${_previewAsStandardRecipient ? '\u2066+۲,۵۰۰\u2069' : '−۲,۵۰۰'} ؋',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: visuals.accentColor,
                        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (_previewWithGiftEnvelope) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: visuals.badgeFillColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: visuals.borderColor.withValues(alpha: 0.65)),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.card_giftcard_rounded, size: 15, color: visuals.accentColor),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            '${activeEnvelope.titleDari} — ${activeEnvelope.defaultGreetingDari}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFF3F5F2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_previewAsStandardRecipient) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const Flexible(
                          child: Text(
                            'ارسال‌شده با پی‌بانک پریمیوم',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE6ECE8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'مشاهده مزایا ←',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: visuals.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  'تم انتخابی: ${activeTheme.titleDari}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => setState(() => _previewWithGiftEnvelope = !_previewWithGiftEnvelope),
                child: Text(
                  _previewWithGiftEnvelope ? 'مخفی‌سازی پاکت' : 'نمایش پاکت هدیه',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.pistachioInk,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShortAliasBloomStudio(PBankPalette p) {
    final raw = _shortAliasCtrl.text.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    final isValidLen = _aliasValidator.isValidAlias(raw, isPremium: true);
    final probe = raw.length >= 3
        ? PBankUsernameBloomDirectory.instance.probeUsername(
            raw,
            currentOwnHandle: _activeReservedAlias,
          )
        : null;
    final canClaim = raw.length >= 3 &&
        isValidLen &&
        probe != null &&
        probe.definitelyAvailable &&
        probe.confusableWarningDari == null;

    return PBankSurfaceCard(
      key: const Key('premium_bloom_alias_card'),
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.alternate_email_rounded, size: 19, color: p.pistachioInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'رزرو نام کاربری کوتاه با فیلتر بلوم',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'اعضای پریمیوم می‌توانند شناسه‌های کوتاه ۳ تا ۵ حرفی انتخاب کنند. بررسی آنی و آفلاین از طریق فیلتر بلوم ۱۶ کیلوبیتی و سپر ضدجعل انجام می‌شود.',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              height: 1.5,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: probe == null
                            ? p.border
                            : canClaim
                                ? p.pistachioInk
                                : const Color(0xFFD97706),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Text(
                          '@',
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioInk,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: TextField(
                            key: const Key('premium_bloom_alias_input'),
                            controller: _shortAliasCtrl,
                            onChanged: (_) => setState(() {}),
                            autocorrect: false,
                            enableSuggestions: false,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: 'ariana',
                              hintStyle: TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 13,
                                color: p.textTertiary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  key: const Key('premium_bloom_alias_claim_btn'),
                  onPressed: canClaim
                      ? () {
                          HapticFeedback.mediumImpact();
                          if (!widget.isActive) {
                            _showStatus(
                              'شناسه @$raw در فیلتر بلوم ۱۰۰٪ آزاد است. با فعال‌سازی اشتراک پریمیوم بلافاصله به نام شما ثبت می‌شود.',
                            );
                            return;
                          }
                          widget.onReserveShortAlias?.call(raw);
                          setState(() {
                            _activeReservedAlias = raw;
                            _shortAliasCtrl.clear();
                          });
                          _showStatus('نام کاربری کوتاه @$raw با موفقیت برای حساب شما ثبت شد.');
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.pistachioFill,
                    foregroundColor: p.pistachioOnFill,
                    disabledBackgroundColor: p.subtle,
                    disabledForegroundColor: p.textTertiary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'ثبت شناسه',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (raw.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const Key('premium_bloom_probe_status'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: canClaim ? p.pistachioSoft : p.subtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: canClaim
                      ? p.pistachioInk.withValues(alpha: 0.35)
                      : p.border,
                ),
              ),
              child: Text(
                raw.length < 3
                    ? 'حداقل ۳ حرف انگلیسی، عدد یا خط زیر وارد کنید.'
                    : !isValidLen
                        ? 'فقط حروف انگلیسی کوچک، عدد، نقطه و خط زیر مجاز است.'
                        : probe!.confusableWarningDari != null
                            ? probe.confusableWarningDari!
                            : probe.definitelyAvailable
                                ? '۱۰۰٪ آزاد در فیلتر بلوم (${AfghanDariFormatters.toDariDigits(probe.probedBitIndices.length.toString())} بیت بررسی شد)'
                                : 'این شناسه در فیلتر بلوم اشغال یا رزرو سیستمی است. نام دیگری امتحان کنید.',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 11.5,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                  color: canClaim ? p.pistachioInk : p.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _openOfflineReceiptVerifierSheet(PBankPalette p) {
    final codeCtrl = TextEditingController();
    String? verdictMsg;
    bool? isValid;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return StatefulBuilder(
          builder: (BuildContext _, StateSetter setSheetState) {
            void runCheck() {
              final raw = codeCtrl.text.trim().toUpperCase();
              if (raw.isEmpty) return;
              if (VerhoeffD5CheckDigitEngine.verifyReceiptCode(raw)) {
                setSheetState(() {
                  isValid = true;
                  verdictMsg =
                      'کد پیگیری $raw از نظر ریاضی (گروه دووجهی Verhoeff D5) کاملاً معتبر و بدون خطای تایپی است.';
                });
                return;
              }
              final matchedTx = widget.transactions.where((TransactionRecordEntity tx) {
                final sealStandard = PremiumReceiptCryptoProofEngine.computeReceiptAuthenticitySeal(
                  referenceCode: tx.referenceCode,
                  amountAfn: tx.amountAfn,
                  counterpartyAlias: tx.counterpartyAlias,
                  isInbound: tx.isInbound,
                  themeId: tx.issuerIsPremium && tx.issuerReceiptThemeId.isNotEmpty
                      ? tx.issuerReceiptThemeId
                      : 'standard',
                );
                return sealStandard == raw;
              });
              if (matchedTx.isNotEmpty) {
                final tx = matchedTx.first;
                setSheetState(() {
                  isValid = true;
                  verdictMsg =
                      'نشان رمزی اصالت تأیید شد ✓ مطابق تراکنش ${tx.counterpartyName} به مبلغ ${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} افغانی.';
                });
                return;
              }
              setSheetState(() {
                isValid = false;
                verdictMsg =
                    'کد واردشده نامعتبر یا دست‌کاری‌شده است. رقم کنترلی Verhoeff مطابقت ندارد.';
              });
            }

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
              child: Container(
                key: const Key('offline_receipt_verifier_sheet'),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(top: BorderSide(color: p.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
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
                              child: Text(
                                'بررسی آفلاین اصالت رسید',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            PBankCircleIconButton(
                              size: 38,
                              backgroundColor: p.subtle,
                              onTap: () => Navigator.of(sheetCtx).pop(),
                              child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'کد پیگیری (PB-XXXXXXX) یا نشان رمزی اصالت (PBV-...) را وارد کنید تا بدون نیاز به اینترنت صحت ریاضی آن بررسی شود.',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            height: 1.5,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: TextField(
                            key: const Key('offline_verifier_code_input'),
                            controller: codeCtrl,
                            onSubmitted: (_) => runCheck(),
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'PB-1234565 یا PBV-ABCD-1234-7',
                              filled: true,
                              fillColor: p.subtle,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: p.border),
                              ),
                            ),
                          ),
                        ),
                        if (verdictMsg != null) ...<Widget>[
                          const SizedBox(height: 10),
                          Container(
                            key: const Key('offline_verifier_result_box'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isValid == true
                                  ? p.pistachioSoft
                                  : const Color(0x1FEF4444),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              verdictMsg!,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                height: 1.5,
                                fontWeight: FontWeight.w700,
                                color: isValid == true
                                    ? p.pistachioInk
                                    : const Color(0xFFDC2626),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        PBankPrimaryPillButton(
                          key: const Key('offline_verifier_submit_btn'),
                          height: 48,
                          usePistachio: true,
                          icon: Icons.verified_user_rounded,
                          label: 'بررسی اصالت ریاضی',
                          onPressed: runCheck,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPlanSelectorCard(PBankPalette p) {
    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'انتخاب دوره عضویت',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (var i = 0; i < PremiumTierPlan.values.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final plan = PremiumTierPlan.values[i];
                      final selected = _selectedPlanId == plan.id;
                      return GestureDetector(
                        key: Key('premium_plan_${plan.id}'),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedPlanId = plan.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                          decoration: BoxDecoration(
                            color: selected ? p.pistachioSoft : p.subtle,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: selected ? p.pistachioInk : p.border,
                              width: selected ? 1.5 : 1.0,
                            ),
                          ),
                          child: Column(
                            children: <Widget>[
                              Text(
                                plan.durationTitleDari,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AfghanDariFormatters.formatWebAfn(plan.priceAfn),
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? p.pistachioInk : p.textPrimary,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'افغانی',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                plan.isRecommendedAnchor
                                    ? 'پیشنهاد ویژه'
                                    : 'ماهانه ${AfghanDariFormatters.formatWebAfn(plan.effectiveMonthlyAfn)} ؋',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? p.pistachioInk : p.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _selectedPlan.subtitleDari,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          PBankPrimaryPillButton(
            key: const Key('premium_activate_plan_btn'),
            height: 52,
            usePistachio: true,
            icon: Icons.workspace_premium_rounded,
            label: widget.isActive
                ? 'تغییر یا تمدید دوره (${AfghanDariFormatters.formatWebAfn(_selectedPlan.priceAfn)} افغانی)'
                : 'فعال‌سازی دوره ${_selectedPlan.durationTitleDari} (${AfghanDariFormatters.formatWebAfn(_selectedPlan.priceAfn)} افغانی)',
            onPressed: _handleActivatePlan,
          ),
        ],
      ),
    );
  }

  Widget _buildLoyaltyWaiverCard(
    PBankPalette p,
    LoyaltyWaiverStatus loyalty,
  ) {
    return PBankSurfaceCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.trending_up_rounded, size: 18, color: p.pistachioInk),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        loyalty.headlineDari,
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
              Text(
                loyalty.discountPercent == 100
                    ? 'تمدید رایگان'
                    : '${AfghanDariFormatters.toDariDigits(loyalty.discountPercent.toString())}٪ تخفیف',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: loyalty.progressToFree,
              minHeight: 7,
              backgroundColor: p.subtle,
              valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            loyalty.detailDari,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              height: 1.5,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankingVipControls(PBankPalette p) {
    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'تنظیمات و ابزارهای بانکی پریمیوم',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
          ),
          _buildToggleRow(
            p: p,
            title: 'صدور رسید ویژه برای گیرندگان',
            subtitle: 'گیرنده حتی بدون پریمیوم رسید شما را با طرح انتخابی و گواهی اصالت می‌بیند',
            value: _settings.goldenReceiptEnabled,
            onChanged: (bool val) =>
                _updateSettings(_settings.copyWith(goldenReceiptEnabled: val)),
          ),
          Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
          _buildToggleRow(
            p: p,
            title: 'ثبت ساعت دقیق مشاهده رسید (✓✓)',
            subtitle: 'نمایش زمان دقیق مشاهده شدن رسید انتقال توسط طرف مقابل',
            value: _settings.readReceiptsEnabled,
            onChanged: (bool val) =>
                _updateSettings(_settings.copyWith(readReceiptsEnabled: val)),
          ),
          Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
          InkWell(
            key: const Key('premium_open_statement_btn'),
            onTap: () => _openOfficialStatementSheet(p),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.description_outlined,
                      size: 20,
                      color: p.pistachioInk,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'صدور صورت‌حساب رسمی مهرشده',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'گزارش ورودی، خروجی و تحلیل دسته‌بندی مخارج با کد اصالت بانکی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_left_rounded, size: 18, color: p.textTertiary),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
          InkWell(
            key: const Key('premium_open_verifier_btn'),
            onTap: () => _openOfflineReceiptVerifierSheet(p),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.verified_user_outlined,
                      size: 20,
                      color: p.pistachioInk,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'بررسی آفلاین اصالت رسید',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'استعلام آنی ضدجعل با الگوریتم Verhoeff D5 و نشان رمزی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_left_rounded, size: 18, color: p.textTertiary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleRow({
    required PBankPalette p,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
          Switch.adaptive(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: p.pistachioInk,
            inactiveThumbColor: p.surface,
            inactiveTrackColor: p.border,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildIncludedPerksCard(PBankPalette p) {
    const perks = <(IconData, String, String)>[
      (
        Icons.card_giftcard_rounded,
        'پاکت‌های هدیه دیجیتال',
        'ارسال عیدی، شاباش و هدیه در پاکت بازشدنی همراه با یادداشت شخصی',
      ),
      (
        Icons.qr_code_2_rounded,
        'قاب اختصاصی QR و شناسه کوتاه',
        'نمایش بارکد دریافت با تم انتخابی شما و امکان انتخاب @شناسه ۳ تا ۵ حرفی',
      ),
      (
        Icons.bolt_rounded,
        '۳ بوست کش‌بک همزمان و بل برق رایگان',
        'فعال‌سازی همزمان هر ۳ بوست پاداش و تسویه بل برق برشنا با کارمزد صفر',
      ),
      (
        Icons.support_agent_rounded,
        'پشتیبانی اولویت‌دار و نوبت ویژه شعبه',
        'پاسخ‌گویی اختصاصی زیر ۲ دقیقه و اولویت خدمات حضوری در شعبه‌ها',
      ),
    ];

    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'مزایای کامل بانکی پریمیوم',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < perks.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 18, color: p.border.withValues(alpha: 0.7)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(perks[i].$1, size: 18, color: p.pistachioInk),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        perks[i].$2,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        perks[i].$3,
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
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGiftContactsCard(
    PBankPalette p,
    List<BeneficiaryEntity> contacts,
  ) {
    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'هدیه اشتراک پریمیوم به دوستان',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'اشتراک یک‌ماهه (۱۹۹ افغانی) با تیک آبی و هاله نورانی اختصاصی هدیه دهید.',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < contacts.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 16, color: p.border.withValues(alpha: 0.7)),
            Builder(
              builder: (_) {
                final c = contacts[i];
                final alreadyPremium = _settings.premiumContactIds.contains(c.id);
                return Row(
                  children: <Widget>[
                    PremiumAvatarAura(
                      isPremium: alreadyPremium,
                      auraColorId: _settings.auraForContact(c.id),
                      sizePreset: 'sm',
                      showCornerBlueTick: alreadyPremium,
                      cutoutBackgroundColor: p.surface,
                      child: RefContactCharacterAvatar(
                        index: i,
                        photoAsset: c.avatarAsset,
                        fallbackName: c.nameDari,
                        size: 38,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            c.nameDari,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            alreadyPremium ? 'دارای عضویت پریمیوم' : 'عضو پی‌بانک',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11,
                              color: alreadyPremium ? p.pistachioInk : p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: alreadyPremium
                          ? null
                          : () {
                              final ok = widget.onGiftPremiumToContact?.call(c, 199) ?? false;
                              if (ok) {
                                final nextIds = <String>[
                                  ..._settings.premiumContactIds,
                                  c.id,
                                ];
                                setState(() {
                                  _settings = _settings.copyWith(premiumContactIds: nextIds);
                                  _giftedContactIdToast = !_giftedContactIdToast;
                                });
                                _showStatus(
                                  'اشتراک ماهانه پریمیوم با موفقیت برای ${c.nameDari} فعال شد.',
                                );
                              } else {
                                _showStatus(
                                  'موجودی حساب برای هدیه ۱۹۹ افغانی کافی نیست.',
                                );
                              }
                            },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: alreadyPremium ? p.pistachioSoft : p.pistachioFill,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          alreadyPremium ? 'فعال ✓' : 'هدیه ۱۹۹ ؋',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: alreadyPremium ? p.pistachioInk : p.pistachioOnFill,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
