import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import 'home_screen.dart';

enum _HistorySortMode { newest, highestAmount, lowestAmount }

enum _HistoryPeriodFilter { all, todayOnly, recent }

/// 2026 Flagship Transactions Screen matching Quiet Luxury Neo-Banking Reference:
/// Minimal 3-Zone Header (Back | تراکنش‌ها | Statement) -> Stadium Search + Circular Filter Button ->
/// Horizontal Pill Filters (Deep Forest Obsidian active pill) -> Date-Grouped Floating Porcelain Cards
/// with 44x44 Soft-Mint / Soft-Porcelain Icon Tiles, Tabular AFN Amounts & Full Edge-Case Handling.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.wallet,
    required this.transactions,
    required this.premiumSettings,
    this.beneficiaries = const <BeneficiaryEntity>[],
    this.onTapTopUp,
    this.onTapUndo,
  });

  final WalletAccountEntity wallet;
  final List<TransactionRecordEntity> transactions;
  final PremiumSettingsEntity premiumSettings;
  final List<BeneficiaryEntity> beneficiaries;
  final VoidCallback? onTapTopUp;
  final ValueChanged<String>? onTapUndo;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _categoryFilter = 0; // 0=همه, 1=واریزها, 2=برداشت‌ها, 3=خدمات و بل‌ها
  _HistorySortMode _sortMode = _HistorySortMode.newest;
  _HistoryPeriodFilter _periodFilter = _HistoryPeriodFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _hasAdvancedFilter =>
      _sortMode != _HistorySortMode.newest || _periodFilter != _HistoryPeriodFilter.all;

  bool get _hasAnyFilter =>
      _searchCtrl.text.trim().isNotEmpty || _categoryFilter != 0 || _hasAdvancedFilter;

  bool _isServiceOrBill(TransactionRecordEntity tx) {
    final cat = tx.category.toLowerCase();
    final name = tx.counterpartyName;
    return cat == 'mobile_credit' ||
        cat == 'electricity' ||
        cat == 'telecom' ||
        cat == 'utility' ||
        cat == 'bill' ||
        name.contains('روشن') ||
        name.contains('اتصالات') ||
        name.contains('افغان بی‌سیم') ||
        name.contains('سلام') ||
        name.contains('اتوما') ||
        name.contains('برشنا') ||
        name.contains('برق') ||
        name.contains('بسته') ||
        name.contains('کریدت');
  }

  String _dateGroupOf(TransactionRecordEntity tx) {
    final raw = tx.solarDateLabel.trim();
    if (raw.isEmpty || raw.contains('همین اکنون') || raw.startsWith('امروز')) {
      return 'امروز';
    }
    if (raw.startsWith('دیروز')) {
      return 'دیروز';
    }
    final parts = raw.split('·');
    return parts.first.trim().isEmpty ? 'تراکنش‌های اخیر' : parts.first.trim();
  }

  String _timeLabelOf(TransactionRecordEntity tx) {
    final raw = tx.solarDateLabel.trim();
    if (raw.contains('همین اکنون')) return 'همین اکنون';
    final parts = raw.split('·');
    if (parts.length > 1) {
      return parts[1].trim();
    }
    return raw;
  }

  String _shortCategoryLabel(TransactionRecordEntity tx) {
    if (tx.status == TransferPhaseStatus.voidedByUndo) {
      return 'لغو شده';
    }
    final cat = tx.category.toLowerCase();
    final name = tx.counterpartyName;
    if (cat == 'topup' || name.contains('شارژ مستقیم') || name.contains('AfPay')) {
      return 'شارژ حساب';
    }
    if (cat == 'electricity' || name.contains('برشنا') || name.contains('برق')) {
      return 'بل برق برشنا';
    }
    if (cat == 'mobile_credit' ||
        name.contains('روشن') ||
        name.contains('اتصالات') ||
        name.contains('کریدت') ||
        name.contains('بسته')) {
      return 'مخابرات و انترنت';
    }
    if (cat == 'reward' || name.contains('پاداش') || name.contains('جایزه')) {
      return 'پاداش پی‌بانک';
    }
    return tx.isInbound ? 'دریافت وجه' : 'انتقال وجه';
  }

  Widget _buildTransactionTileIcon(TransactionRecordEntity tx, PBankPalette p) {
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

  void _resetAllFilters() {
    _searchCtrl.clear();
    setState(() {
      _categoryFilter = 0;
      _sortMode = _HistorySortMode.newest;
      _periodFilter = _HistoryPeriodFilter.all;
    });
  }

  void _openFilterAndCashflowSheet(int totalIn, int totalOut) {
    var draftSort = _sortMode;
    var draftPeriod = _periodFilter;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        final activeBg = p.isDark ? p.pistachioFill : const Color(0xFF0F2916);
        final activeFg = p.isDark ? p.pistachioOnFill : Colors.white;
        final runway = widget.transactions.isNotEmpty
            ? CashflowRunwayPredictor.analyzeLiquidity(
                currentBalanceAfn: widget.wallet.balanceAfn,
                recentInboundAfn: totalIn,
                recentOutboundAfn: totalOut,
              )
            : null;

        return StatefulBuilder(
          builder: (BuildContext sheetCtx, StateSetter setModalState) {
            return Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                              'فیلتر و خلاصه مالی',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          PBankCircleIconButton(
                            size: 40,
                            backgroundColor: p.subtle,
                            onTap: () => Navigator.of(sheetCtx).pop(),
                            child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Compact Cashflow Summary Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.canvas,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'مجموع واریز',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '+${AfghanDariFormatters.formatWebAfn(totalIn)} افغانی',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: p.pistachioInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(width: 1, height: 34, color: p.border),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'مجموع برداشت',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '−${AfghanDariFormatters.formatWebAfn(totalOut)} افغانی',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (runway != null) ...<Widget>[
                              const SizedBox(height: 10),
                              Divider(height: 1, color: p.border),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      runway.statusDari,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'بودجه روزانه: ${AfghanDariFormatters.formatWebAfn(runway.safeDailyBudgetAfn)} افغانی',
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
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      Text(
                        'مرتب‌سازی بر اساس',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <(_HistorySortMode, String)>[
                          (_HistorySortMode.newest, 'جدیدترین'),
                          (_HistorySortMode.highestAmount, 'بیشترین مبلغ'),
                          (_HistorySortMode.lowestAmount, 'کمترین مبلغ'),
                        ].map(((_HistorySortMode, String) item) {
                          final active = draftSort == item.$1;
                          return GestureDetector(
                            onTap: () => setModalState(() => draftSort = item.$1),
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active ? activeBg : p.subtle,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                item.$2,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: active ? activeFg : p.textSecondary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      Text(
                        'بازه زمانی',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <(_HistoryPeriodFilter, String)>[
                          (_HistoryPeriodFilter.all, 'همه زمان‌ها'),
                          (_HistoryPeriodFilter.todayOnly, 'فقط امروز'),
                          (_HistoryPeriodFilter.recent, 'امروز و دیروز'),
                        ].map(((_HistoryPeriodFilter, String) item) {
                          final active = draftPeriod == item.$1;
                          return GestureDetector(
                            onTap: () => setModalState(() => draftPeriod = item.$1),
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active ? activeBg : p.subtle,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                item.$2,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: active ? activeFg : p.textSecondary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),

                      Row(
                        children: <Widget>[
                          Expanded(
                            child: PBankPrimaryPillButton(
                              height: 48,
                              fontSize: 13.5,
                              usePistachio: false,
                              label: 'بازنشانی',
                              onPressed: () {
                                setState(() {
                                  _sortMode = _HistorySortMode.newest;
                                  _periodFilter = _HistoryPeriodFilter.all;
                                });
                                Navigator.of(sheetCtx).pop();
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: PBankPrimaryPillButton(
                              height: 48,
                              fontSize: 13.5,
                              usePistachio: true,
                              label: 'اعمال فیلتر',
                              onPressed: () {
                                setState(() {
                                  _sortMode = draftSort;
                                  _periodFilter = draftPeriod;
                                });
                                Navigator.of(sheetCtx).pop();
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
                                'گزارش رسمی حساب پی‌بانک',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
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
                            _stmtRow(p, 'ماه گزارش', 'قوس ۱۴۰۵'),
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
                            _stmtRow(p, 'کد پیگیری گزارش', stmtCode, ltr: true),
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
                              label: copiedStmt ? 'کپی شد ✓' : 'کپی گزارش حساب',
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(
                                    text:
                                        'گزارش رسمی حساب پی‌بانک | صاحب حساب: ${widget.wallet.fullNameDari} | IBAN: ${widget.wallet.afghanIban} | موجودی: ${AfghanDariFormatters.formatWebAfn(widget.wallet.balanceAfn)} افغانی | کد: $stmtCode',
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
        fontWeight: FontWeight.w700,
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
    final rawQuery = _searchCtrl.text.trim();
    final queryLower = rawQuery.toLowerCase();
    final queryAscii = AfghanDariFormatters.toEnglishDigits(queryLower);
    final activePillBg = p.isDark ? p.pistachioFill : const Color(0xFF0F2916);
    final activePillFg = p.isDark ? p.pistachioOnFill : Colors.white;

    final totalIncoming = widget.transactions
        .where((TransactionRecordEntity t) =>
            t.isInbound && t.status != TransferPhaseStatus.voidedByUndo)
        .fold<int>(0, (int sum, TransactionRecordEntity t) => sum + t.amountAfn);
    final totalOutgoing = widget.transactions
        .where((TransactionRecordEntity t) =>
            !t.isInbound && t.status != TransferPhaseStatus.voidedByUndo)
        .fold<int>(0, (int sum, TransactionRecordEntity t) => sum + t.amountAfn);

    final filtered = widget.transactions.where((TransactionRecordEntity tx) {
      if (_categoryFilter == 1 && !tx.isInbound) return false;
      if (_categoryFilter == 2 && tx.isInbound) return false;
      if (_categoryFilter == 3 && !_isServiceOrBill(tx)) return false;

      if (_periodFilter == _HistoryPeriodFilter.todayOnly && _dateGroupOf(tx) != 'امروز') {
        return false;
      }
      if (_periodFilter == _HistoryPeriodFilter.recent) {
        final grp = _dateGroupOf(tx);
        if (grp != 'امروز' && grp != 'دیروز') return false;
      }

      if (queryLower.isEmpty) return true;
      final amtStr = tx.amountAfn.toString();
      final amtFa = AfghanDariFormatters.formatWebAfn(tx.amountAfn);
      return tx.counterpartyName.toLowerCase().contains(queryLower) ||
          tx.memoDari.toLowerCase().contains(queryLower) ||
          tx.referenceCode.toLowerCase().contains(queryLower) ||
          tx.effectiveShariaLabel.toLowerCase().contains(queryLower) ||
          amtStr.contains(queryAscii) ||
          amtFa.contains(rawQuery);
    }).toList();

    if (_sortMode == _HistorySortMode.highestAmount) {
      filtered.sort((TransactionRecordEntity a, TransactionRecordEntity b) =>
          b.amountAfn.compareTo(a.amountAfn));
    } else if (_sortMode == _HistorySortMode.lowestAmount) {
      filtered.sort((TransactionRecordEntity a, TransactionRecordEntity b) =>
          a.amountAfn.compareTo(b.amountAfn));
    }

    // Group transactions by date when in default chronological order
    final List<(String title, List<TransactionRecordEntity> items)> groups =
        <(String, List<TransactionRecordEntity>)>[];
    if (_sortMode == _HistorySortMode.newest) {
      final map = <String, List<TransactionRecordEntity>>{};
      for (final tx in filtered) {
        final key = _dateGroupOf(tx);
        map.putIfAbsent(key, () => <TransactionRecordEntity>[]).add(tx);
      }
      for (final entry in map.entries) {
        groups.add((entry.key, entry.value));
      }
    } else if (filtered.isNotEmpty) {
      final sortHeader = _sortMode == _HistorySortMode.highestAmount
          ? 'مرتب‌شده بر اساس بیشترین مبلغ'
          : 'مرتب‌شده بر اساس کمترین مبلغ';
      groups.add((sortHeader, filtered));
    }

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: <Widget>[
            // 1. Minimal 3-Zone Header (`Back | تراکنش‌ها | Statement`)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                PBankCircleIconButton(
                  tooltip: 'بازگشت',
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                ),
                Text(
                  'تراکنش‌ها',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                PBankCircleIconButton(
                  tooltip: 'گزارش رسمی حساب',
                  onTap: () => _openOfficialStatementModal(totalIncoming, totalOutgoing),
                  child: Icon(Icons.description_outlined, size: 19, color: p.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 2. Floating Stadium Search Bar + Adjacent 48x48 Circular Filter Button
            Row(
              children: <Widget>[
                Expanded(
                  child: PBankSurfaceCard(
                    borderRadius: 999,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: SizedBox(
                      height: 46,
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.search_rounded, size: 20, color: p.textTertiary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (_) => setState(() {}),
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'جستجوی تراکنش‌ها...',
                                hintStyle: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: p.textTertiary,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                          if (rawQuery.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(Icons.close_rounded, size: 18, color: p.textTertiary),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    PBankCircleIconButton(
                      size: 48,
                      tooltip: 'فیلتر و خلاصه مالی',
                      onTap: () => _openFilterAndCashflowSheet(totalIncoming, totalOutgoing),
                      child: Icon(Icons.tune_rounded, size: 20, color: p.textPrimary),
                    ),
                    if (_hasAdvancedFilter)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: p.pistachioInk,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.canvas, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 3. Horizontal Filter Pill Row (`همه` | `واریزها` | `برداشت‌ها` | `خدمات و بل‌ها`)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final item in const <(int, String)>[
                    (0, 'همه'),
                    (1, 'واریزها'),
                    (2, 'برداشت‌ها'),
                    (3, 'خدمات و بل‌ها'),
                  ]) ...<Widget>[
                    if (item.$1 > 0) const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _categoryFilter = item.$1);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _categoryFilter == item.$1 ? activePillBg : p.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: _categoryFilter == item.$1
                              ? null
                              : Border.all(
                                  color: p.isDark ? p.border : p.border.withValues(alpha: 0.78),
                                  width: p.isDark ? 1.0 : 0.75,
                                ),
                          boxShadow: _categoryFilter == item.$1 || p.isDark
                              ? const <BoxShadow>[]
                              : const <BoxShadow>[
                                  BoxShadow(
                                    color: Color(0x080E1711),
                                    blurRadius: 10,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                        ),
                        child: Text(
                          item.$2,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _categoryFilter == item.$1 ? activePillFg : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Active Filter Count Strip
            if (_hasAnyFilter && filtered.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${AfghanDariFormatters.toDariDigits('${filtered.length}')} تراکنش یافت شد',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _resetAllFilters,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                        child: Text(
                          'پاک کردن فیلترها',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: p.pistachioInk,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            // 4. Empty States OR Date-Grouped Floating Cards
            if (widget.transactions.isEmpty)
              _buildZeroTransactionsEmptyCard(p)
            else if (groups.isEmpty)
              _buildNoFilterMatchEmptyCard(p)
            else
              for (var g = 0; g < groups.length; g++) ...<Widget>[
                if (g > 0) const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.only(right: 6, bottom: 8),
                  child: Text(
                    groups[g].$1,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                ),
                PBankSurfaceCard(
                  borderRadius: 24,
                  child: Column(
                    children: <Widget>[
                      for (var i = 0; i < groups[g].$2.length; i++) ...<Widget>[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 0.9,
                            indent: 72,
                            endIndent: 16,
                            color: p.border.withValues(alpha: 0.72),
                          ),
                        _buildTransactionRow(p, groups[g].$2[i]),
                      ],
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionRow(PBankPalette p, TransactionRecordEntity tx) {
    final isVoided = tx.status == TransferPhaseStatus.voidedByUndo;
    final canUndo = tx.status == TransferPhaseStatus.pendingUndoWindow &&
        tx.undoRemainingSeconds > 0 &&
        widget.onTapUndo != null;
    final subtitle = '${_shortCategoryLabel(tx)} · ${_timeLabelOf(tx)}';
    final amountPrefix = tx.isInbound ? '+' : '−';

    return InkWell(
      onTap: () => HomeScreen.showOfficialReceiptSheet(
        context: context,
        tx: tx,
        wallet: widget.wallet,
        premium: widget.premiumSettings,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            _buildTransactionTileIcon(tx, p),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    tx.counterpartyName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: isVoided ? p.textSecondary : p.textPrimary,
                      decoration: isVoided ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: p.textTertiary,
                    ),
                  ),
                  if (canUndo) ...<Widget>[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () => widget.onTapUndo?.call(tx.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: p.dangerSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'لغو انتقال (${AfghanDariFormatters.toDariDigits('${tx.undoRemainingSeconds}')}ث)',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.danger,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '$amountPrefix${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} افغانی',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: isVoided
                    ? p.textTertiary
                    : (tx.isInbound ? p.pistachioInk : p.textPrimary),
                decoration: isVoided ? TextDecoration.lineThrough : null,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildZeroTransactionsEmptyCard(PBankPalette p) {
    return PBankSurfaceCard(
      borderRadius: 28,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      child: Column(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: p.pistachioSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(Icons.receipt_long_outlined, size: 26, color: p.pistachioInk),
          ),
          const SizedBox(height: 14),
          Text(
            'هنوز تراکنشی ثبت نشده است',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'با اولین شارژ حساب یا انتقال پول، تمام تراکنش‌های شما با دسته‌بندی روزانه اینجا نمایش داده می‌شود.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12.5,
              height: 1.6,
              color: p.textSecondary,
            ),
          ),
          if (widget.onTapTopUp != null) ...<Widget>[
            const SizedBox(height: 18),
            PBankPrimaryPillButton(
              height: 48,
              usePistachio: true,
              icon: Icons.add_rounded,
              label: 'افزایش موجودی حساب',
              onPressed: widget.onTapTopUp,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNoFilterMatchEmptyCard(PBankPalette p) {
    return PBankSurfaceCard(
      borderRadius: 28,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.search_off_rounded, size: 24, color: p.textSecondary),
          ),
          const SizedBox(height: 12),
          Text(
            'تراکنشی با این مشخصات یافت نشد',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          PBankPrimaryPillButton(
            height: 46,
            usePistachio: false,
            label: 'پاک کردن فیلترها',
            onPressed: _resetAllFilters,
          ),
        ],
      ),
    );
  }
}
