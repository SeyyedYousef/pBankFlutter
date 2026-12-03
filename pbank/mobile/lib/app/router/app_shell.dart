import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../entities/banking_models.dart';
import '../../features/home/presentation/history_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/home/presentation/wallet_controller.dart';
import '../../features/kyc/presentation/kyc_wizard_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/premium/presentation/premium_sheet.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/rewards/presentation/rewards_screen.dart';
import '../../features/services/presentation/services_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/transfer/presentation/send_receive_sheets.dart';
import '../../features/white_card/presentation/white_card_screen.dart';
import '../../shared/ui/pbank_tokens.dart';

/// Main FSD `app/` Shell without any cross-feature imports or intrusive PIN auto-lock popups.
class PBankAppShell extends ConsumerStatefulWidget {
  const PBankAppShell({
    super.key,
    required this.selectedThemeIndex,
    required this.onSelectThemeIndex,
    this.showInitialSplash = false,
    this.requireInitialOnboarding = false,
  });

  final int selectedThemeIndex;
  final ValueChanged<int> onSelectThemeIndex;
  final bool showInitialSplash;
  final bool requireInitialOnboarding;

  @override
  ConsumerState<PBankAppShell> createState() => _PBankAppShellState();
}

class _PBankAppShellState extends ConsumerState<PBankAppShell> {
  int _tabIndex = 0;
  late bool _authenticated = !widget.requireInitialOnboarding;
  late bool _showingSplash = widget.showInitialSplash;
  String? _lastSubmittedTxId;

  bool _isServicesSubView = false;
  bool _isMissionsGuideOpen = false;
  bool _isProfileSubView = false;

  void _selectTab(int idx) {
    setState(() {
      _tabIndex = idx;
      if (idx != 1) _isServicesSubView = false;
      if (idx != 2) _isMissionsGuideOpen = false;
      if (idx != 3) _isProfileSubView = false;
    });
  }

