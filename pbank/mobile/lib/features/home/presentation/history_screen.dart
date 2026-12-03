import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import 'home_screen.dart';

/// 1:1 Pixel-Exact Clone of `src/components/HistoryTab.tsx` (`پالس مالی · صورت‌حساب`).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.wallet,
    required this.transactions,
    required this.premiumSettings,
    this.beneficiaries = const <BeneficiaryEntity>[],
  });

  final WalletAccountEntity wallet;
  final List<TransactionRecordEntity> transactions;
  final PremiumSettingsEntity premiumSettings;
  final List<BeneficiaryEntity> beneficiaries;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _filterMode = 0; // 0=all, 1=in, 2=out

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Widget _resolveIcon(TransactionRecordEntity tx, PBankPalette p) {
    final matchedIdx = widget.beneficiaries.indexWhere(
      (BeneficiaryEntity b) => b.nameDari == tx.counterpartyName,
    );
    if (matchedIdx != -1) {
      final c = widget.beneficiaries[matchedIdx];
      return PremiumAvatarAura(
        isPremium: widget.premiumSettings.premiumContactIds.contains(c.id),
        auraColorId: widget.premiumSettings.auraColorId,
        sizePreset: 'md',
        showCornerBlueTick: false,
        isOnline: c.isOnline,
        showOnlineDot: true,
        cutoutBackgroundColor: p.surface,
        child: RefContactCharacterAvatar(
          index: matchedIdx,
          photoAsset: c.avatarAsset,
          fallbackName: c.nameDari,
          size: 40,
        ),
      );
    }
    final name = tx.counterpartyName;
    if (name.contains('روشن')) {
      return const RefTransactionBrandIconSvg(variant: 'roshan', size: 44);
    }
    if (name.contains('اتصالات') || name.contains('بسته')) {
      return const RefTransactionBrandIconSvg(variant: 'etisalat', size: 44);
    }
    if (name.contains('برق') || name.contains('برشنا')) {
      return const RefTransactionBrandIconSvg(variant: 'breshna', size: 44);
    }
    if (tx.isInbound) {
      return const RefTransactionBrandIconSvg(variant: 'incoming', size: 44);
    }
    return const RefTransactionBrandIconSvg(variant: 'outgoing', size: 44);
  }

  void _openOfficialStatementModal(int totalIn, int totalOut) {
    final stmtCode = 'PB-STMT-${(DateTime.now().millisecondsSinceEpoch % 900000) + 100000}';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        bool copiedStmt = false;
        return StatefulBuilder(
          builder: (BuildContext sheetCtx, StateSetter setSheetState) {
            return Container(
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
                          Row(
                            children: <Widget>[
                              Icon(Icons.verified_user_outlined, size: 20, color: p.pistachioInk),
                              const SizedBox(width: 8),
                              Text(
                                'صورت‌حساب رسمی پی‌بانک',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: p.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          PBankCircleIconButton(
                            size: 40,
                            backgroundColor: p.subtle,
                            onTap: () => Navigator.of(sheetCtx).pop(),
                            child: Icon(Icons.close_rounded, size: 16, color: p.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: p.canvas,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _stmtRow(p, 'صاحب حساب', widget.wallet.fullNameDari),
                            const SizedBox(height: 10),
                            _stmtRow(
                              p,
                              'شماره حساب (IBAN)',
                              widget.wallet.afghanIban,
                              ltr: true,
                            ),
                            const SizedBox(height: 10),
                            _stmtRow(p, 'دوره صورت‌حساب', 'قوس ۱۴۰۵'),
                            const SizedBox(height: 10),
                            _stmtRow(
                              p,
                              'مجموع واریز',
                              '+${AfghanDariFormatters.formatWebAfn(totalIn)} افغانی',
                              green: true,
                            ),
                            const SizedBox(height: 10),
                            _stmtRow(
                              p,
                              'مجموع برداشت',
                              '−${AfghanDariFormatters.formatWebAfn(totalOut)} افغانی',
                            ),
                            const SizedBox(height: 10),
                            Divider(height: 1, color: p.border),
                            const SizedBox(height: 10),
                            _stmtRow(
                              p,
                              'موجودی فعلی حساب',
                              '${AfghanDariFormatters.formatWebAfn(widget.wallet.balanceAfn)} افغانی',
                              green: true,
                            ),
                            const SizedBox(height: 8),
                            _stmtRow(p, 'کد رهگیری صورت‌حساب', stmtCode, ltr: true),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: PBankPrimaryPillButton(
                              height: 48,
                              fontSize: 13,
                              usePistachio: false,
                              label: 'بستن',
                              onPressed: () => Navigator.of(sheetCtx).pop(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: PBankPrimaryPillButton(
                              height: 48,
                              fontSize: 13,
                              usePistachio: true,
                              icon: copiedStmt ? Icons.check_rounded : Icons.copy_rounded,
                              label: copiedStmt ? 'کپی شد ✓' : 'کپی صورت‌حساب',
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(
                                    text:
                                        'صورت‌حساب رسمی پی‌بانک | صاحب حساب: ${widget.wallet.fullNameDari} | IBAN: ${widget.wallet.afghanIban} | موجودی: ${AfghanDariFormatters.formatWebAfn(widget.wallet.balanceAfn)} افغانی | کد: $stmtCode',
                                  ),
                                );
                                setSheetState(() => copiedStmt = true);
                              },
                            ),
                          ),
                        ],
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

  Widget _stmtRow(PBankPalette p, String k, String v, {bool ltr = false, bool green = false}) {
    final valWidget = Text(
      v,
      style: TextStyle(
        fontFamily: ltr ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: green ? p.pistachioInk : p.textPrimary,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Flexible(
          child: Text(
            k,
            style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 12, color: p.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        ltr ? Directionality(textDirection: TextDirection.ltr, child: valWidget) : valWidget,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final query = _searchCtrl.text.trim().toLowerCase();

    final totalIncoming = widget.transactions
        .where((TransactionRecordEntity t) => t.isInbound)
        .fold<int>(0, (int sum, TransactionRecordEntity t) => sum + t.amountAfn);
    final totalOutgoing = widget.transactions
        .where((TransactionRecordEntity t) => !t.isInbound)
        .fold<int>(0, (int sum, TransactionRecordEntity t) => sum + t.amountAfn);

    final filtered = widget.transactions.where((TransactionRecordEntity tx) {
      if (_filterMode == 1 && !tx.isInbound) return false;
      if (_filterMode == 2 && tx.isInbound) return false;
      if (query.isEmpty) return true;
      return tx.counterpartyName.toLowerCase().contains(query) ||
          tx.memoDari.toLowerCase().contains(query) ||
          tx.referenceCode.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: <Widget>[
            // Top Bar (`HistoryTab.tsx` lines 209–237)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                PBankCircleIconButton(
                  tooltip: 'بازگشت به خانه',
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                ),
                Text(
                  'پالس مالی · صورت‌حساب',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _openOfficialStatementModal(totalIncoming, totalOutgoing),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: p.pistachioInk.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.description_outlined, size: 14, color: p.pistachioInk),
                        const SizedBox(width: 5),
                        Text(
                          'گواهی رسمی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Cashflow Summary Strip (`HistoryTab.tsx` lines 240–264)
            Row(
              children: <Widget>[
                Expanded(
                  child: PBankSurfaceCard(
                    borderRadius: 20,
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'مجموع واریزی به حساب',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '+${AfghanDariFormatters.formatWebAfn(totalIncoming)} AFN',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: p.pistachioInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PBankSurfaceCard(
                    borderRadius: 20,
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'مجموع پرداختی و خروجی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '−${AfghanDariFormatters.formatWebAfn(totalOutgoing)} AFN',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (widget.transactions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Builder(
                builder: (_) {
                  final runway = CashflowRunwayPredictor.analyzeLiquidity(
                    currentBalanceAfn: widget.wallet.balanceAfn,
                    recentInboundAfn: totalIncoming,
                    recentOutboundAfn: totalOutgoing,
                  );
                  return PBankSurfaceCard(
                    borderRadius: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            runway.statusDari,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: p.pistachioInk,
                            ),
                          ),
                        ),
                        Text(
                          'بودجه پیشنهادی روزانه: ${AfghanDariFormatters.formatWebAfn(runway.safeDailyBudgetAfn)} ؋',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 14),

            // Search & Segmented Filter Card (`HistoryTab.tsx` lines 267–305)
            PBankSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(14),
              child: Column(
                children: <Widget>[
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'جستجوی نام، شرح یا کد پیگیری...',
                      prefixIcon: Icon(Icons.search_rounded, size: 18, color: p.textTertiary),
                      filled: true,
                      fillColor: p.subtle,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: <Widget>[
                        for (final item in const <(int, String)>[
                          (0, 'همه تراکنش‌ها'),
                          (1, 'واریزها (+)'),
                          (2, 'برداشت‌ها (−)'),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _filterMode = item.$1),
                              child: Container(
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _filterMode == item.$1 ? p.surface : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  item.$2,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: _filterMode == item.$1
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
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Hairline Divided Ledger Rows
            PBankSurfaceCard(
              borderRadius: 24,
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                      child: Column(
                        children: <Widget>[
                          Text(
                            'تراکنشی با این مشخصات یافت نشد.',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textSecondary,
                            ),
                          ),
                          if (query.isNotEmpty || _filterMode != 0) ...<Widget>[
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _filterMode = 0);
                              },
                              child: Text(
                                'پاک کردن فیلترها',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontWeight: FontWeight.w800,
                                  color: p.pistachioInk,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  : Column(
                      children: <Widget>[
                        for (var i = 0; i < filtered.length; i++) ...<Widget>[
                          if (i > 0) Divider(height: 1, thickness: 1, color: p.border),
                          InkWell(
                            onTap: () => HomeScreen.showOfficialReceiptSheet(
                              context: context,
                              tx: filtered[i],
                              wallet: widget.wallet,
                              premium: widget.premiumSettings,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: <Widget>[
                                  _resolveIcon(filtered[i], p),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          filtered[i].counterpartyName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${filtered[i].solarDateLabel} · ${filtered[i].effectiveShariaLabel}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 12.5,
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
                                          '${filtered[i].isInbound ? '+' : '−'}${AfghanDariFormatters.formatWebAfn(filtered[i].amountAfn)} AFN',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w900,
                                            color: filtered[i].isInbound
                                                ? p.pistachioInk
                                                : p.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          filtered[i].referenceCode,
                                          style: TextStyle(
                                            fontFamily: 'JetBrainsMono',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: p.textTertiary,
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
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
