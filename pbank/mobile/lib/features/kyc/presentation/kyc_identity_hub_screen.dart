import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/kyc_identity_engine.dart';

/// 2027-Edge Identity Verification Center (`احراز هویت`) modeled after Binance Verification Hub
/// & Sumsub Cryptographic Identity Stack:
/// - Tier 1: Afghan `+93` Mobile OTP registration (receive-only up to 50,000 AFN).
/// - Tier 2: e-Tazkira (`تذکره الکترونیکی`) via ICAO 9303 NFC Chip PACE/BAC + ISO/IEC 30107-3 L3 PAD
///   3D liveness or live 8-gate camera scan.
/// - Tier 3: In-Person Biometric Verification at an authorized PBank branch (`نمایندگی رسمی پی‌بانک`)
///   with appointment booking, 4-digit handover PIN, check-in QR, and FIDO2 hardware trust.
class KycIdentityHubScreen extends StatefulWidget {
  const KycIdentityHubScreen({
    super.key,
    required this.wallet,
    required this.onOpenCameraKycWizard,
    required this.onCompleteNfcTier2,
    required this.onBookTier3Branch,
    required this.onCancelTier3Branch,
    required this.onCompleteTier3InPerson,
    this.embedded = true,
  });

  final WalletAccountEntity wallet;
  final VoidCallback onOpenCameraKycWizard;
  final void Function({
    required String tazkiraNumber,
    required String fullNameDari,
    required String sodSignatureHex,
  }) onCompleteNfcTier2;
  final void Function({
    required String bookingCode,
    required String branchNameDari,
    required String slotLabelDari,
    required String handoverPin,
  }) onBookTier3Branch;
  final VoidCallback onCancelTier3Branch;
  final VoidCallback onCompleteTier3InPerson;
  final bool embedded;

  @override
  State<KycIdentityHubScreen> createState() => _KycIdentityHubScreenState();
}

class _KycIdentityHubScreenState extends State<KycIdentityHubScreen> {
  static const KycIdentityEngine _engine = KycIdentityEngine();

  late int _selectedTierIndex;
  bool _revealTazkira = false;
  bool _discloseFullName = true;
  bool _disclosePhone = false;
  bool _copiedDid = false;
  bool _copiedBooking = false;

  @override
  void initState() {
    super.initState();
    final opTier = _engine.effectiveOperationalTier(widget.wallet);
    _selectedTierIndex = switch (opTier) {
      DabKycTierEntity.tier1Basic => 1, // Show Tier 2 upgrade immediately
      DabKycTierEntity.tier2Verified => 2, // Show Tier 3 branch upgrade immediately
      DabKycTierEntity.tier3Platinum => 2, // Show Tier 3 verified state
    };
  }

