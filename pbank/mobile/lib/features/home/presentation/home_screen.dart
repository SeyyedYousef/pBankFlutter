import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// 1:1 Pixel-Exact Clone of `App.tsx` Home Header + `src/components/HomeTab.tsx`.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.wallet,
    required this.transactions,
    required this.onTapSend,
    required this.onTapReceive,
    required this.onTapUndo,
    this.onTapTopUp,
    this.beneficiaries = const <BeneficiaryEntity>[],
    this.premiumSettings = const PremiumSettingsEntity(),
    this.balanceHidden = false,
    this.onToggleBalanceHidden,
    this.onOpenHistory,
    this.onOpenPremium,
    this.onOpenSupport,
    this.onOpenScanner,
    this.onTapAvatarProfile,
    this.onQuickSendToContact,
    this.onBoostBeneficiaryToFirst,
  });

  final WalletAccountEntity wallet;
  final List<TransactionRecordEntity> transactions;
  final VoidCallback onTapSend;
  final VoidCallback onTapReceive;
  final VoidCallback? onTapTopUp;
  final ValueChanged<String> onTapUndo;
  final List<BeneficiaryEntity> beneficiaries;
  final PremiumSettingsEntity premiumSettings;
  final bool balanceHidden;
  final VoidCallback? onToggleBalanceHidden;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenPremium;
  final VoidCallback? onOpenSupport;
  final VoidCallback? onOpenScanner;
  final VoidCallback? onTapAvatarProfile;
  final ValueChanged<BeneficiaryEntity>? onQuickSendToContact;
  final ValueChanged<String>? onBoostBeneficiaryToFirst;

  List<BeneficiaryEntity> _getSmartFiveContacts() {
    final members = beneficiaries.where((BeneficiaryEntity b) => b.isPBankMember).toList()
      ..sort((BeneficiaryEntity a, BeneficiaryEntity b) {
        final cmpTime = b.lastInteractionAt.compareTo(a.lastInteractionAt);
        if (cmpTime != 0) return cmpTime;
        return b.interactionScore.compareTo(a.interactionScore);
      });
    return members.take(5).toList();
  }

  Widget _resolveTransactionVisual(
    BuildContext context,
    TransactionRecordEntity tx,
    int idx,
    PBankPalette p,
  ) {
    final matchedIdx = beneficiaries.indexWhere(
      (BeneficiaryEntity b) => b.nameDari == tx.counterpartyName,
    );
    if (matchedIdx != -1) {
      final contact = beneficiaries[matchedIdx];
      final isContactPremium = premiumSettings.premiumContactIds.contains(contact.id);
      return PremiumAvatarAura(
        isPremium: isContactPremium,
        auraColorId: premiumSettings.auraColorId,
        sizePreset: 'md',
        showCornerBlueTick: false,
        isOnline: contact.isOnline,
        showOnlineDot: true,
        cutoutBackgroundColor: p.surface,
        child: RefContactCharacterAvatar(
          index: matchedIdx,
          photoAsset: contact.avatarAsset,
          fallbackName: contact.nameDari,
          size: 42,
        ),
      );
    }

    final name = tx.counterpartyName;
    if (name.contains('روشن')) {
      return const RefTransactionBrandIconSvg(variant: 'roshan', size: 46);
    }
    if (name.contains('اتصالات') || name.contains('بسته')) {
      return const RefTransactionBrandIconSvg(variant: 'etisalat', size: 46);
    }
    if (name.contains('برق') || name.contains('برشنا')) {
      return const RefTransactionBrandIconSvg(variant: 'breshna', size: 46);
    }
    if (tx.isInbound) {
      return const RefTransactionBrandIconSvg(variant: 'incoming', size: 46);
    }
    return RefTransactionBrandIconSvg(
      variant: idx.isEven ? 'outgoing' : 'transfer',
      size: 46,
    );
  }

  static void showOfficialReceiptSheet({
    required BuildContext context,
    required TransactionRecordEntity tx,
    required WalletAccountEntity wallet,
    required PremiumSettingsEntity premium,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OfficialReceiptModalSheet(
        tx: tx,
        wallet: wallet,
        premium: premium,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final recentTx = transactions.take(4).toList();
    final smartFive = _getSmartFiveContacts();
    final activeUndoTx = transactions
        .where(
          (TransactionRecordEntity t) =>
              t.status == TransferPhaseStatus.pendingUndoWindow && t.undoRemainingSeconds > 0,
        )
        .firstOrNull;

    final headerDisplayName = wallet.isKycVerified
        ? wallet.fullNameDari
        : (wallet.pbankAlias.isNotEmpty ? wallet.pbankAlias : 'user1243');

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: <Widget>[
            // ==================== TOP CANVAS (`App.tsx` Header + `HomeTab.tsx` Top Canvas) ====================
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // 0. Top Bar (`App.tsx` lines 503–577)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: onTapAvatarProfile,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                PremiumAvatarAura(
                                  isPremium: wallet.isPremium,
                                  auraColorId: premiumSettings.auraColorId,
                                  sizePreset: 'md',
                                  showCornerBlueTick: wallet.isPremium,
                                  isOnline: true,
                                  showOnlineDot: wallet.isPremium,
                                  cutoutBackgroundColor: p.surface,
                                  child: UserAvatarRender(
                                    avatarAsset: wallet.avatarAsset,
                                    fallbackName: headerDisplayName,
                                    size: 44,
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
                                          Flexible(
                                            child: Text(
                                              headerDisplayName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'Vazirmatn',
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                                color: p.textPrimary,
                                                height: 1.25,
                                              ),
                                            ),
                                          ),
                                          if (wallet.isKycVerified || wallet.isPremium) ...<Widget>[
                                            const SizedBox(width: 6),
                                            const TelegramVerifiedBadgeSvg(size: 16),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        wallet.isPremium
                                            ? 'پیشگام پریمیوم · خوش آمدید'
                                            : 'سلام، خوش آمدید',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 13,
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
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => (onTapTopUp ?? onTapReceive).call(),
                              child: Container(
                                height: 38,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: p.pistachioSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: p.pistachioInk.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(Icons.add_rounded, size: 17, color: p.pistachioInk),
                                    const SizedBox(width: 3),
                                    Text(
                                      'شارژ حساب',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PBankCircleIconButton(
                              tooltip: 'پشتیبانی آنلاین',
                              onTap: () => onOpenSupport?.call(),
                              child: SupportHeadsetIconSvg(
                                color: p.textPrimary,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // 1 & 2. Portfolio Balance Hero + Primary Actions over Afghan Banknote Landmark Engraving
                    Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          top: -10,
                          bottom: -8,
                          left: -18,
                          right: -18,
                          child: AfghanBanknoteLandmarkEngraving(
                            isDark: p.isDark,
                            inkColor: p.textSecondary,
                            accentColor: p.pistachioInk,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'موجودی کل',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        GestureDetector(
                                          onTap: onToggleBalanceHidden,
                                          behavior: HitTestBehavior.opaque,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Directionality(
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
                                                    balanceHidden
                                                        ? '••••••'
                                                        : AfghanDariFormatters.formatWebAfn(
                                                            wallet.balanceAfn,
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
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        PBankCircleIconButton(
                                          tooltip: 'اسکن کد QR',
                                          onTap: () => (onOpenScanner ?? onTapReceive).call(),
                                          child: ScannerViewfinderIconSvg(
                                            color: p.textPrimary,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        PBankCircleIconButton(
                                          tooltip: 'مشاهده موجودی',
                                          onTap: () => onToggleBalanceHidden?.call(),
                                          child: BalancePrivacyEyeIconSvg(
                                            hidden: balanceHidden,
                                            color: p.textPrimary,
                                            size: 20,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: PBankPrimaryPillButton(
                                      height: 52,
                                      usePistachio: true,
                                      label: 'پرداخت / ارسال',
                                      leadingWidget: wallet.isKycVerified
                                          ? RefTransferCircleIconSvg(
                                              color: p.pistachioOnFill,
                                              size: 20,
                                            )
                                          : Icon(
                                              Icons.lock_outline_rounded,
                                              size: 18,
                                              color: p.pistachioOnFill,
                                            ),
                                      onPressed: onTapSend,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: PBankPrimaryPillButton(
                                      height: 52,
                                      usePistachio: false,
                                      label: 'دریافت پول',
                                      leadingWidget: RefRequestCircleIconSvg(
                                        color: p.pistachioInk,
                                        size: 20,
                                      ),
                                      onPressed: onTapReceive,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // 3. Side-by-Side Premium Plan Card (94px Platinum) & Smart 5 Contacts Card (Solid Pistachio!)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // Right Card in RTL: خرید پریمیوم / پریمیوم فعال
                          SizedBox(
                            width: 94,
                            child: PBankPlatinumCard(
                              borderRadius: 22,
                              borderColor: wallet.isPremium
                                  ? const Color(0x8CA8E66B)
                                  : const Color(0xFF272F2A),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                              onTap: onOpenPremium,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  const RefGetPlanCrownBadgeSvg(size: 40),
                                  const SizedBox(height: 8),
                                  Text(
                                    wallet.isPremium ? 'پریمیوم فعال' : 'خرید پریمیوم',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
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
                          const SizedBox(width: 10),
                          // Left Card in RTL: Solid Pistachio Smart 5 Contacts Card
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                              decoration: BoxDecoration(
                                color: p.pistachioFill,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      Flexible(
                                        child: Text(
                                          wallet.isPremium && premiumSettings.stealthGhostMode
                                              ? 'ارسال سریع · مخاطبین • حالت مخفی'
                                              : 'ارسال سریع · مخاطبین',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xFF0E2412),
                                          ),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: onTapSend,
                                        child: const Text(
                                          'همه ←',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xD90E2412),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (smartFive.isEmpty)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: onTapSend,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0x140E2412),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: const Row(
                                          children: <Widget>[
                                            Icon(
                                              Icons.person_add_alt_1_outlined,
                                              size: 18,
                                              color: Color(0xFF0E2412),
                                            ),
                                            SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'افزودن مخاطب برای انتقال یک‌لمسی',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Vazirmatn',
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF0E2412),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  else
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: <Widget>[
                                        for (var idx = 0; idx < smartFive.length; idx++)
                                          Expanded(
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                final person = smartFive[idx];
                                                onBoostBeneficiaryToFirst?.call(person.id);
                                                onQuickSendToContact?.call(person);
                                              },
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: <Widget>[
                                                  PremiumAvatarAura(
                                                    isPremium: premiumSettings.premiumContactIds
                                                        .contains(smartFive[idx].id),
                                                    auraColorId: premiumSettings.auraColorId,
                                                    sizePreset: 'sm',
                                                    showCornerBlueTick: premiumSettings
                                                        .premiumContactIds
                                                        .contains(smartFive[idx].id),
                                                    isOnline: smartFive[idx].isOnline,
                                                    showOnlineDot: wallet.isPremium,
                                                    cutoutBackgroundColor: p.pistachioFill,
                                                    child: RefContactCharacterAvatar(
                                                      index: idx,
                                                      photoAsset: smartFive[idx].avatarAsset,
                                                      fallbackName: smartFive[idx].nameDari,
                                                      size: 35,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    smartFive[idx].nameDari.split(' ').first,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontFamily: 'Vazirmatn',
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: Color(0xFF0E2412),
                                                      height: 1.0,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 4. Universal 10-Second Undo Transfer Banner (`HomeTab.tsx` lines 350–377)
                    if (activeUndoTx != null) ...<Widget>[
                      const SizedBox(height: 14),
                      PBankPlatinumCard(
                        borderRadius: 22,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'فرصت لغو انتقال (${AfghanDariFormatters.toDariDigits(activeUndoTx.undoRemainingSeconds.toString())} ثانیه)',
                                    style: const TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFA8E66B),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'انتقال ${AfghanDariFormatters.formatWebAfn(activeUndoTx.amountAfn)} افغانی به ${activeUndoTx.counterpartyName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xD9FFFFFF),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              height: 40,
                              child: ElevatedButton.icon(
                                onPressed: () => onTapUndo(activeUndoTx.id),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFA3E063),
                                  foregroundColor: const Color(0xFF0E2412),
                                  elevation: 0,
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                ),
                                icon: const Icon(Icons.undo_rounded, size: 16),
                                label: const Text(
                                  'لغو انتقال',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ==================== BOTTOM HAIRLINE PULSE LEDGER (`HomeTab.tsx` lines 381–513) ====================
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              'تراکنش‌های اخیر',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: onOpenHistory,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Text(
                                'صورت‌حساب ←',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.pistachioInk,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (recentTx.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 26),
                          decoration: BoxDecoration(
                            color: p.canvas,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: p.border),
                          ),
                          child: Column(
                            children: <Widget>[
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: p.pistachioSoft,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Icon(
                                  Icons.receipt_long_outlined,
                                  size: 24,
                                  color: p.pistachioInk,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'هنوز تراکنشی ثبت نشده است',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'با افزایش موجودی یا دریافت پول، تمامی انتقال‌ها و رسیدهای رسمی شما در این بخش ثبت می‌شوند.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  height: 1.55,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              PBankPrimaryPillButton(
                                height: 46,
                                fontSize: 13,
                                usePistachio: true,
                                icon: Icons.add_card_rounded,
                                label: 'افزایش موجودی حساب افغانی',
                                onPressed: () => (onTapTopUp ?? onTapReceive).call(),
                              ),
                            ],
                          ),
                        )
                      else
                        for (var idx = 0; idx < recentTx.length; idx++) ...<Widget>[
                          if (idx > 0) Divider(height: 1, thickness: 1, color: p.border),
                          _buildTxRow(context, recentTx[idx], idx, p),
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

  Widget _buildTxRow(
    BuildContext context,
    TransactionRecordEntity tx,
    int idx,
    PBankPalette p,
  ) {
    final matchedContact = beneficiaries
        .where((BeneficiaryEntity b) => b.nameDari == tx.counterpartyName)
        .firstOrNull;
    final isCounterpartyPremium = matchedContact != null &&
        premiumSettings.premiumContactIds.contains(matchedContact.id);
    final showReadCheck = matchedContact != null ||
        (wallet.isPremium && premiumSettings.readReceiptsEnabled && !tx.isInbound);

    return InkWell(
      onTap: () => showOfficialReceiptSheet(
        context: context,
        tx: tx,
        wallet: wallet,
        premium: premiumSettings,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: <Widget>[
            _resolveTransactionVisual(context, tx, idx, p),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          tx.counterpartyName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      if (isCounterpartyPremium) ...<Widget>[
                        const SizedBox(width: 6),
                        const TelegramVerifiedBadgeSvg(size: 16),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (matchedContact != null)
                    Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          TextSpan(
                            text: matchedContact.isOnline
                                ? 'آنلاین'
                                : (wallet.isPremium
                                    ? matchedContact.lastSeenDari
                                    : 'آخرین بازدید مخفی (ویژه پریمیوم)'),
                            style: TextStyle(
                              fontWeight: matchedContact.isOnline
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: matchedContact.isOnline
                                  ? p.pistachioInk
                                  : p.textSecondary,
                            ),
                          ),
                          TextSpan(
                            text: ' · ${tx.solarDateLabel}',
                            style: TextStyle(color: p.textSecondary),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: 'Vazirmatn', fontSize: 13),
                    )
                  else
                    Text(
                      '${tx.solarDateLabel} · ${tx.effectiveShariaLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: p.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${tx.isInbound ? '+' : '−'}${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} ؋',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: tx.isInbound ? p.pistachioInk : p.textPrimary,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (showReadCheck) ...<Widget>[
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.done_all_rounded, size: 14, color: p.pistachioInk),
                      const SizedBox(width: 4),
                      Text(
                        'دیده شد ${tx.readTimeDari}',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OfficialReceiptModalSheet extends StatefulWidget {
  const _OfficialReceiptModalSheet({
    required this.tx,
    required this.wallet,
    required this.premium,
  });

  final TransactionRecordEntity tx;
  final WalletAccountEntity wallet;
  final PremiumSettingsEntity premium;

  @override
  State<_OfficialReceiptModalSheet> createState() => _OfficialReceiptModalSheetState();
}

class _OfficialReceiptModalSheetState extends State<_OfficialReceiptModalSheet> {
  bool _copiedRef = false;
  bool _copiedSummary = false;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final isGolden = widget.wallet.isPremium && widget.premium.goldenReceiptEnabled;
    final fgPrimary = isGolden ? const Color(0xFFF3F5F2) : p.textPrimary;
    final fgSecondary = isGolden ? const Color(0xBF9EA9A1) : p.textSecondary;

    return Container(
      decoration: BoxDecoration(
        color: isGolden ? null : p.surface,
        gradient: isGolden ? PBankColors.royalGoldGradient : null,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: isGolden ? const Color(0x80F59E0B) : p.border,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isGolden ? Colors.white24 : p.border,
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
                        if (isGolden) ...<Widget>[
                          const Icon(
                            Icons.workspace_premium_rounded,
                            color: Color(0xFFF59E0B),
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            isGolden
                                ? 'رسید رسمی سلطنتی پیشگام پریمیوم'
                                : 'رسید رسمی پی‌بانک',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: isGolden ? 15.5 : 17,
                              fontWeight: FontWeight.w900,
                              color: isGolden ? const Color(0xFFFDE047) : fgPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const TelegramVerifiedBadgeSvg(size: 18),
                      ],
                    ),
                  ),
                  PBankCircleIconButton(
                    size: 40,
                    backgroundColor: isGolden ? Colors.white10 : p.subtle,
                    onTap: () => Navigator.of(context).pop(),
                    child: Icon(Icons.close_rounded, size: 18, color: fgPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  border: Border.symmetric(
                    horizontal: BorderSide(
                      color: isGolden ? Colors.white12 : p.border,
                    ),
                  ),
                ),
                child: Column(
                  children: <Widget>[
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '${widget.tx.isInbound ? '+' : '−'}${AfghanDariFormatters.formatWebAfn(widget.tx.amountAfn)} AFN',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: isGolden
                              ? const Color(0xFFFDE047)
                              : (widget.tx.isInbound ? p.pistachioInk : fgPrimary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${AfghanDariFormatters.numberToDariWords(widget.tx.amountAfn)} افغانی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: isGolden ? const Color(0xFFA8E66B) : p.pistachioInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          widget.tx.counterpartyName,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: fgPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const TelegramVerifiedBadgeSvg(size: 16),
                      ],
                    ),
                    if (widget.tx.memoDari.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        widget.tx.memoDari,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          color: fgSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _receiptRow('نوع تراکنش', widget.tx.effectiveShariaLabel, fgPrimary, fgSecondary),
              const SizedBox(height: 8),
              _receiptRow('زمان ثبت', widget.tx.solarDateLabel, fgPrimary, fgSecondary),
              const SizedBox(height: 8),
              _receiptRow(
                'شماره موبایل شما در رسید',
                AfghanDariFormatters.formatPhoneForReceipt(
                  widget.wallet.phone,
                  hideForPrivacy: widget.wallet.isPremium && widget.premium.hidePhoneInReceipts,
                ),
                fgPrimary,
                fgSecondary,
                ltrValue: true,
              ),
              const SizedBox(height: 8),
              _receiptRow(
                'کارمزد',
                '۰ افغانی (رایگان)',
                isGolden ? const Color(0xFFA8E66B) : p.pistachioInk,
                fgSecondary,
              ),
              const SizedBox(height: 10),
              Divider(color: isGolden ? Colors.white12 : p.border, height: 1),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'کد پیگیری',
                    style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13.5, color: fgSecondary),
                  ),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: widget.tx.referenceCode));
                      setState(() => _copiedRef = true);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            widget.tx.referenceCode,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isGolden ? const Color(0xFFFDE047) : p.pistachioInk,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          _copiedRef ? Icons.check_rounded : Icons.copy_rounded,
                          size: 15,
                          color: isGolden ? const Color(0xFFFDE047) : p.pistachioInk,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PBankPrimaryPillButton(
                      height: 52,
                      usePistachio: false,
                      icon: _copiedSummary ? Icons.check_rounded : Icons.share_outlined,
                      label: _copiedSummary ? 'کپی شد' : 'کپی رسید',
                      onPressed: () {
                        final text =
                            'رسید رسمی پی‌بانک ✓\nطرف حساب: ${widget.tx.counterpartyName}\nمبلغ: ${AfghanDariFormatters.formatWebAfn(widget.tx.amountAfn)} افغانی\nکد پیگیری: ${widget.tx.referenceCode}';
                        Clipboard.setData(ClipboardData(text: text));
                        setState(() => _copiedSummary = true);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PBankPrimaryPillButton(
                      height: 52,
                      usePistachio: true,
                      label: 'بستن',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _receiptRow(
    String label,
    String value,
    Color valueColor,
    Color labelColor, {
    bool ltrValue = false,
  }) {
    final valText = Text(
      value,
      style: TextStyle(
        fontFamily: 'Vazirmatn',
        fontSize: 13.5,
        fontWeight: FontWeight.w800,
        color: valueColor,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13.5, color: labelColor),
        ),
        ltrValue
            ? Directionality(textDirection: TextDirection.ltr, child: valText)
            : valText,
      ],
    );
  }
}