  void _openSendFlow({BeneficiaryEntity? initialRecipient}) {
    final walletState = ref.read(pbankWalletProvider);
    if (!walletState.wallet.isKycVerified) {
      _openKycWizard(contextReason: 'send_blocked');
      return;
    }
    final controller = ref.read(pbankWalletProvider.notifier);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SendMoneySheet(
          wallet: walletState.wallet,
          beneficiaries: walletState.beneficiaries,
          initialRecipient: initialRecipient,
          premiumSettings: walletState.premium,
          hidePhoneInReceipts: walletState.premium.hidePhoneInReceipts,
          onBoostBeneficiaryToFirst: controller.boostBeneficiaryToFirst,
          onAddContact: (String name, String phone) {
            controller.addBeneficiary(nameDari: name, phone: phone);
          },
          onSubmitted: (int amountAfn, String name, String alias, String memo) {
            _lastSubmittedTxId = controller.submitTransferWithUndo(
              amountAfn,
              recipientName: name,
              recipientAlias: alias,
              memoDari: memo,
            );
          },
          onUndoSubmittedTx: (_) {
            final id = _lastSubmittedTxId;
            if (id != null) {
              controller.undoTransfer(id);
            }
          },
        ),
      ),
    );
  }

  void _openReceiveFlow({String initialMode = 'qr'}) {
    final walletState = ref.read(pbankWalletProvider);
    final controller = ref.read(pbankWalletProvider.notifier);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ReceiveMoneySheet(
          wallet: walletState.wallet,
          premiumSettings: walletState.premium,
          initialMode: initialMode,
          onTopUpAccount: (int amountAfn, String sourceMask) {
            controller.topUpAccount(
              amountAfn: amountAfn,
              sourceMask: sourceMask,
            );
          },
          onReceiveInstantDemo: (int amountAfn, String senderLabel) {
            controller.receiveInstantPayment(
              amountAfn: amountAfn,
              senderName: senderLabel,
            );
          },
        ),
      ),
    );
  }

  void _openPremiumSheet() {
    final walletState = ref.read(pbankWalletProvider);
    final controller = ref.read(pbankWalletProvider.notifier);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PremiumSubscriptionSheet(
        isActive: walletState.wallet.isPremium,
        userDisplayName: walletState.wallet.displayNameDari,
        username: walletState.wallet.pbankAlias.replaceFirst('@', ''),
        userPhone: walletState.wallet.phone,
        userAvatarAsset: walletState.wallet.avatarAsset,
        beneficiaries: walletState.beneficiaries,
        currentSettings: walletState.premium,
        onUpdateSettings: controller.updatePremiumSettings,
        onSelectPlan: (String planId, int priceAfn, String titleDari) {
          controller.activatePremiumPlan(
            planId: planId,
            priceAfn: priceAfn,
            titleDari: titleDari,
          );
        },
        onGiftPremiumToContact: controller.giftPremiumToContact,
        onActivateSixMonth: () => Navigator.of(context).pop(),
      ),
    );
  }

  void _openKycWizard({String contextReason = 'manual'}) {
    final walletState = ref.read(pbankWalletProvider);
    final controller = ref.read(pbankWalletProvider.notifier);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => KycWizardScreen(
          initialStatus: walletState.wallet.kycStatus,
          contextReason: contextReason,
          initialFullName: walletState.wallet.fullNameDari,
          initialDocNumber: walletState.wallet.tazkiraNumber,
          onSubmitted: (String docNo, String _) {
            controller.updateProfileDetails(
              kycStatus: 'pending',
              tazkiraNumber: docNo,
            );
          },
          onVerifiedSuccess: (String fullName, String docNo) {
            controller.updateProfileDetails(
              fullNameDari: fullName,
              tazkiraNumber: docNo,
              kycStatus: 'verified',
              kycTier: DabKycTierEntity.tier2Verified,
            );
          },
          onRejected: (String _, String __) {
            controller.updateProfileDetails(kycStatus: 'rejected');
          },
        ),
      ),
    );
  }

  void _openWhiteCard() {
    final walletState = ref.read(pbankWalletProvider);
    final controller = ref.read(pbankWalletProvider.notifier);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WhiteCardScreen(
          cardholderNameDari: walletState.wallet.fullNameDari,
          username: walletState.wallet.pbankAlias.replaceFirst('@', ''),
          iban: walletState.wallet.afghanIban,
          monthlySpentAfn: walletState.wallet.monthlySpentAfn,
          initialIsLinked: walletState.isCardLinked,
          initialColor: walletState.cardColor,
          initialSerial: walletState.cardSerial,
          initialPan: walletState.cardNumber,
          initialFrozen: walletState.cardFrozen,
          initialAtmEnabled: walletState.cardAtmEnabled,
          initialPosEnabled: walletState.cardPosNfcEnabled,
          initialOnlineLimitK: walletState.cardOnlineLimitK,
          onCardStateChanged: controller.updatePhysicalCardState,
        ),
      ),
    );
  }

  void _openHistoryScreen() {
    final walletState = ref.read(pbankWalletProvider);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HistoryScreen(
          wallet: walletState.wallet,
          transactions: walletState.transactions,
          premiumSettings: walletState.premium,
          beneficiaries: walletState.beneficiaries,
        ),
      ),
    );
  }

  void _openSupportSheet() {
    final p = PBankPalette.of(context);
    var supportMode = 'menu'; // 'menu' | 'chat'
    var copiedHotline = false;
    final draftCtrl = TextEditingController();
    final messages = <(bool isUser, String text)>[
      (
        false,
        'سلام! کارشناسان پشتیبانی ۲۴ ساعته پی‌بانک در خدمت شما هستند. چطور می‌توانیم کمکتان کنیم؟',
      ),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheetState) {
            void sendSupportMsg(String raw) {
              final text = raw.trim();
              if (text.isEmpty) return;
              setSheetState(() {
                messages.add((true, text));
                messages.add((
                  false,
                  'پیام شما با کد پیگیری PB-SUP ثبت شد. کارشناس مالی پی‌بانک تا لحظاتی دیگر پاسخ شما را ارسال می‌کند.',
                ));
                draftCtrl.clear();
              });
            }

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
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
                                  width: 44,
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.pistachioSoft,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: SupportHeadsetIconSvg(size: 20, color: p.pistachioInk),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'پشتیبانی پی‌بانک',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'پاسخگویی ۲۴ ساعته در سراسر افغانستان',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            PBankCircleIconButton(
                              backgroundColor: p.subtle,
                              onTap: () => Navigator.of(sheetCtx).pop(),
                              child: Icon(Icons.close_rounded, size: 20, color: p.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        if (supportMode == 'menu') ...<Widget>[
                          InkWell(
                            onTap: () => setSheetState(() => supportMode = 'chat'),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: p.subtle,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 20,
                                    color: p.pistachioInk,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'گفتگوی آنلاین با پشتیبانی',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          'پاسخ سریع به سوالات حساب و تراکنش‌ها',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 13,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    'آنلاین',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: p.pistachioInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(const ClipboardData(text: '1524'));
                              setSheetState(() => copiedHotline = true);
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: p.subtle,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.phone_in_talk_outlined,
                                    size: 20,
                                    color: p.pistachioInk,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'تماس مستقیم تلفنی',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          'مرکز تماس کابل: ۱۵۲۴ (برای کپی لمس کنید)',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 13,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      copiedHotline ? '✓ کپی شد' : '1524',
                                      style: TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            label: 'بستن',
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                          ),
                        ] else ...<Widget>[
                          Container(
                            constraints: const BoxConstraints(maxHeight: 190),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: p.subtle,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ListView(
                              shrinkWrap: true,
                              children: messages.map(((bool, String) m) {
                                final isUser = m.$1;
                                return Align(
                                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      color: isUser ? const Color(0xFFA3E063) : p.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: isUser ? null : Border.all(color: p.border),
                                    ),
                                    child: Text(
                                      m.$2,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13,
                                        fontWeight: isUser ? FontWeight.w700 : FontWeight.w500,
                                        color: isUser ? const Color(0xFF0E2412) : p.textPrimary,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <String>['پیگیری تراکنش', 'مشکل بل برشنا', 'راهنمای حساب']
                                .map((String chip) {
                              return GestureDetector(
                                onTap: () => sendSupportMsg(chip),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: p.pistachioSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    chip,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: p.pistachioInk,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Container(
                                  height: 46,
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  decoration: BoxDecoration(
                                    color: p.subtle,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: TextField(
                                    controller: draftCtrl,
                                    onSubmitted: sendSupportMsg,
                                    decoration: InputDecoration(
                                      hintText: 'پیام خود را بنویسید...',
                                      border: InputBorder.none,
                                      hintStyle: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13.5,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => sendSupportMsg(draftCtrl.text),
                                child: Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFA3E063),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(
                                    Icons.send_rounded,
                                    size: 19,
                                    color: Color(0xFF0E2412),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          PBankPrimaryPillButton(
                            height: 44,
                            usePistachio: false,
                            label: 'بازگشت به منوی پشتیبانی',
                            onPressed: () => setSheetState(() => supportMode = 'menu'),
                          ),
                        ],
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

  @override
  Widget build(BuildContext context) {
    if (_showingSplash) {
      return PBankSplashScreen(
        onFinished: () => setState(() => _showingSplash = false),
      );
    }

    final state = ref.watch(pbankWalletProvider);
    final controller = ref.read(pbankWalletProvider.notifier);

    if (!_authenticated) {
      return OnboardingScreen(
        onToggleTheme: () {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          widget.onSelectThemeIndex(isDark ? 0 : 1);
        },
        onProfileConfigured: ({
          required String phone,
          required String username,
          required String avatarAsset,
        }) {
          controller.updateProfileDetails(
            phone: phone,
            pbankAlias: '@$username',
            avatarAsset: avatarAsset,
          );
        },
        onAuthenticated: () => setState(() => _authenticated = true),
      );
    }

    final pages = <Widget>[
      HomeScreen(
        wallet: state.wallet,
        transactions: state.transactions,
        beneficiaries: state.beneficiaries,
        premiumSettings: state.premium,
        balanceHidden: state.balanceHidden,
        onToggleBalanceHidden: controller.toggleBalanceHidden,
        onTapSend: () => _openSendFlow(),
        onQuickSendToContact: (BeneficiaryEntity c) => _openSendFlow(initialRecipient: c),
        onBoostBeneficiaryToFirst: controller.boostBeneficiaryToFirst,
        onTapReceive: () => _openReceiveFlow(initialMode: 'qr'),
        onTapTopUp: () => _openReceiveFlow(initialMode: 'topup'),
        onOpenScanner: () => _openReceiveFlow(initialMode: 'scanner'),
        onTapUndo: controller.undoTransfer,
        onOpenHistory: _openHistoryScreen,
        onOpenPremium: _openPremiumSheet,
        onOpenSupport: _openSupportSheet,
        onTapAvatarProfile: () => _selectTab(3),
      ),
      ServicesScreen(
        isPlatinum: state.wallet.kycTier == DabKycTierEntity.tier3Platinum,
        breshnaMeters: state.breshnaMeters,
        bundles: state.bundles,
        beneficiaries: state.beneficiaries,
        walletBalanceAfn: state.wallet.balanceAfn,
        onExecuteTopUp: controller.payMobileTopUp,
        onExecuteBreshnaPayment: controller.payBreshnaBill,
        onAddMeter: controller.addBreshnaMeter,
        onToggleBreshnaAutoMonthly: controller.toggleBreshnaAutoMonthly,
        onSubViewChanged: (bool isSub) => setState(() => _isServicesSubView = isSub),
      ),
      RewardsScreen(
        snapshot: state.rewards,
        username: state.wallet.pbankAlias.replaceFirst('@', ''),
        onInstantClaim: controller.claimRewardsVault,
        onClaimRewardAmount: controller.claimRewardAmount,
        onUpdateSnapshot: controller.updateRewardsSnapshot,
        onNavigateToServices: () => _selectTab(1),
        onOpenKycFlow: () => _openKycWizard(),
        onOpenSend: () => _openSendFlow(),
        onOpenScanner: () => _openReceiveFlow(initialMode: 'scanner'),
        onGuideOpenChanged: (bool isOpen) => setState(() => _isMissionsGuideOpen = isOpen),
      ),
      ProfileScreen(
        wallet: state.wallet,
        transactions: state.transactions,
        selectedThemeIndex: widget.selectedThemeIndex,
        onSelectThemeIndex: widget.onSelectThemeIndex,
        onOpenKyc: () => _openKycWizard(),
        onOpenWhiteCard: _openWhiteCard,
        onOpenPremium: _openPremiumSheet,
        onOpenQr: () => _openReceiveFlow(initialMode: 'qr'),
        onSubViewChanged: (bool isSub) => setState(() => _isProfileSubView = isSub),
        balanceHidden: state.balanceHidden,
        onToggleBalanceHidden: controller.toggleBalanceHidden,
        whiteCardBuilder: (_) => WhiteCardScreen(
          cardholderNameDari: state.wallet.fullNameDari,
          username: state.wallet.pbankAlias.replaceFirst('@', ''),
          iban: state.wallet.afghanIban,
          monthlySpentAfn: state.wallet.monthlySpentAfn,
          initialIsLinked: state.isCardLinked,
          initialColor: state.cardColor,
          initialSerial: state.cardSerial,
          initialPan: state.cardNumber,
          initialFrozen: state.cardFrozen,
          initialAtmEnabled: state.cardAtmEnabled,
          initialPosEnabled: state.cardPosNfcEnabled,
          initialOnlineLimitK: state.cardOnlineLimitK,
          onCardStateChanged: controller.updatePhysicalCardState,
          embedded: true,
        ),
        activeDevices: state.activeDevices,
        twoFactorEnabled: state.twoFactorEnabled,
        biometricUnlockEnabled: state.biometricUnlockEnabled,
        screenshotProtectionEnabled: state.screenshotProtectionEnabled,
        onUpdateProfile: ({String? fullNameDari, String? pbankAlias, String? bioDari}) {
          controller.updateProfileDetails(
            fullNameDari: fullNameDari,
            pbankAlias: pbankAlias,
            bioDari: bioDari,
          );
        },
        onUpdateAvatar: (String asset) {
          controller.updateProfileDetails(avatarAsset: asset);
        },
        onToggleSecurityFlag: controller.toggleSecurityFlag,
        onToggleDeviceTransfer: controller.toggleDeviceTransferPermission,
        onRevokeDevice: controller.revokeDeviceSession,
        onRevokeAllOtherDevices: controller.revokeAllOtherDevices,
        onSignOut: () {
          setState(() {
            _authenticated = false;
            _tabIndex = 0;
            _isProfileSubView = false;
          });
        },
      ),
    ];

    final hideBottomNav = (_tabIndex == 1 && _isServicesSubView) ||
        (_tabIndex == 2 && _isMissionsGuideOpen) ||
        (_tabIndex == 3 && _isProfileSubView);

    final p = PBankPalette.of(context);

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tabIndex,
          children: pages,
        ),
      ),
      bottomNavigationBar: hideBottomNav ? null : _buildCustomBottomNavBar(context, p),
    );
  }

  /// Overflow-Proof Hairline Bottom Navigation Bar (`۱. خانه | ۲. خدمات | ۳. پاداش‌ها | ۴. حساب من`).
  Widget _buildCustomBottomNavBar(BuildContext context, PBankPalette p) {
    const items = <(String, IconData, IconData)>[
      ('خانه', Icons.home_outlined, Icons.home_rounded),
      ('خدمات', Icons.grid_view_outlined, Icons.grid_view_rounded),
      ('پاداش‌ها', Icons.emoji_events_outlined, Icons.emoji_events_rounded),
      ('حساب من', Icons.person_outline_rounded, Icons.person_rounded),
    ];

    return Container(
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: 0.97),
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: List<Widget>.generate(items.length, (int idx) {
              final active = _tabIndex == idx;
              final item = items[idx];
              final color = active ? p.pistachioInk : p.textSecondary;
              return Expanded(
                child: InkWell(
                  onTap: () => _selectTab(idx),
                  borderRadius: BorderRadius.circular(14),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: <Widget>[
                        if (active)
                          Positioned(
                            top: -6,
                            child: Container(
                              width: 28,
                              height: 3,
                              decoration: BoxDecoration(
                                color: p.pistachioInk,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Icon(
                                active ? item.$3 : item.$2,
                                size: 22,
                                color: color,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.$1,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  height: 1.15,
                                  fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                                  color: color,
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
          ),
        ),
      ),
    );
  }
}
