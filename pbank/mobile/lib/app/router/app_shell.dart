import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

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

/// Main FSD `app/` shell wiring all 10 feature slices via Riverpod 3 without any cross-feature imports.
class PBankAppShell extends ConsumerStatefulWidget {
  const PBankAppShell({
    super.key,
    required this.selectedThemeIndex,
    required this.onSelectThemeIndex,
    this.showInitialSplash = false,
  });

  final int selectedThemeIndex;
  final ValueChanged<int> onSelectThemeIndex;
  final bool showInitialSplash;

  @override
  ConsumerState<PBankAppShell> createState() => _PBankAppShellState();
}

class _PBankAppShellState extends ConsumerState<PBankAppShell> {
  int _tabIndex = 0;
  bool _authenticated = true;
  late bool _showingSplash = widget.showInitialSplash;

  void _openSendSheet() {
    final walletState = ref.read(pbankWalletProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SendMoneySheet(
        wallet: walletState.wallet,
        onSubmitted: (int amountAfn) {
          ref.read(pbankWalletProvider.notifier).submitTransferWithUndo(amountAfn);
        },
      ),
    );
  }

  void _openReceiveSheet() {
    final walletState = ref.read(pbankWalletProvider);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => ReceiveMoneySheet(wallet: walletState.wallet),
    );
  }

  void _openPremiumSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PremiumSubscriptionSheet(
        onActivateSixMonth: () => Navigator.of(context).pop(),
      ),
    );
  }

  void _openKycWizard() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const KycWizardScreen()),
    );
  }

  void _openWhiteCard() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const WhiteCardScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showingSplash) {
      return PBankSplashScreen(
        onFinished: () => setState(() => _showingSplash = false),
      );
    }

    if (!_authenticated) {
      return OnboardingScreen(
        onAuthenticated: () => setState(() => _authenticated = true),
      );
    }

    final state = ref.watch(pbankWalletProvider);
    final controller = ref.read(pbankWalletProvider.notifier);

    final pages = <Widget>[
      HomeScreen(
        wallet: state.wallet,
        transactions: state.transactions,
        onTapSend: _openSendSheet,
        onTapReceive: _openReceiveSheet,
        onTapUndo: controller.undoTransfer,
      ),
      ServicesScreen(isPlatinum: state.wallet.isPremium),
      RewardsScreen(
        snapshot: state.rewards,
        onInstantClaim: controller.claimRewardsVault,
      ),
      ProfileScreen(
        wallet: state.wallet,
        selectedThemeIndex: widget.selectedThemeIndex,
        onSelectThemeIndex: widget.onSelectThemeIndex,
        onOpenKyc: _openKycWizard,
        onOpenWhiteCard: _openWhiteCard,
        onOpenPremium: _openPremiumSheet,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        backgroundColor: PBankColors.lightSurface,
        indicatorColor: PBankColors.pistachioSoft,
        onDestinationSelected: (int index) => setState(() => _tabIndex = index),
        destinations: const <NavigationDestination>[
          NavigationDestination(icon: Icon(LucideIcons.wallet), label: 'خانه'),
          NavigationDestination(icon: Icon(LucideIcons.grid), label: 'خدمات'),
          NavigationDestination(icon: Icon(LucideIcons.award), label: 'پاداش‌ها'),
          NavigationDestination(icon: Icon(LucideIcons.user), label: 'پروفایل'),
        ],
      ),
    );
  }
}
