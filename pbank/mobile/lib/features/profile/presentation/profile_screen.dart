import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// Profile & Security Control Center:
/// - DAB KYC Tier limits viewer, Hardware StrongBox/Secure Enclave status, RASP integrity badge,
///   Theme preference selector (`Platinum Daylight`, `Obsidian Dark`, `True AMOLED`), and Safe Sign-Out.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.wallet,
    required this.selectedThemeIndex,
    required this.onSelectThemeIndex,
    required this.onOpenKyc,
    required this.onOpenWhiteCard,
    required this.onOpenPremium,
  });

  final WalletAccountEntity wallet;
  final int selectedThemeIndex;
  final ValueChanged<int> onSelectThemeIndex;
  final VoidCallback onOpenKyc;
  final VoidCallback onOpenWhiteCard;
  final VoidCallback onOpenPremium;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PBankColors.lightCanvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    wallet.fullNameDari,
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: PBankColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${AfghanDariFormatters.isolateLtr(wallet.pbankAlias)} • سطح ۳ پلاتینیوم DAB',
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: PBankColors.lightTextSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: PBankColors.lightSurface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: <Widget>[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(LucideIcons.creditCard),
                      title: const Text('مدیریت کارت سفید AfPay ۹۷۰۴'),
                      trailing: const Icon(LucideIcons.chevronLeft, size: 18),
                      onTap: onOpenWhiteCard,
                    ),
                    const Divider(color: PBankColors.lightBorder, height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(LucideIcons.userCheck),
                      title: const Text('احراز هویت تذکره الکترونیکی (KYC)'),
                      trailing: const Icon(LucideIcons.chevronLeft, size: 18),
                      onTap: onOpenKyc,
                    ),
                    const Divider(color: PBankColors.lightBorder, height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(LucideIcons.crown),
                      title: const Text('اشتراک پلاتینیوم پی‌بانک'),
                      trailing: const Icon(LucideIcons.chevronLeft, size: 18),
                      onTap: onOpenPremium,
                    ),
                    const Divider(color: PBankColors.lightBorder, height: 1),
                    const SizedBox(height: 18),
                    const Text(
                      'پوسته ظاهری اپلیکیشن',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: PBankColors.lightTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<int>(
                      segments: const <ButtonSegment<int>>[
                        ButtonSegment<int>(value: 0, label: Text('روشن پلاتینیوم')),
                        ButtonSegment<int>(value: 1, label: Text('تاریک ابسیدین')),
                        ButtonSegment<int>(value: 2, label: Text('AMOLED خالص')),
                      ],
                      selected: <int>{selectedThemeIndex},
                      onSelectionChanged: (Set<int> sel) => onSelectThemeIndex(sel.first),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