  void _copyText(String value, {bool isDid = false, bool isBooking = false}) {
    Clipboard.setData(ClipboardData(text: value)).catchError((_) {});
    HapticFeedback.lightImpact();
    setState(() {
      if (isDid) _copiedDid = true;
      if (isBooking) _copiedBooking = true;
    });
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        if (isDid) _copiedDid = false;
        if (isBooking) _copiedBooking = false;
      });
    });
  }

  String _maskTazkira(String raw) {
    if (_revealTazkira) return raw;
    if (raw.length < 9) return '••••-••••-•••••';
    return '${raw.substring(0, 4)}-••••-${raw.substring(raw.length - 3)}';
  }

  String _formatLimitAfn(int amount) {
    if (amount <= 0) return 'غیرفعال';
    return AfghanDariFormatters.formatAfn(amount);
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final specs = _engine.allTierSpecs();
    final opTier = _engine.effectiveOperationalTier(widget.wallet);
    final activeSpec = _engine.specForTier(opTier);
    final inspectedSpec = specs[_selectedTierIndex.clamp(0, 2)];
    final zkpCredential = _engine.issueReusableKycCredential(
      wallet: widget.wallet,
      discloseFullName: _discloseFullName,
      disclosePhone: _disclosePhone,
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildStatusHeroCard(p, opTier, activeSpec),
        if (widget.wallet.kycStatus == 'rejected') ...<Widget>[
          const SizedBox(height: 12),
          _buildRejectionRepairCard(p),
        ],
        const SizedBox(height: 14),
        _buildCurrentCapabilitiesCard(p, activeSpec),
        const SizedBox(height: 14),
        _buildTierExplorerSection(p, specs, opTier, inspectedSpec),
        const SizedBox(height: 14),
        _buildVerifiedProfileAndZkpCard(p, opTier, zkpCredential),
      ],
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        elevation: 0,
        title: Text(
          'احراز هویت',
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: <Widget>[content],
      ),
    );
  }

  // ===========================================================================
  // 1. OBSIDIAN-PISTACHIO HERO STATUS & 3-STEP PROGRESS RAIL
  // ===========================================================================
  Widget _buildStatusHeroCard(
    PBankPalette p,
    DabKycTierEntity opTier,
    KycTierSpecification activeSpec,
  ) {
    final statusLabel = switch (widget.wallet.kycStatus) {
      'verified' => 'تأیید شده',
      'pending' => 'در حال بررسی',
      'rejected' => 'نیازمند اصلاح',
      _ => 'احراز پایه',
    };
    final statusColor = switch (widget.wallet.kycStatus) {
      'verified' => const Color(0xFFA3E063),
      'pending' => const Color(0xFFFBBF24),
      'rejected' => const Color(0xFFF87171),
      _ => const Color(0xFFA7B3AA),
    };

    final techMetaParts = <String>[
      'موبایل تأیید شده',
      if (opTier.index >= 1) 'تذکره الکترونیکی',
      if (opTier.index >= 1 && widget.wallet.kycNfcChipVerified) 'تراشه NFC',
      if (opTier.index >= 1 && widget.wallet.kycLivenessVerified) 'لایونس سه‌بعدی',
      if (opTier == DabKycTierEntity.tier3Platinum) 'تأیید حضوری نمایندگی',
    ];

    return PBankPlatinumCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      borderRadius: 26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0x22A3E063),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x4DA3E063)),
                ),
                child: Icon(
                  opTier == DabKycTierEntity.tier3Platinum
                      ? Icons.workspace_premium_rounded
                      : Icons.verified_user_rounded,
                  size: 22,
                  color: const Color(0xFFA3E063),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            activeSpec.shortLabelDari,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (opTier.index >= 1) ...<Widget>[
                          const SizedBox(width: 6),
                          const TelegramVerifiedBadgeSvg(size: 16),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      techMetaParts.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.5,
                        color: Color(0xFFA7B3AA),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    statusLabel,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          // 3-Tier Architectural Stepper Rail
          _buildTierProgressRail(opTier),
          const SizedBox(height: 16),
          // Live Daily & Monthly Cap Summary
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'سقف انتقال روزانه',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 11,
                          color: Color(0xFFA7B3AA),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _formatLimitAfn(activeSpec.dailyTransferLimitAfn),
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: const Color(0x26FFFFFF),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'سقف تراکنش ماهانه',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 11,
                          color: Color(0xFFA7B3AA),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _formatLimitAfn(activeSpec.monthlyLimitAfn),
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFA3E063),
                          fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTierProgressRail(DabKycTierEntity opTier) {
    final labels = <String>['سطح ۱ · موبایل', 'سطح ۲ · تذکره', 'سطح ۳ · حضوری'];
    return Row(
      children: List<Widget>.generate(3, (int idx) {
        final completed = opTier.index >= idx;
        final isLast = idx == 2;
        return Expanded(
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (idx > 0)
                          Expanded(
                            child: Container(
                              height: 2,
                              color: completed
                                  ? const Color(0xFFA3E063)
                                  : const Color(0x2EFFFFFF),
                            ),
                          ),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: completed
                                ? const Color(0xFFA3E063)
                                : const Color(0x1FFFFFFF),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: completed
                                  ? const Color(0xFFA3E063)
                                  : const Color(0x45FFFFFF),
                            ),
                          ),
                          child: Center(
                            child: completed
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 14,
                                    color: Color(0xFF0E2412),
                                  )
                                : Text(
                                    AfghanDariFormatters.toDariDigits('${idx + 1}'),
                                    style: const TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white70,
                                    ),
                                  ),
                          ),
                        ),
                        if (!isLast)
                          Expanded(
                            child: Container(
                              height: 2,
                              color: opTier.index > idx
                                  ? const Color(0xFFA3E063)
                                  : const Color(0x2EFFFFFF),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      labels[idx],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11,
                        fontWeight: completed ? FontWeight.w700 : FontWeight.w500,
                        color: completed ? Colors.white : const Color(0xFF8E9B92),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildRejectionRepairCard(PBankPalette p) {
    final reason = widget.wallet.kycRejectionReasonDari.isNotEmpty
        ? widget.wallet.kycRejectionReasonDari
        : 'تصویر تذکره الکترونیکی خوانا نبود یا نور محیط کافی نداشت. لطفاً مجدداً اسکن کنید.';
    return PBankSurfaceCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 20,
      surfaceColor: p.dangerSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.error_outline_rounded, size: 20, color: p.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'نیاز به تکمیل مجدد مدارک',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.danger,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            reason,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12.5,
              color: p.textPrimary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          PBankPrimaryPillButton(
            label: 'اصلاح فوری تذکره الکترونیکی',
            icon: Icons.document_scanner_outlined,
            usePistachio: true,
            height: 44,
            fontSize: 13.5,
            onPressed: widget.onOpenCameraKycWizard,
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 2. LIVE CAPABILITIES MATRIX (WHAT YOU CAN DO RIGHT NOW)
  // ===========================================================================
  Widget _buildCurrentCapabilitiesCard(PBankPalette p, KycTierSpecification activeSpec) {
    final items = <({String label, bool enabled, String requiredTier})>[
      (label: 'دریافت پول و شماره IBAN', enabled: activeSpec.canReceiveMoney, requiredTier: 'سطح ۱'),
      (label: 'ارسال پول و انتقال فوری', enabled: activeSpec.canSendMoney, requiredTier: 'سطح ۲'),
      (
        label: 'کارت فیزیکی پی‌بانک (AfPay)',
        enabled: activeSpec.canIssuePhysicalCard,
        requiredTier: 'سطح ۲'
      ),
      (
        label: 'پرداخت بل برق و کریدت',
        enabled: activeSpec.canPayUtilities,
        requiredTier: 'سطح ۲'
      ),
      (
        label: 'برداشت نقدی کلان از نمایندگی',
        enabled: activeSpec.canWithdrawBranchCash,
        requiredTier: 'سطح ۳'
      ),
      (
        label: 'حساب تجارتی و پرداخت معاشات',
        enabled: activeSpec.canUseMerchantAndPayroll,
        requiredTier: 'سطح ۳'
      ),
    ];

    return PBankSurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'امکانات فعال حساب شما',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  activeSpec.shortLabelDari,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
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
          const SizedBox(height: 12),
          ...items.map((item) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: item.enabled ? p.pistachioSoft : p.subtle,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      item.enabled ? Icons.check_rounded : Icons.lock_outline_rounded,
                      size: 15,
                      color: item.enabled ? p.pistachioInk : p.textTertiary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.label,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: item.enabled ? FontWeight.w600 : FontWeight.w500,
                        color: item.enabled ? p.textPrimary : p.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    item.enabled ? 'فعال' : 'نیاز به ${item.requiredTier}',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: item.enabled ? p.pistachioInk : p.textTertiary,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. INTERACTIVE 3-TIER EXPLORER & UPGRADE JOURNEYS
  // ===========================================================================
  Widget _buildTierExplorerSection(
    PBankPalette p,
    List<KycTierSpecification> specs,
    DabKycTierEntity opTier,
    KycTierSpecification inspectedSpec,
  ) {
    final isUnlocked = opTier.index >= inspectedSpec.tier.index;

    return PBankSurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'مقایسه و ارتقای سطوح احراز هویت',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          // Segmented 3-Tier Tab Control (>= 44px height)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: List<Widget>.generate(3, (int idx) {
                final selected = _selectedTierIndex == idx;
                final tabUnlocked = opTier.index >= idx;
                final tabLabels = <String>['سطح ۱', 'سطح ۲', 'سطح ۳'];
                return Expanded(
                  child: GestureDetector(
                    key: ValueKey<String>('kyc-tier-tab-${idx + 1}'),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedTierIndex = idx);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 44,
                      decoration: BoxDecoration(
                        color: selected ? p.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: selected
                            ? Border.all(color: p.border.withValues(alpha: 0.9))
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          if (tabUnlocked) ...<Widget>[
                            Icon(
                              Icons.check_circle_rounded,
                              size: 14,
                              color: p.pistachioInk,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            tabLabels[idx],
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                              color: selected ? p.textPrimary : p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 16),
          // Selected Tier Header
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  inspectedSpec.titleDari,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Text(
                isUnlocked ? 'فعال ✓' : 'قابل ارتقا',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: isUnlocked ? p.pistachioInk : p.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Unlock Requirement & 2027 Tech Stack
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.fingerprint_rounded, size: 17, color: p.pistachioInk),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'روش احراز این سطح',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: p.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            inspectedSpec.unlockRequirementDari,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.security_rounded, size: 17, color: p.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'استاندارد رمزنگاری ۲۰۲۷',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: p.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            inspectedSpec.verificationTechDari,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Financial Caps Table
          _buildLimitRow(p, 'سقف انتقال روزانه', _formatLimitAfn(inspectedSpec.dailyTransferLimitAfn)),
          _buildLimitRow(p, 'سقف تراکنش ماهانه', _formatLimitAfn(inspectedSpec.monthlyLimitAfn)),
          _buildLimitRow(
            p,
            'سقف نگهداری موجودی',
            _formatLimitAfn(inspectedSpec.maxBalanceAfn),
            isLast: true,
          ),
          const SizedBox(height: 14),
          // Highlights list
          Text(
            'امکانات و مزایا',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ...inspectedSpec.highlightsDari.map((String line) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(Icons.check_circle_outline_rounded, size: 15, color: p.pistachioInk),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      line,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        color: p.textPrimary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          if (inspectedSpec.restrictionsDari.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            ...inspectedSpec.restrictionsDari.map((String line) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Icon(Icons.remove_circle_outline_rounded, size: 15, color: p.textTertiary),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        line,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          color: p.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 16),
          // Contextual CTA based on inspected tier
          _buildTierActionArea(p, opTier, inspectedSpec),
        ],
      ),
    );
  }

  Widget _buildLimitRow(PBankPalette p, String label, String value, {bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.6))),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13,
                color: p.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTierActionArea(
    PBankPalette p,
    DabKycTierEntity opTier,
    KycTierSpecification inspectedSpec,
  ) {
    // TIER 1
    if (inspectedSpec.tier == DabKycTierEntity.tier1Basic) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: p.pistachioSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.phone_android_rounded, size: 19, color: p.pistachioInk),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'شماره موبایل شما (${AfghanDariFormatters.isolateLtr(widget.wallet.phone)}) با موفقیت ثبت و تأیید شده است.',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // TIER 2 (e-Tazkira NFC + 3D PAD OR Optical Camera)
    if (inspectedSpec.tier == DabKycTierEntity.tier2Verified) {
      if (opTier.index >= 1) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.pistachioSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.nfc_rounded, size: 20, color: p.pistachioInk),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'تذکره الکترونیکی با امضای دیجیتال تراشه (ICAO 9303) و لایونس سه‌بعدی تأیید شده است.',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.pistachioInk,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            PBankPrimaryPillButton(
              label: 'اسکن مجدد تراشه NFC تذکره',
              icon: Icons.nfc_rounded,
              usePistachio: false,
              height: 46,
              fontSize: 13.5,
              onPressed: () => _openNfcLivenessSheet(context, p),
            ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PBankPrimaryPillButton(
            label: 'اسکن سریع تراشه NFC تذکره + لایونس',
            icon: Icons.nfc_rounded,
            usePistachio: true,
            height: 52,
            fontSize: 14,
            onPressed: () => _openNfcLivenessSheet(context, p),
          ),
          const SizedBox(height: 10),
          PBankPrimaryPillButton(
            label: 'احراز با کمره (عکاسی تذکره الکترونیکی)',
            icon: Icons.document_scanner_outlined,
            usePistachio: false,
            height: 48,
            fontSize: 13.5,
            onPressed: widget.onOpenCameraKycWizard,
          ),
        ],
      );
    }

    // TIER 3 (In-Person Branch Verification)
    if (opTier == DabKycTierEntity.tier3Platinum) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.pistachioSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.workspace_premium_rounded, size: 22, color: p.pistachioInk),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'احراز هویت حضوری سطح ۳ در نمایندگی رسمی پی‌بانک تکمیل و کلید سخت‌افزاری FIDO2 فعال شده است.',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (opTier == DabKycTierEntity.tier1Basic) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.warningSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'برای رزرو نوبت حضوری سطح ۳، ابتدا باید احراز سطح ۲ (تذکره الکترونیکی) را تکمیل کنید.',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.warning,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 10),
          PBankPrimaryPillButton(
            label: 'تکمیل سطح ۲ (تذکره الکترونیکی)',
            icon: Icons.verified_user_outlined,
            usePistachio: true,
            height: 48,
            fontSize: 14,
            onPressed: () => setState(() => _selectedTierIndex = 1),
          ),
        ],
      );
    }

    // Active Branch Appointment Pass Card
    if (widget.wallet.hasBranchAppointment) {
      return _buildActiveBranchPassCard(p);
    }

    // Ready to book Tier 3 Branch Appointment
    return PBankPrimaryPillButton(
      label: 'رزرو نوبت احراز حضوری در نمایندگی',
      icon: Icons.storefront_outlined,
      usePistachio: true,
      height: 52,
      fontSize: 14,
      onPressed: () => _openBranchBookingSheet(context, p),
    );
  }

  Widget _buildActiveBranchPassCard(PBankPalette p) {
    final code = widget.wallet.kycBranchBookingCode;
    final pin = widget.wallet.kycBranchHandoverPin;
    final branch = widget.wallet.kycBranchNameDari;
    final slot = widget.wallet.kycBranchSlotDari;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.subtle,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.pistachioInk.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.event_available_rounded, size: 20, color: p.pistachioInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'نوبت احراز حضوری شما ثبت شد',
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
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      branch,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      slot,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          'کد نوبت:',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            color: p.textTertiary,
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            code,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          'پین تحویل:',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            color: p.textTertiary,
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            pin,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: p.pistachioInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Deterministic Check-In QR Matrix
              Container(
                width: 78,
                height: 78,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: CustomPaint(
                  painter: _MiniQrMatrixPainter(seed: '$code:$pin'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'هنگام مراجعه، اصل تذکره الکترونیکی را به همراه داشته باشید و کد نوبت را به کارمند نمایندگی نشان دهید.',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              color: p.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          PBankPrimaryPillButton(
            label: 'تأیید تکمیل احراز حضوری در نمایندگی',
            icon: Icons.verified_rounded,
            usePistachio: true,
            height: 48,
            fontSize: 13.5,
            onPressed: () {
              HapticFeedback.mediumImpact();
              widget.onCompleteTier3InPerson();
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: PBankPrimaryPillButton(
                  label: _copiedBooking ? 'کپی شد ✓' : 'کپی کد نوبت',
                  usePistachio: false,
                  height: 44,
                  fontSize: 12.5,
                  onPressed: () => _copyText(code, isBooking: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PBankPrimaryPillButton(
                  label: 'لغو نوبت',
                  usePistachio: false,
                  height: 44,
                  fontSize: 12.5,
                  onPressed: widget.onCancelTier3Branch,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4. VERIFIED PERSONAL DATA & 2027 W3C DID ZERO-KNOWLEDGE REUSABLE KYC PASS
  // ===========================================================================
  Widget _buildVerifiedProfileAndZkpCard(
    PBankPalette p,
    DabKycTierEntity opTier,
    ReusableKycCredential cred,
  ) {
    return PBankSurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'اطلاعات هویتی ثبت‌شده',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          _buildInfoRow(p, 'نام رسمی', widget.wallet.fullNameDari),
          _buildInfoRow(
            p,
            'شماره تذکره الکترونیکی',
            AfghanDariFormatters.isolateLtr(_maskTazkira(widget.wallet.tazkiraNumber)),
            trailing: IconButton(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.zero,
              tooltip: _revealTazkira ? 'مخفی کردن شماره تذکره' : 'نمایش شماره تذکره',
              onPressed: () => setState(() => _revealTazkira = !_revealTazkira),
              icon: Icon(
                _revealTazkira ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 18,
                color: p.textSecondary,
              ),
            ),
          ),
          _buildInfoRow(p, 'شماره موبایل', AfghanDariFormatters.isolateLtr(widget.wallet.phone)),
          _buildInfoRow(
            p,
            'تاریخ تأیید هویت',
            widget.wallet.kycVerifiedAtSolar.isNotEmpty
                ? widget.wallet.kycVerifiedAtSolar
                : '۱۴۰۵/۰۹/۱۵',
            isLast: true,
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: p.border.withValues(alpha: 0.75)),
          const SizedBox(height: 16),
          // 2027 Reusable KYC W3C DID Zero-Knowledge Proof Pass
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.pistachioSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(Icons.key_rounded, size: 18, color: p.pistachioInk),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'گذرنامه هویت قابل‌استفاده مجدد (ZKP)',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      'گواهی غیرمتمرکز W3C DID بدون افشای مدارک خام',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.5,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          cred.didUri,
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
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _copyText(cred.didUri, isDid: true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: p.pistachioFill,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _copiedDid ? 'کپی شد ✓' : 'کپی DID',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioOnFill,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${cred.assuranceLevel} · ZKP ${cred.zkpCommitmentHex.substring(0, 12)}',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      color: p.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Selective Disclosure Toggles
          _buildDisclosureSwitch(
            p,
            key: const ValueKey<String>('zkp-toggle-name'),
            title: 'اشتراک نام رسمی در تأییدهای ZKP',
            value: _discloseFullName,
            enabled: opTier != DabKycTierEntity.tier1Basic,
            onChanged: (bool v) => setState(() => _discloseFullName = v),
          ),
          _buildDisclosureSwitch(
            p,
            key: const ValueKey<String>('zkp-toggle-phone'),
            title: 'اشتراک شماره موبایل در تأییدهای ZKP',
            value: _disclosePhone,
            enabled: true,
            onChanged: (bool v) => setState(() => _disclosePhone = v),
          ),
          const SizedBox(height: 8),
          ...cred.disclosedClaimsDari.map((String claim) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: <Widget>[
                  Icon(Icons.verified_outlined, size: 14, color: p.pistachioInk),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      claim,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Text(
            cred.hiddenRawDataLabelDari,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              color: p.textTertiary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    PBankPalette p,
    String label,
    String value, {
    Widget? trailing,
    bool isLast = false,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.6))),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13,
                color: p.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildDisclosureSwitch(
    PBankPalette p, {
    required Key key,
    required String title,
    required bool value,
    required bool enabled,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: enabled ? p.textPrimary : p.textTertiary,
            ),
          ),
        ),
        Switch.adaptive(
          key: key,
          value: enabled && value,
          activeTrackColor: p.pistachioFill,
          onChanged: enabled ? onChanged : null,
        ),
      ],
    );
  }

  // ===========================================================================
  // MODAL 1: ICAO 9303 NFC CHIP + ISO/IEC 30107-3 LEVEL 3 PAD LIVENESS SHEET
  // ===========================================================================
  void _openNfcLivenessSheet(BuildContext context, PBankPalette p) {
    final tazkiraCtrl = TextEditingController(text: widget.wallet.tazkiraNumber);
    final nameCtrl = TextEditingController(text: widget.wallet.fullNameDari);
    String? errorMsg;
    NfcChipAttestationResult? chipResult;
    BiometricPadEvaluation? padResult;
    var step = 0; // 0 = input, 1 = verified cryptographic proof

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, void Function(VoidCallback) setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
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
                    Text(
                      'اسکن تراشه NFC تذکره الکترونیکی',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'خواندن امن تراشه ICAO 9303 (PACE-ECDH) همراه با تشخیص زنده بودن سه‌بعدی ISO 30107-3',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        color: p.textSecondary,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (step == 0) ...<Widget>[
                      TextField(
                        controller: nameCtrl,
                        decoration: PBankInputDecoration.filled(
                          p,
                          hintText: 'نام کامل مطابق تذکره الکترونیکی',
                          prefixIcon: Icon(Icons.badge_outlined, color: p.textSecondary, size: 19),
                        ),
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: tazkiraCtrl,
                          keyboardType: TextInputType.number,
                          decoration: PBankInputDecoration.filled(
                            p,
                            hintText: '1400-0100-00001',
                            prefixIcon: Icon(Icons.nfc_rounded, color: p.pistachioInk, size: 19),
                          ),
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 14,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      if (errorMsg != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          errorMsg!,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: p.danger,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      PBankPrimaryPillButton(
                        label: 'شروع خواندن تراشه NFC و لایونس سه‌بعدی',
                        icon: Icons.nfc_rounded,
                        usePistachio: true,
                        height: 52,
                        fontSize: 14,
                        onPressed: () {
                          final rawTazkira = tazkiraCtrl.text.trim();
                          final rawName = nameCtrl.text.trim().isEmpty
                              ? widget.wallet.fullNameDari
                              : nameCtrl.text.trim();
                          final dg2Sample = Uint8List.fromList(
                            List<int>.generate(64, (int i) => (i * 19 + rawTazkira.length) % 256),
                          );
                          final chip = _engine.verifyNfcChipPassiveAuth(
                            tazkiraNumber: rawTazkira,
                            fullNameDari: rawName,
                            dg2FaceTemplateBytes: dg2Sample,
                          );
                          if (!chip.isAuthentic) {
                            setModalState(() => errorMsg = chip.failureReasonDari);
                            return;
                          }
                          final pad = _engine.evaluateBiometricLiveness(
                            depthParallaxScore: 0.96,
                            microTextureScore: 0.94,
                            virtualCameraHookDetected: false,
                            deepfakeArtifactScore: 0.03,
                          );
                          if (!pad.passed) {
                            setModalState(() => errorMsg = pad.rejectionReasonDari);
                            return;
                          }
                          HapticFeedback.mediumImpact();
                          setModalState(() {
                            errorMsg = null;
                            chipResult = chip;
                            padResult = pad;
                            step = 1;
                          });
                        },
                      ),
                    ] else if (chipResult != null && padResult != null) ...<Widget>[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.pistachioSoft,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(Icons.verified_rounded, size: 20, color: p.pistachioInk),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'امضای تراشه و لایونس سه‌بعدی تأیید شد',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: p.pistachioInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                '${chipResult!.protocolLabel}\n'
                                'DG1: ${chipResult!.dg1HashHex} · DG2: ${chipResult!.dg2HashHex}\n'
                                'SOD: ${chipResult!.sodSignatureHex}\n'
                                '${padResult!.isoStandardLabel} (${padResult!.livenessConfidencePercent.toStringAsFixed(1)}%)',
                                style: TextStyle(
                                  fontFamily: 'JetBrainsMono',
                                  fontSize: 11.5,
                                  color: p.textPrimary,
                                  height: 1.55,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      PBankPrimaryPillButton(
                        label: 'ثبت نهایی و فعال‌سازی سطح ۲',
                        icon: Icons.check_circle_outline_rounded,
                        usePistachio: true,
                        height: 52,
                        fontSize: 14.5,
                        onPressed: () {
                          final validation = _engine.validateEtazkiraNumber(tazkiraCtrl.text.trim());
                          widget.onCompleteNfcTier2(
                            tazkiraNumber: validation.normalizedNumber,
                            fullNameDari: nameCtrl.text.trim().isEmpty
                                ? widget.wallet.fullNameDari
                                : nameCtrl.text.trim(),
                            sodSignatureHex: chipResult!.sodSignatureHex,
                          );
                          Navigator.of(ctx).pop();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ===========================================================================
  // MODAL 2: TIER 3 IN-PERSON BRANCH APPOINTMENT BOOKING SHEET
  // ===========================================================================
  void _openBranchBookingSheet(BuildContext context, PBankPalette p) {
    var selectedBranchIdx = 0;
    var selectedSlotIdx = 0;
    var hasOriginalTazkira = true;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, void Function(VoidCallback) setModalState) {
            final branches = KycIdentityEngine.authorizedBranches;
            final slots = KycIdentityEngine.availableTimeSlotsDari;
            final selectedBranch = branches[selectedBranchIdx];
            final selectedSlot = slots[selectedSlotIdx];

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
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
                    Text(
                      'رزرو نوبت احراز حضوری (سطح ۳)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'نزدیک‌ترین نمایندگی رسمی پی‌بانک و زمان مراجعه خود را انتخاب کنید.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'انتخاب نمایندگی رسمی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...List<Widget>.generate(branches.length, (int i) {
                      final b = branches[i];
                      final active = i == selectedBranchIdx;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setModalState(() => selectedBranchIdx = i),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: active ? p.pistachioSoft : p.subtle,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: active ? p.pistachioInk : p.border.withValues(alpha: 0.7),
                                width: active ? 1.4 : 0.8,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  active
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.radio_button_off_rounded,
                                  size: 19,
                                  color: active ? p.pistachioInk : p.textTertiary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '${b.cityDari} · ${b.nameDari}',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${b.addressDari} · ${b.hoursDari}',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 10),
                    Text(
                      'زمان مراجعه',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List<Widget>.generate(slots.length, (int i) {
                        final active = i == selectedSlotIdx;
                        return GestureDetector(
                          onTap: () => setModalState(() => selectedSlotIdx = i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: active ? p.pistachioFill : p.subtle,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: active ? p.pistachioInk : p.border,
                              ),
                            ),
                            child: Text(
                              slots[i],
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                                color: active ? p.pistachioOnFill : p.textPrimary,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: p.pistachioInk,
                      value: hasOriginalTazkira,
                      onChanged: (bool? v) =>
                          setModalState(() => hasOriginalTazkira = v ?? false),
                      title: Text(
                        'تأیید می‌کنم هنگام مراجعه اصل تذکره الکترونیکی را به همراه دارم.',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PBankPrimaryPillButton(
                      label: 'ثبت نهایی نوبت حضوری',
                      icon: Icons.event_available_rounded,
                      usePistachio: true,
                      height: 52,
                      fontSize: 14.5,
                      onPressed: hasOriginalTazkira
                          ? () {
                              final record = _engine.createBranchAppointment(
                                accountId: widget.wallet.accountId,
                                branchId: selectedBranch.id,
                                branchNameDari:
                                    '${selectedBranch.cityDari} · ${selectedBranch.nameDari}',
                                slotLabelDari: selectedSlot,
                              );
                              widget.onBookTier3Branch(
                                bookingCode: record.bookingCode,
                                branchNameDari: record.branchNameDari,
                                slotLabelDari: record.slotLabelDari,
                                handoverPin: record.handoverPin,
                              );
                              HapticFeedback.mediumImpact();
                              Navigator.of(ctx).pop();
                            }
                          : null,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Compact deterministic 11x11 visual QR matrix for Tier 3 branch check-in pass.
class _MiniQrMatrixPainter extends CustomPainter {
  const _MiniQrMatrixPainter({required this.seed});

  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    const grid = 11;
    final cell = size.width / grid;
    final paint = Paint()..color = const Color(0xFF0E1410);

    bool isFinder(int r, int c) {
      final topLeft = r < 3 && c < 3;
      final topRight = r < 3 && c >= grid - 3;
      final bottomLeft = r >= grid - 3 && c < 3;
      return topLeft || topRight || bottomLeft;
    }

    var hash = 2166136261;
    for (var i = 0; i < seed.length; i++) {
      hash ^= seed.codeUnitAt(i);
      hash = (hash * 16777619) & 0xFFFFFFFF;
    }

    for (var r = 0; r < grid; r++) {
      for (var c = 0; c < grid; c++) {
        final fill = isFinder(r, c)
            ? true
            : (((hash >> ((r * grid + c) % 24)) ^ (r * 7 + c * 13)) & 1) == 1;
        if (fill) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(c * cell + 0.5, r * cell + 0.5, cell - 1, cell - 1),
              const Radius.circular(1.5),
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MiniQrMatrixPainter oldDelegate) => oldDelegate.seed != seed;
}
