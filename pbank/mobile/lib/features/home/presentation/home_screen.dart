import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../../premium/domain/premium_plan_usecase.dart';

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
    this.onQuickAddAndSend,
    this.onBoostBeneficiaryToFirst,
    this.onToggleTopContact,
    this.onAddContact,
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
  final void Function(String nameDari, String phone, String avatarAsset)? onQuickAddAndSend;
  final ValueChanged<String>? onBoostBeneficiaryToFirst;
  final ValueChanged<String>? onToggleTopContact;
  final void Function(String nameDari, String phone)? onAddContact;

  List<BeneficiaryEntity> _getSmartFiveContacts() {
    final pinned = beneficiaries
        .where((BeneficiaryEntity b) => b.isPBankMember && b.isFavorite)
        .toList();
    return pinned.take(5).toList();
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
      final isContactPremium =
          premiumSettings.premiumContactIds.contains(contact.id) || tx.issuerIsPremium;
      final contactAura = tx.issuerAuraColorId.isNotEmpty
          ? tx.issuerAuraColorId
          : premiumSettings.auraForContact(contact.id);
      return PremiumAvatarAura(
        isPremium: isContactPremium,
        auraColorId: contactAura,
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

    final isVoided = tx.status == TransferPhaseStatus.voidedByUndo;
    final name = tx.counterpartyName;
    final cat = tx.category.toLowerCase();

    final Color tileBg;
    final Color iconColor;
    final IconData icon;

    if (isVoided) {
      tileBg = p.warningSoft;
      iconColor = p.warning;
      icon = Icons.undo_rounded;
    } else if (cat == 'reward' || name.contains('پاداش') || name.contains('جایزه')) {
      tileBg = p.isDark ? p.pistachioSoft : const Color(0xFFE9F7E4);
      iconColor = p.pistachioInk;
      icon = Icons.workspace_premium_outlined;
    } else if (tx.isInbound) {
      tileBg = p.isDark ? p.pistachioSoft : const Color(0xFFE9F7E4);
      iconColor = p.pistachioInk;
      icon = Icons.south_west_rounded;
    } else if (cat == 'electricity' || name.contains('برشنا') || name.contains('برق')) {
      tileBg = p.isDark ? p.subtle : const Color(0xFFF3F5F2);
      iconColor = p.textPrimary;
      icon = Icons.bolt_rounded;
    } else if (cat == 'mobile_credit' ||
        name.contains('روشن') ||
        name.contains('اتصالات') ||
        name.contains('افغان بی‌سیم') ||
        name.contains('سلام') ||
        name.contains('اتوما') ||
        name.contains('کریدت') ||
        name.contains('بسته')) {
      tileBg = p.isDark ? p.subtle : const Color(0xFFF3F5F2);
      iconColor = p.textPrimary;
      icon = Icons.phone_android_rounded;
    } else {
      tileBg = p.isDark ? p.subtle : const Color(0xFFF3F5F2);
      iconColor = p.textPrimary;
      icon = Icons.north_east_rounded;
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: tileBg,
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 20, color: iconColor),
    );
  }

  static void showOfficialReceiptSheet({
    required BuildContext context,
    required TransactionRecordEntity tx,
    required WalletAccountEntity wallet,
    required PremiumSettingsEntity premium,
    VoidCallback? onOpenPremium,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OfficialReceiptModalSheet(
        tx: tx,
        wallet: wallet,
        premium: premium,
        onOpenPremium: onOpenPremium,
      ),
    );
  }

  void _openContactsManagerSheet(BuildContext context, {String initialMode = 'list'}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ContactsManagerModalSheet(
        initialContacts: beneficiaries,
        premiumSettings: premiumSettings,
        isWalletPremium: wallet.isPremium,
        initialMode: initialMode,
        onAddContact: onAddContact,
        onToggleTopContact: onToggleTopContact,
        onSelectContactToSend: (BeneficiaryEntity person) {
          onBoostBeneficiaryToFirst?.call(person.id);
          onQuickSendToContact?.call(person);
        },
      ),
    );
  }

  Widget _buildQuickContactSlot({
    required BuildContext context,
    required int slotIdx,
    required List<BeneficiaryEntity> smartFive,
    required PBankPalette p,
  }) {
    // 1. User's own pinned Top Contact slot -> 1-tap send money
    if (slotIdx < smartFive.length) {
      final person = smartFive[slotIdx];
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          onBoostBeneficiaryToFirst?.call(person.id);
          onQuickSendToContact?.call(person);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            PremiumAvatarAura(
              isPremium: premiumSettings.premiumContactIds.contains(person.id),
              auraColorId: premiumSettings.auraForContact(person.id),
              sizePreset: 'sm',
              showCornerBlueTick: premiumSettings.premiumContactIds.contains(person.id),
              isOnline: person.isOnline,
              showOnlineDot: true,
              cutoutBackgroundColor: p.surface,
              child: RefContactCharacterAvatar(
                index: slotIdx,
                photoAsset: person.avatarAsset,
                fallbackName: person.nameDari,
                size: 36,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              person.nameDari.split(' ').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
                height: 1.05,
              ),
            ),
          ],
        ),
      );
    }

    // 2. Empty top-contact slot -> clean minimal `+` button that opens the Top Contacts editor
    final isPrimaryAdd = slotIdx == smartFive.length;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openContactsManagerSheet(
        context,
        initialMode: 'edit_top',
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isPrimaryAdd ? p.pistachioSoft : p.subtle,
              border: Border.all(
                color: isPrimaryAdd
                    ? p.pistachioInk.withValues(alpha: 0.45)
                    : p.border,
                width: 1.15,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.add_rounded,
              size: 18,
              color: isPrimaryAdd ? p.pistachioInk : p.textTertiary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isPrimaryAdd ? 'افزودن' : 'خالی',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              fontWeight: isPrimaryAdd ? FontWeight.w700 : FontWeight.w600,
              color: isPrimaryAdd ? p.pistachioInk : p.textTertiary,
              height: 1.05,
            ),
          ),
        ],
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
            SliverToBoxAdapter(
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: AfghanBanknoteLandmarkEngraving(
                      isDark: p.isDark,
                      inkColor: p.textSecondary,
                      accentColor: p.pistachioInk,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(21, 13, 21, 21),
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
                                const SizedBox(width: 13),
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
                                                fontWeight: FontWeight.w700,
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
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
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

                    const SizedBox(height: 21),

                    // 1 & 2. Portfolio Balance Hero + Primary Actions floating cleanly over the full-height Banknote Engraving
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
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
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                color: p.pistachioInk,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'موجودی کل',
                                              style: TextStyle(
                                                fontFamily: 'Vazirmatn',
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: p.textPrimary.withValues(alpha: 0.85),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        GestureDetector(
                                          onTap: onToggleBalanceHidden,
                                          behavior: HitTestBehavior.opaque,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment: CrossAxisAlignment.center,
                                              children: <Widget>[
                                                Directionality(
                                                  textDirection: TextDirection.ltr,
                                                  child: Text(
                                                    balanceHidden
                                                        ? '••••••'
                                                        : AfghanDariFormatters.formatWebAfn(
                                                            wallet.balanceAfn,
                                                          ),
                                                    style: TextStyle(
                                                      fontFamily: 'Vazirmatn',
                                                      fontSize: 48,
                                                      height: 1.0,
                                                      letterSpacing: -0.9,
                                                      fontWeight: FontWeight.w800,
                                                      color: p.textPrimary,
                                                      fontFeatures: const <FontFeature>[
                                                        FontFeature.tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: p.pistachioSoft,
                                                    borderRadius: BorderRadius.circular(10),
                                                    border: Border.all(
                                                      color: p.pistachioInk.withValues(alpha: 0.30),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    'افغانی',
                                                    style: TextStyle(
                                                      fontFamily: 'Vazirmatn',
                                                      fontSize: 14.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: p.pistachioInk,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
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
                              const SizedBox(height: 21),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: PBankPrimaryPillButton(
                                      height: 55,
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
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: PBankPrimaryPillButton(
                                      height: 55,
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

                    const SizedBox(height: 16),

                    // 3. Side-by-Side Premium Plan Card (Obsidian Platinum) & Smart 5 Contacts Card (Architectural Platinum Surface)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // Right Card in RTL: خرید پریمیوم / پریمیوم فعال
                          SizedBox(
                            width: 100,
                            child: PBankPlatinumCard(
                              borderRadius: 21,
                              borderColor: wallet.isPremium
                                  ? const Color(0x8CA8E66B)
                                  : const Color(0xFF2A332D),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
                              onTap: onOpenPremium,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  const RefGetPlanCrownBadgeSvg(size: 38),
                                  const SizedBox(height: 8),
                                  Text(
                                    wallet.isPremium ? 'پریمیوم فعال' : 'خرید پریمیوم',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFF3F5F2),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Left Card in RTL: Architectural Platinum Smart 5 Contacts Card (human-crafted 5 slots)
                          Expanded(
                            child: PBankSurfaceCard(
                              borderRadius: 21,
                              surfaceColor: p.surface.withValues(alpha: p.isDark ? 0.92 : 0.94),
                              padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerRight,
                                          child: Text.rich(
                                            TextSpan(
                                              children: <InlineSpan>[
                                                TextSpan(
                                                  text: 'ارسال سریع',
                                                  style: TextStyle(
                                                    fontFamily: 'Vazirmatn',
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: p.textPrimary,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text:
                                                      ' (${AfghanDariFormatters.toDariDigits(smartFive.length.toString())}/۵)',
                                                  style: TextStyle(
                                                    fontFamily: 'Vazirmatn',
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: p.pistachioInk,
                                                    fontFeatures: const <FontFeature>[
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            maxLines: 1,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () => _openContactsManagerSheet(context),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                            vertical: 2,
                                          ),
                                          child: Text(
                                            'لیست مخاطبین ←',
                                            maxLines: 1,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: p.pistachioInk,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      for (var slotIdx = 0; slotIdx < 5; slotIdx++)
                                        Expanded(
                                          child: _buildQuickContactSlot(
                                            context: context,
                                            slotIdx: slotIdx,
                                            smartFive: smartFive,
                                            p: p,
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
                                      fontWeight: FontWeight.w700,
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
                              height: 44,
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
                                    fontWeight: FontWeight.w700,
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
                ],
              ),
            ),

            // ==================== BOTTOM HAIRLINE PULSE LEDGER (`HomeTab.tsx`) ====================
            SliverFillRemaining(
              hasScrollBody: false,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  boxShadow: p.isDark
                      ? const <BoxShadow>[]
                      : const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x0D0E1711),
                            blurRadius: 28,
                            offset: Offset(0, -8),
                          ),
                        ],
                ),
                child: Material(
                  color: p.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    side: BorderSide(
                      color: p.isDark ? p.border : p.border.withValues(alpha: 0.72),
                      width: p.isDark ? 1.0 : 0.75,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: p.border,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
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
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: onOpenHistory,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                child: Text(
                                  'همه تراکنش‌ها ←',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.pistachioInk,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (recentTx.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 52,
                                  height: 52,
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
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 280),
                                  child: Text(
                                    'پس از اولین دریافت یا ارسال پول، فهرست تراکنش‌ها و رسیدهای رسمی شما اینجا نمایش داده می‌شود.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      height: 1.55,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                PBankPrimaryPillButton(
                                  height: 48,
                                  fontSize: 13.5,
                                  usePistachio: false,
                                  icon: Icons.add_card_rounded,
                                  label: 'افزایش موجودی حساب افغانی',
                                  onPressed: () => (onTapTopUp ?? onTapReceive).call(),
                                ),
                              ],
                            ),
                          )
                        else
                          for (var idx = 0; idx < recentTx.length; idx++) ...<Widget>[
                            if (idx > 0)
                              Divider(
                                height: 1,
                                thickness: 0.9,
                                indent: 58,
                                color: p.border.withValues(alpha: 0.72),
                              ),
                            _buildTxRow(context, recentTx[idx], idx, p),
                          ],
                      ],
                    ),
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
    final isCounterpartyPremium = tx.issuerIsPremium ||
        (matchedContact != null &&
            premiumSettings.premiumContactIds.contains(matchedContact.id));
    final showReadCheck = matchedContact != null ||
        (wallet.isPremium && premiumSettings.readReceiptsEnabled && !tx.isInbound);
    final receiptDecision = const ResolvePremiumReceiptPresentationUseCase().resolve(
      tx: tx,
      viewerIsPremium: wallet.isPremium,
      viewerSettings: premiumSettings,
    );
    final specialVisuals = receiptDecision.isSpecialPremiumReceipt
        ? PremiumReceiptThemeVisuals.of(receiptDecision.themeId)
        : null;

    return InkWell(
      onTap: () => showOfficialReceiptSheet(
        context: context,
        tx: tx,
        wallet: wallet,
        premium: premiumSettings,
        onOpenPremium: onOpenPremium,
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
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      if (isCounterpartyPremium) ...<Widget>[
                        const SizedBox(width: 6),
                        const TelegramVerifiedBadgeSvg(size: 16),
                      ],
                      if (receiptDecision.isSpecialPremiumReceipt) ...<Widget>[
                        const SizedBox(width: 5),
                        Icon(
                          receiptDecision.hasGiftEnvelope
                              ? Icons.card_giftcard_rounded
                              : Icons.workspace_premium_rounded,
                          size: 15,
                          color: p.isDark
                              ? specialVisuals!.accentColor
                              : const Color(0xFFB45309),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    receiptDecision.hasGiftEnvelope
                        ? 'پاکت هدیه ویژه — ${tx.solarDateLabel}'
                        : receiptDecision.showViralPremiumInvite
                            ? 'رسید ویژه پریمیوم — ${tx.solarDateLabel}'
                            : '${tx.solarDateLabel} — ${tx.effectiveShariaLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: receiptDecision.isSpecialPremiumReceipt
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: receiptDecision.isSpecialPremiumReceipt
                          ? (p.isDark ? specialVisuals!.accentColor : const Color(0xFFB45309))
                          : p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  '${tx.isInbound ? '+' : '−'}${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} افغانی',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: tx.status == TransferPhaseStatus.voidedByUndo
                        ? p.textTertiary
                        : (tx.isInbound ? p.pistachioInk : p.textPrimary),
                    decoration: tx.status == TransferPhaseStatus.voidedByUndo
                        ? TextDecoration.lineThrough
                        : null,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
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
                          fontWeight: FontWeight.w600,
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
    this.onOpenPremium,
  });

  final TransactionRecordEntity tx;
  final WalletAccountEntity wallet;
  final PremiumSettingsEntity premium;
  final VoidCallback? onOpenPremium;

  @override
  State<_OfficialReceiptModalSheet> createState() => _OfficialReceiptModalSheetState();
}

class _OfficialReceiptModalSheetState extends State<_OfficialReceiptModalSheet> {
  static const ResolvePremiumReceiptPresentationUseCase _receiptResolver =
      ResolvePremiumReceiptPresentationUseCase();

  bool _copiedRef = false;
  bool _copiedSummary = false;
  bool _envelopeOpened = false;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final decision = _receiptResolver.resolve(
      tx: widget.tx,
      viewerIsPremium: widget.wallet.isPremium,
      viewerSettings: widget.premium,
    );
    final isSpecial = decision.isSpecialPremiumReceipt;
    final visuals = PremiumReceiptThemeVisuals.of(decision.themeId);
    final themeMeta = PremiumCatalog.resolveTheme(decision.themeId);
    final envelopeMeta = decision.hasGiftEnvelope
        ? PremiumCatalog.resolveEnvelope(decision.giftEnvelopeId)
        : null;

    final fgPrimary = isSpecial ? const Color(0xFFF3F5F2) : p.textPrimary;
    final fgSecondary = isSpecial ? const Color(0xC7B6C1B8) : p.textSecondary;
    final accent = isSpecial ? visuals.accentColor : p.pistachioInk;
    final secondaryAccent = isSpecial ? visuals.secondaryAccentColor : p.pistachioInk;
    final cryptoSeal = PremiumReceiptCryptoProofEngine.computeReceiptAuthenticitySeal(
      referenceCode: widget.tx.referenceCode,
      amountAfn: widget.tx.amountAfn,
      counterpartyAlias: widget.tx.counterpartyAlias,
      isInbound: widget.tx.isInbound,
      themeId: isSpecial ? decision.themeId : 'standard',
    );

    return Container(
      decoration: BoxDecoration(
        color: isSpecial ? null : p.surface,
        gradient: isSpecial ? visuals.gradient : null,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: isSpecial ? visuals.borderColor : p.border,
            width: isSpecial ? 1.4 : 1.0,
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
                    color: isSpecial ? Colors.white24 : p.border,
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
                        if (isSpecial) ...<Widget>[
                          Icon(
                            Icons.workspace_premium_rounded,
                            color: accent,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            isSpecial
                                ? (decision.showViralPremiumInvite
                                    ? 'رسید ویژه از عضو پی‌بانک پریمیوم'
                                    : decision.certificateHeaderDari)
                                : 'رسید رسمی پی‌بانک',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: isSpecial ? 15 : 17,
                              fontWeight: FontWeight.w800,
                              color: isSpecial ? accent : fgPrimary,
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
                    backgroundColor: isSpecial ? Colors.white10 : p.subtle,
                    onTap: () => Navigator.of(context).pop(),
                    child: Icon(Icons.close_rounded, size: 18, color: fgPrimary),
                  ),
                ],
              ),

              if (isSpecial) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: visuals.badgeFillColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: visuals.borderColor.withValues(alpha: 0.65)),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.verified_rounded, size: 16, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          decision.issuerSealDari,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ),
                      Text(
                        themeMeta.titleDari,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: fgSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  border: Border.symmetric(
                    horizontal: BorderSide(
                      color: isSpecial ? Colors.white12 : p.border,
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
                          fontWeight: FontWeight.w800,
                          color: isSpecial
                              ? accent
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
                        fontWeight: FontWeight.w600,
                        color: secondaryAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          widget.tx.counterpartyName,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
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
                        textAlign: TextAlign.center,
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

              // Interactive Digital Gift Envelope (for Premium transfers sent with an envelope)
              if (envelopeMeta != null) ...<Widget>[
                const SizedBox(height: 12),
                GestureDetector(
                  key: const Key('receipt_gift_envelope_card'),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _envelopeOpened = !_envelopeOpened);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: visuals.badgeFillColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: visuals.borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              _envelopeOpened
                                  ? Icons.drafts_rounded
                                  : Icons.card_giftcard_rounded,
                              size: 18,
                              color: accent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                envelopeMeta.titleDari,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: fgPrimary,
                                ),
                              ),
                            ),
                            Text(
                              _envelopeOpened ? 'بستن' : 'باز کردن پاکت',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                        if (_envelopeOpened) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            (widget.tx.giftNoteDari ?? '').trim().isNotEmpty
                                ? widget.tx.giftNoteDari!
                                : envelopeMeta.defaultGreetingDari,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              height: 1.55,
                              fontWeight: FontWeight.w600,
                              color: fgPrimary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),
              _receiptRow('نوع تراکنش', widget.tx.effectiveShariaLabel, fgPrimary, fgSecondary),
              const SizedBox(height: 8),
              _receiptRow('زمان ثبت', widget.tx.solarDateLabel, fgPrimary, fgSecondary),
              const SizedBox(height: 8),
              if (isSpecial) ...<Widget>[
                _receiptRow(
                  'گواهی اصالت رسید',
                  themeMeta.titleDari,
                  accent,
                  fgSecondary,
                ),
                const SizedBox(height: 8),
              ],
              _receiptRow(
                'شماره موبایل ثبت‌شده',
                AfghanDariFormatters.formatPhoneForReceipt(
                  widget.wallet.phone,
                  hideForPrivacy: false,
                ),
                fgPrimary,
                fgSecondary,
                ltrValue: true,
              ),
              const SizedBox(height: 8),
              _receiptRow(
                'کارمزد',
                '۰ افغانی (رایگان)',
                secondaryAccent,
                fgSecondary,
              ),
              const SizedBox(height: 10),
              Divider(color: isSpecial ? Colors.white12 : p.border, height: 1),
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
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          _copiedRef ? Icons.check_rounded : Icons.copy_rounded,
                          size: 15,
                          color: accent,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.verified_user_outlined, size: 15, color: secondaryAccent),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'نشان رمزی اصالت (ضدجعل)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              color: fgSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: cryptoSeal));
                      setState(() => _copiedRef = true);
                    },
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        cryptoSeal,
                        key: const Key('receipt_crypto_seal_text'),
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: secondaryAccent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Viral Growth Strip shown ONLY to non-premium recipients viewing a Premium sender's receipt
              if (decision.showViralPremiumInvite) ...<Widget>[
                const SizedBox(height: 16),
                Container(
                  key: const Key('receipt_viral_premium_invite'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: visuals.borderColor.withValues(alpha: 0.55)),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.auto_awesome_rounded, size: 20, color: accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'ارسال‌شده با پی‌بانک پریمیوم',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: fgPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'شما هم می‌توانید رسیدهای خاص، پاکت هدیه و هاله نورانی داشته باشید.',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                height: 1.4,
                                color: fgSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.onOpenPremium != null) ...<Widget>[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onOpenPremium?.call();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'مشاهده مزایا',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0E1711),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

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
                            '${isSpecial ? 'رسید ویژه پی‌بانک پریمیوم (${themeMeta.titleDari})' : 'رسید رسمی پی‌بانک'} ✓\nطرف حساب: ${widget.tx.counterpartyName}\nمبلغ: ${AfghanDariFormatters.formatWebAfn(widget.tx.amountAfn)} افغانی\nکد پیگیری: ${widget.tx.referenceCode}\nنشان اصالت رمزی: $cryptoSeal';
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
        fontWeight: FontWeight.w700,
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

/// Ultra-Minimal Phonebook Contacts Directory (`مخاطبین من`):
/// - Shows ONLY the user's own synced phonebook contacts (`مخاطبین گوشی شما`).
/// - Clearly distinguishes PBank members (`در پی‌بانک` -> `ارسال پول`) from non-PBank contacts (`عضو نیست` -> `دعوت`).
/// - Top Contacts (`مخاطبین برتر`) are NOT inline-cluttered; a dedicated `ویرایش مخاطبین برتر` button opens the Top-5 editor mode.
/// - Bottom-Left circular Floating Action Button (`FAB`) opens the dedicated `افزودن مخاطب جدید` screen.
class _ContactsManagerModalSheet extends StatefulWidget {
  const _ContactsManagerModalSheet({
    required this.initialContacts,
    required this.premiumSettings,
    required this.isWalletPremium,
    this.initialMode = 'list',
    this.onAddContact,
    this.onToggleTopContact,
    this.onSelectContactToSend,
  });

  final List<BeneficiaryEntity> initialContacts;
  final PremiumSettingsEntity premiumSettings;
  final bool isWalletPremium;
  final String initialMode;
  final void Function(String nameDari, String phone)? onAddContact;
  final ValueChanged<String>? onToggleTopContact;
  final ValueChanged<BeneficiaryEntity>? onSelectContactToSend;

  @override
  State<_ContactsManagerModalSheet> createState() => _ContactsManagerModalSheetState();
}

class _ContactsManagerModalSheetState extends State<_ContactsManagerModalSheet> {
  late final List<BeneficiaryEntity> _contacts = List<BeneficiaryEntity>.from(widget.initialContacts);
  late String _mode = widget.initialMode; // 'list' | 'edit_top' | 'add'
  String _filter = 'all'; // 'all' | 'pbank' | 'non_pbank'
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  String? _formError;
  String? _statusToast;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  List<BeneficiaryEntity> get _topFive => _contacts
      .where((BeneficiaryEntity c) => c.isPBankMember && c.isFavorite)
      .take(5)
      .toList();

  void _toggleTopContact(BeneficiaryEntity person) {
    if (!person.isPBankMember) return;
    final idx = _contacts.indexWhere((BeneficiaryEntity c) => c.id == person.id);
    if (idx < 0) return;

    final current = _contacts[idx];
    if (!current.isFavorite && _topFive.length >= 5) {
      setState(() {
        _statusToast = 'حداکثر ۵ مخاطب برتر انتخاب شده‌اند. ابتدا یکی را بردارید.';
      });
      return;
    }

    HapticFeedback.selectionClick();
    widget.onToggleTopContact?.call(current.id);
    setState(() {
      _contacts[idx] = current.copyWith(isFavorite: !current.isFavorite);
      _statusToast = !current.isFavorite
          ? '«${current.nameDari}» به مخاطبین برتر صفحه خانه اضافه شد ✓'
          : '«${current.nameDari}» از مخاطبین برتر برداشته شد';
    });
  }

  void _saveNewContact() {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _formError = 'لطفاً نام و تخلص مخاطب را وارد کنید.');
      return;
    }
    if (phone.length < 4) {
      setState(() => _formError = 'لطفاً شماره موبایل (مثلاً 0799...) را وارد کنید.');
      return;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cleanDigits = phone.replaceAll(RegExp(r'\D'), '');
    final tail = cleanDigits.length >= 4 ? cleanDigits.substring(cleanDigits.length - 4) : '1000';
    final canAutoPin = _topFive.length < 5;
    final entity = BeneficiaryEntity(
      id: 'ben-$nowMs-${_contacts.length}',
      nameDari: name,
      username: phone.startsWith('@') ? phone.substring(1) : 'pioneer_$tail',
      phone: phone,
      cityDari: 'افغانستان',
      isPBankMember: true,
      interactionScore: 200,
      lastInteractionAt: nowMs,
      isFavorite: canAutoPin,
      isOnline: true,
      lastSeenDari: 'عضو پی‌بانک',
    );

    widget.onAddContact?.call(name, phone);
    setState(() {
      _contacts.insert(0, entity);
      _nameCtrl.clear();
      _phoneCtrl.clear();
      _formError = null;
      _mode = 'list';
      _statusToast = '«$name» در مخاطبین شما ذخیره شد ✓';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final topFive = _topFive;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.90),
        decoration: BoxDecoration(
          color: p.canvas,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: SafeArea(
          top: false,
          child: Stack(
            children: <Widget>[
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // 1. Minimal Top Bar
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                      border: Border(bottom: BorderSide(color: p.border)),
                    ),
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: p.border,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            if (_mode != 'list')
                              PBankCircleIconButton(
                                size: 38,
                                backgroundColor: p.subtle,
                                onTap: () => setState(() {
                                  _mode = 'list';
                                  _formError = null;
                                }),
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 18,
                                  color: p.textPrimary,
                                ),
                              )
                            else
                              Expanded(
                                child: Row(
                                  children: <Widget>[
                                    Flexible(
                                      child: Text(
                                        'مخاطبین من',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
                                      decoration: BoxDecoration(
                                        color: p.pistachioSoft,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '${AfghanDariFormatters.toDariDigits(topFive.length.toString())} از ۵ جایگاه فعال',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: p.pistachioInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (_mode != 'list')
                              Expanded(
                                child: Center(
                                  child: Text(
                                    _mode == 'edit_top'
                                        ? 'ویرایش مخاطبین برتر'
                                        : 'افزودن مخاطب جدید',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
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
                      ],
                    ),
                  ),

                  // 2. Body Switcher ('list' | 'edit_top' | 'add')
                  if (_mode == 'list')
                    Expanded(child: _buildMinimalDirectoryView(p, topFive))
                  else if (_mode == 'edit_top')
                    Expanded(child: _buildEditTopContactsView(p, topFive))
                  else
                    Expanded(child: _buildAddContactSubView(p)),
                ],
              ),

              // 3. Bottom-Left Circular Floating Action Button (FAB) in Main List Mode
              if (_mode == 'list')
                Positioned(
                  left: 20,
                  bottom: 20,
                  child: Material(
                    color: p.pistachioFill,
                    shape: const CircleBorder(),
                    elevation: 6,
                    shadowColor: const Color(0x551A4B26),
                    child: InkWell(
                      key: const Key('pbank_add_contact_fab'),
                      customBorder: const CircleBorder(),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _mode = 'add';
                          _formError = null;
                          _statusToast = null;
                        });
                      },
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(
                          Icons.person_add_alt_1_rounded,
                          size: 24,
                          color: p.pistachioOnFill,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalDirectoryView(PBankPalette p, List<BeneficiaryEntity> topFive) {
    final pbankCount = _contacts.where((BeneficiaryEntity c) => c.isPBankMember).length;
    final nonPbankCount = _contacts.length - pbankCount;

    final filtered = _contacts.where((BeneficiaryEntity c) {
      if (_filter == 'pbank' && !c.isPBankMember) return false;
      if (_filter == 'non_pbank' && c.isPBankMember) return false;
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        return c.nameDari.toLowerCase().contains(q) ||
            c.phone.toLowerCase().contains(q) ||
            (c.username?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 88),
      children: <Widget>[
        // Compact Top-Contacts Bar with Dedicated "ویرایش مخاطبین برتر" Button
        PBankSurfaceCard(
          borderRadius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'مخاطبین برتر صفحه خانه (${AfghanDariFormatters.toDariDigits(topFive.length.toString())}/۵)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      topFive.isEmpty
                          ? 'هیچ مخاطبی برای صفحه خانه انتخاب نشده'
                          : topFive.map((BeneficiaryEntity c) => c.nameDari.split(' ').first).join('، '),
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
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _mode = 'edit_top';
                    _statusToast = null;
                  });
                },
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: p.pistachioSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: p.pistachioInk.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.edit_outlined, size: 15, color: p.pistachioInk),
                      const SizedBox(width: 5),
                      Text(
                        'ویرایش مخاطبین برتر',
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
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Minimal Search Input
        TextField(
          controller: _searchCtrl,
          onChanged: (String v) => setState(() => _searchQuery = v),
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 13.5,
            color: p.textPrimary,
          ),
          decoration: PBankInputDecoration.filled(
            p,
            hintText: 'جستجو در مخاطبین من...',
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 19,
              color: p.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Filter Chips: همه | در پی‌بانک | خارج از پی‌بانک
        Row(
          children: <Widget>[
            for (final chip in <(String, String)>[
              ('all', 'همه (${AfghanDariFormatters.toDariDigits(_contacts.length.toString())})'),
              ('pbank', 'در پی‌بانک (${AfghanDariFormatters.toDariDigits(pbankCount.toString())})'),
              ('non_pbank', 'غیرعضو (${AfghanDariFormatters.toDariDigits(nonPbankCount.toString())})'),
            ]) ...<Widget>[
              if (chip.$1 != 'all') const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _filter = chip.$1),
                  child: Container(
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _filter == chip.$1 ? p.pistachioSoft : p.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _filter == chip.$1
                            ? p.pistachioInk.withValues(alpha: 0.35)
                            : p.border,
                      ),
                    ),
                    child: Text(
                      chip.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.5,
                        fontWeight: _filter == chip.$1 ? FontWeight.w700 : FontWeight.w600,
                        color: _filter == chip.$1 ? p.pistachioInk : p.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),

        if (_statusToast != null) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: p.pistachioSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _statusToast!,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.pistachioInk,
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),

        // User's Own Phonebook Contacts Card
        PBankSurfaceCard(
          borderRadius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var idx = 0; idx < filtered.length; idx++) ...<Widget>[
                if (idx > 0)
                  Divider(
                    height: 16,
                    color: p.border.withValues(alpha: 0.7),
                  ),
                _buildPhonebookContactRow(p, filtered[idx], idx),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPhonebookContactRow(PBankPalette p, BeneficiaryEntity contact, int idx) {
    final isPBank = contact.isPBankMember;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        if (isPBank) {
          Navigator.of(context).pop();
          widget.onSelectContactToSend?.call(contact);
        } else {
          Clipboard.setData(
            ClipboardData(
              text:
                  'سلام ${contact.nameDari}، من در پی‌بانک حساب افغانی باز کرده‌ام. با این لینک بدون کارمزد پول دریافت و ارسال کن: https://pbank.af/invite',
            ),
          );
          setState(() {
            _statusToast =
                'دعوت‌نامه پی‌بانک برای «${contact.nameDari}» کپی و آماده ارسال شد ✓';
          });
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            // Avatar with PBank Monogram Badge if on PBank
            SizedBox(
              width: 46,
              height: 44,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  RefContactCharacterAvatar(
                    index: idx,
                    photoAsset: contact.avatarAsset,
                    fallbackName: contact.nameDari,
                    size: 44,
                  ),
                  if (isPBank)
                    Positioned(
                      left: -1,
                      bottom: -1,
                      child: Container(
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0E2412),
                          shape: BoxShape.circle,
                          border: Border.all(color: p.surface, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'پ',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFA3E063),
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          contact.nameDari,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      if (isPBank && contact.isFavorite) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: p.pistachioInk,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: isPBank ? p.pistachioSoft : p.subtle,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isPBank ? 'در پی‌بانک' : 'در پی‌بانک نیست',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isPBank ? p.pistachioInk : p.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            AfghanDariFormatters.toDariDigits(contact.phone),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isPBank ? p.pistachioFill : p.subtle,
                borderRadius: BorderRadius.circular(999),
                border: isPBank ? null : Border.all(color: p.border),
              ),
              child: Text(
                isPBank ? 'ارسال پول' : 'دعوت',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isPBank ? p.pistachioOnFill : p.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditTopContactsView(PBankPalette p, List<BeneficiaryEntity> topFive) {
    final pbankContacts = _contacts.where((BeneficiaryEntity c) => c.isPBankMember).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: <Widget>[
        // Visual 5-Slot Preview Strip
        PBankSurfaceCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '۵ جایگاه ارسال سریع در صفحه خانه',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${AfghanDariFormatters.toDariDigits(topFive.length.toString())}/۵',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: p.pistachioInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: i < topFive.length
                          ? GestureDetector(
                              onTap: () => _toggleTopContact(topFive[i]),
                              child: Column(
                                children: <Widget>[
                                  RefContactCharacterAvatar(
                                    index: i,
                                    photoAsset: topFive[i].avatarAsset,
                                    fallbackName: topFive[i].nameDari,
                                    size: 42,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    topFive[i].nameDari.split(' ').first,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: <Widget>[
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: p.subtle,
                                    border: Border.all(color: p.border),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    AfghanDariFormatters.toDariDigits((i + 1).toString()),
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: p.textTertiary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'خالی',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    color: p.textTertiary,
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

        PBankSurfaceCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'انتخاب از مخاطبین عضو پی‌بانک',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              for (var idx = 0; idx < pbankContacts.length; idx++) ...<Widget>[
                if (idx > 0) Divider(height: 16, color: p.border),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _toggleTopContact(pbankContacts[idx]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: <Widget>[
                        RefContactCharacterAvatar(
                          index: idx,
                          photoAsset: pbankContacts[idx].avatarAsset,
                          fallbackName: pbankContacts[idx].nameDari,
                          size: 40,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            pbankContacts[idx].nameDari,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: pbankContacts[idx].isFavorite ? p.pistachioSoft : p.subtle,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: pbankContacts[idx].isFavorite
                                  ? p.pistachioInk.withValues(alpha: 0.35)
                                  : p.border,
                            ),
                          ),
                          child: Text(
                            pbankContacts[idx].isFavorite ? '★ در لیست برتر' : '+ افزودن به برتر',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: pbankContacts[idx].isFavorite
                                  ? p.pistachioInk
                                  : p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        PBankPrimaryPillButton(
          height: 50,
          usePistachio: true,
          label: 'ذخیره و بازگشت',
          onPressed: () => setState(() => _mode = 'list'),
        ),
      ],
    );
  }

  Widget _buildAddContactSubView(PBankPalette p) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: <Widget>[
        PBankSurfaceCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'مشخصات مخاطب جدید',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                onChanged: (_) => setState(() => _formError = null),
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14,
                  color: p.textPrimary,
                ),
                decoration: PBankInputDecoration.filled(
                  p,
                  hintText: 'نام و تخلص مخاطب',
                  prefixIcon: Icon(
                    Icons.person_outline_rounded,
                    size: 19,
                    color: p.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _phoneCtrl,
                  onChanged: (_) => setState(() => _formError = null),
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    color: p.textPrimary,
                  ),
                  decoration: PBankInputDecoration.filled(
                    p,
                    hintText: '0799 123 456  |  @username',
                    prefixIcon: Icon(
                      Icons.phone_iphone_rounded,
                      size: 18,
                      color: p.textSecondary,
                    ),
                  ),
                ),
              ),
              if (_formError != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _formError!,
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
                height: 50,
                usePistachio: true,
                icon: Icons.check_rounded,
                label: 'ذخیره در مخاطبین',
                onPressed: _saveNewContact,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
