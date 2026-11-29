import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// Home Screen: Platinum Daylight top canvas + 44px hero AFN balance + dual 52px pills
/// + edge-to-edge white `32px` rounded bottom sheet with verified badges and `دیده شد` read receipts.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.wallet,
    required this.transactions,
    required this.onTapSend,
    required this.onTapReceive,
    required this.onTapUndo,
  });

  final WalletAccountEntity wallet;
  final List<TransactionRecordEntity> transactions;
  final VoidCallback onTapSend;
  final VoidCallback onTapReceive;
  final ValueChanged<String> onTapUndo;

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
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            wallet.fullNameDari,
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: PBankColors.lightTextPrimary,
                            ),
                          ),
                          if (wallet.isPremium) ...<Widget>[
                            const SizedBox(width: 6),
                            const Icon(
                              LucideIcons.badgeCheck,
                              size: 18,
                              color: PBankColors.pistachioInkLight,
                            ),
                          ],
                        ],
                      ),
                      const Text(
                        'پی‌بانک • برای پیشگامان',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          color: PBankColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'موجودی حساب',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: PBankColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AfghanDariFormatters.formatAfn(wallet.balanceAfn),
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                      color: PBankColors.lightTextPrimary,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PBankPrimaryPillButton(
                          label: 'انتقال پول',
                          icon: LucideIcons.arrowUpRight,
                          usePistachio: true,
                          onPressed: onTapSend,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PBankPrimaryPillButton(
                          label: 'دریافت',
                          icon: LucideIcons.arrowDownLeft,
                          onPressed: onTapReceive,
                        ),
                      ),
                    ],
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
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
                  itemCount: transactions.length + 1,
                  separatorBuilder: (_, __) => const Divider(
                    height: 1,
                    color: PBankColors.lightBorder,
                  ),
                  itemBuilder: (BuildContext context, int index) {
                    if (index == 0) {
                      return const Padding(
                        padding: EdgeInsets.only(bottom: 14),
                        child: Text(
                          'تراکنش‌های اخیر',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: PBankColors.lightTextPrimary,
                          ),
                        ),
                      );
                    }
                    final tx = transactions[index - 1];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: tx.isInbound
                                  ? PBankColors.pistachioSoft
                                  : PBankColors.lightSurfaceMuted,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              tx.isInbound ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
                              size: 18,
                              color: tx.isInbound
                                  ? PBankColors.pistachioInkLight
                                  : PBankColors.lightTextPrimary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Text(
                                      tx.counterpartyName,
                                      style: const TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: PBankColors.lightTextPrimary,
                                      ),
                                    ),
                                    if (tx.isVerifiedRecipient) ...<Widget>[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        LucideIcons.badgeCheck,
                                        size: 15,
                                        color: PBankColors.pistachioInkLight,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: <Widget>[
                                    Text(
                                      tx.solarDateLabel,
                                      style: const TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        color: PBankColors.lightTextMuted,
                                      ),
                                    ),
                                    if (!tx.isInbound && tx.isSeenByRecipient) ...<Widget>[
                                      const SizedBox(width: 8),
                                      const Text(
                                        'دیده شد',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: PBankColors.pistachioInkLight,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              Text(
                                '${tx.isInbound ? '+' : '−'}${AfghanDariFormatters.formatAfn(tx.amountAfn, includeUnit: false)}',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: tx.isInbound
                                      ? PBankColors.pistachioInkLight
                                      : PBankColors.lightTextPrimary,
                                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                                ),
                              ),
                              if (tx.status == TransferPhaseStatus.pendingUndoWindow &&
                                  tx.undoRemainingSeconds > 0)
                                GestureDetector(
                                  onTap: () => onTapUndo(tx.id),
                                  child: Text(
                                    'لغو (${AfghanDariFormatters.toDariDigits(tx.undoRemainingSeconds.toString())} ثانیه)',
                                    style: const TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: PBankColors.pistachioInkLight,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
