import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import 'afghan_daily_tools_screen.dart';

enum _ServiceViewId { grid, mobileCredit, electricityBill, allTools }

/// Minimal 2026 Quiet-Luxury Services Hub (`پرداخت و خدمات`) + Sub-flows:
/// 1. Side-by-side Core Payment Bento Pair (`کریدیت موبایل` & `صرفیه برق برشنا`)
/// 2. Elevated inline `ابزارهای روزمره` 6-tile quick grid + `همه ابزارها (۱۲) ←`
/// 3. Zero-friction Mobile Top-Up (`خرید کریدیت موبایل`) with quick contact avatars,
///    auto carrier detection, live 10% ATRA tax breakdown (`خالص دریافتی در سیم‌کارت`),
///    and segmented switching between `کریدیت مستقیم` and `بسته‌های اینترنت`.
/// 4. Minimal Breshna Electricity Bill (`پرداخت بل برق برشنا`) with 1-tap QR scan,
///    saved meter selector, stepped tariff breakdown, and instant receipt.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({
    super.key,
    required this.isPlatinum,
    required this.breshnaMeters,
    required this.bundles,
    required this.onExecuteTopUp,
    required this.onExecuteBreshnaPayment,
    required this.onAddMeter,
    this.beneficiaries = const <BeneficiaryEntity>[],
    this.walletBalanceAfn = 0,
    this.onToggleBreshnaAutoMonthly,
    this.onSubViewChanged,
  });

  final bool isPlatinum;
  final List<BreshnaMeterEntity> breshnaMeters;
  final List<TelecomBundleEntity> bundles;
  final List<BeneficiaryEntity> beneficiaries;
  final bool Function({
    required String phone,
    required String carrierNameDari,
    required int amountAfn,
    String? bundleTitleDari,
  }) onExecuteTopUp;
  final bool Function(BreshnaMeterEntity meter) onExecuteBreshnaPayment;
  final void Function({required String nicknameDari, required String meterDigits}) onAddMeter;
  final int walletBalanceAfn;
  final ValueChanged<String>? onToggleBreshnaAutoMonthly;
  final ValueChanged<bool>? onSubViewChanged;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  _ServiceViewId _activeView = _ServiceViewId.grid;

  // Mobile Credit State
  final TextEditingController _phoneSubCtrl = TextEditingController();
  final TextEditingController _creditAmtCtrl = TextEditingController(text: '100');
  int _mobileTab = 0; // 0 = کریدیت مستقیم, 1 = بسته‌های اینترنت
  String _selectedContactName = '';
  String? _selectedBundleId;
  String? _creditError;

  // Breshna State
  String _breshnaMode = 'saved'; // 'saved' | 'new'
  String _selectedMeterId = '';
  final TextEditingController _meterLookupCtrl = TextEditingController();
  final TextEditingController _meterNicknameCtrl = TextEditingController();
  String? _breshnaError;
  String? _initialToolId;

  // Shared Official Receipt State
  ({
    bool isBreshna,
    int amountAfn,
    String subtitleFa,
    String refCode,
    String extraLineFa,
    String? dabsBillNo,
  })? _doneReceipt;
  bool _copiedRef = false;

  @override
  void dispose() {
    _phoneSubCtrl.dispose();
    _creditAmtCtrl.dispose();
    _meterLookupCtrl.dispose();
    _meterNicknameCtrl.dispose();
    super.dispose();
  }

  void _setView(_ServiceViewId next, {String? initialToolId}) {
    setState(() {
      _activeView = next;
      _initialToolId = next == _ServiceViewId.allTools ? initialToolId : null;
      _doneReceipt = null;
      _creditError = null;
      _breshnaError = null;
    });
    widget.onSubViewChanged?.call(next != _ServiceViewId.grid);
  }

  ({String id, String nameFa, Color dotColor, AfghanTelecomCarrier? carrier}) _detectOperator(
    String rawSub,
  ) {
    final digits = AfghanDariFormatters.toEnglishDigits(rawSub).replaceAll(RegExp(r'\D'), '');
    final full = digits.startsWith('93') && digits.length >= 11
        ? '0${digits.substring(2, 11)}'
        : (digits.startsWith('0') ? digits : '0$digits');
    final p3 = full.length >= 3 ? full.substring(0, 3) : '';
    return switch (p3) {
      '079' || '072' => (
          id: 'roshan',
          nameFa: 'روشن',
          dotColor: const Color(0xFFE11D48),
          carrier: AfghanTelecomCarrier.roshan,
        ),
      '078' || '073' => (
          id: 'etisalat',
          nameFa: 'اتصالات',
          dotColor: const Color(0xFF65A30D),
          carrier: AfghanTelecomCarrier.etisalat,
        ),
      '070' || '071' => (
          id: 'awcc',
          nameFa: 'افغان بیسیم',
          dotColor: const Color(0xFF2563EB),
          carrier: AfghanTelecomCarrier.awcc,
        ),
      '077' || '076' => (
          id: 'atoma',
          nameFa: 'اتوما',
          dotColor: const Color(0xFF1D4ED8),
          carrier: AfghanTelecomCarrier.atoma,
        ),
      '074' => (
          id: 'salaam',
          nameFa: 'سلام',
          dotColor: const Color(0xFF0284C7),
          carrier: AfghanTelecomCarrier.salaam,
        ),
      _ => (
          id: 'unknown',
          nameFa: '',
          dotColor: const Color(0xFF1D5724),
          carrier: null,
        ),
    };
  }

  String _normalizedTenDigitPhone() {
    final digits =
        AfghanDariFormatters.toEnglishDigits(_phoneSubCtrl.text).replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('93') && digits.length >= 11) return '0${digits.substring(2, 11)}';
    if (digits.startsWith('0')) {
      return digits.substring(0, digits.length.clamp(0, 10));
    }
    return '0${digits.substring(0, digits.length.clamp(0, 9))}';
  }

  int get _creditAmount =>
      int.tryParse(AfghanDariFormatters.toEnglishDigits(_creditAmtCtrl.text.trim())) ?? 0;

  void _selectContactForTopUp(String nameDari, String rawPhone) {
    final digits = AfghanDariFormatters.toEnglishDigits(rawPhone).replaceAll(RegExp(r'\D'), '');
    final norm = digits.startsWith('93') && digits.length >= 11
        ? digits.substring(2, 11)
        : (digits.startsWith('0') && digits.length >= 10 ? digits.substring(1, 10) : digits);
    setState(() {
      _phoneSubCtrl.text = norm.length == 9
          ? '${norm.substring(0, 3)} ${norm.substring(3, 6)} ${norm.substring(6, 9)}'
          : norm;
      _selectedContactName = nameDari;
      _creditError = null;
    });
  }

  void _openContactsPicker() {
    final searchCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return StatefulBuilder(
          builder: (BuildContext sCtx, StateSetter setSheetState) {
            final q = searchCtrl.text.trim();
            final savedContacts = widget.beneficiaries
                .where((BeneficiaryEntity b) => b.phone.trim().isNotEmpty)
                .map((BeneficiaryEntity b) {
              final op = _detectOperator(b.phone);
              final digits = b.phone.replaceAll(RegExp(r'\D'), '');
              final norm = digits.startsWith('0') ? digits : '0$digits';
              return (b.nameDari, op.nameFa.isEmpty ? 'موبایل افغانستان' : op.nameFa, norm);
            }).toList();
            final list = savedContacts
                .where((c) => q.isEmpty || c.$1.contains(q) || c.$3.contains(q))
                .toList();
            return Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 40,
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
                      Text(
                        'انتخاب شماره از مخاطبین',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      PBankCircleIconButton(
                        size: 40,
                        backgroundColor: p.subtle,
                        onTap: () => Navigator.of(sCtx).pop(),
                        child: Icon(Icons.close_rounded, size: 18, color: p.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (savedContacts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
                      child: Text(
                        'هنوز مخاطبی ذخیره نشده است. شماره موبایل را مستقیماً وارد کنید.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          color: p.textSecondary,
                        ),
                      ),
                    )
                  else ...<Widget>[
                    TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: PBankInputDecoration.filled(
                        p,
                        hintText: 'جستجوی نام یا شماره...',
                        prefixIcon: Icon(Icons.search_rounded, size: 19, color: p.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 250),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: list.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: p.border),
                        itemBuilder: (_, int i) {
                          final item = list[i];
                          return InkWell(
                            onTap: () {
                              _selectContactForTopUp(item.$1, item.$3);
                              Navigator.of(sCtx).pop();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        item.$1,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        item.$2,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      item.$3,
                                      style: TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: p.pistachioInk,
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
            );
          },
        );
      },
    );
  }

  void _openConfirmPaymentSheet({
    required int amount,
    required String recipientLineFa,
    required String recipientCodeLtr,
    required String detailLineFa,
    required VoidCallback onConfirmed,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: SafeArea(
            top: false,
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
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'تأیید نهایی پرداخت',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    PBankCircleIconButton(
                      size: 40,
                      backgroundColor: p.subtle,
                      onTap: () => Navigator.of(ctx).pop(),
                      child: Icon(Icons.close_rounded, size: 18, color: p.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Text(
                            AfghanDariFormatters.formatWebAfn(amount),
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'افغانی',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.pistachioInk,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${AfghanDariFormatters.numberToDariWords(amount)} افغانی',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.pistachioInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _confirmRow(p, 'خدمت', recipientLineFa),
                const SizedBox(height: 8),
                _confirmRow(p, 'شماره / شناسه', recipientCodeLtr, ltr: true),
                const SizedBox(height: 8),
                _confirmRow(p, 'جزئیات', detailLineFa),
                const SizedBox(height: 18),
                PBankPrimaryPillButton(
                  height: 52,
                  usePistachio: true,
                  icon: Icons.check_circle_outline_rounded,
                  label: 'تأیید و پرداخت ${AfghanDariFormatters.formatWebAfn(amount)} افغانی',
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onConfirmed();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _confirmRow(PBankPalette p, String k, String v, {bool ltr = false, bool green = false}) {
    final val = Text(
      v,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: TextStyle(
        fontFamily: ltr ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: green ? p.pistachioInk : p.textPrimary,
      ),
    );
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            k,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13, color: p.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: ltr ? Directionality(textDirection: TextDirection.ltr, child: val) : val,
        ),
      ],
    );
  }

  void _openFullBillModal(BreshnaMeterEntity bill, {required int initialTab}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        int tab = initialTab;
        return StatefulBuilder(
          builder: (BuildContext sCtx, StateSetter setModalState) {
            return Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(sCtx).size.height * 0.86),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'برگه رسمی بل برق برشنا',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      PBankCircleIconButton(
                        size: 38,
                        backgroundColor: p.subtle,
                        onTap: () => Navigator.of(sCtx).pop(),
                        child: Icon(Icons.close_rounded, size: 18, color: p.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => tab = 0),
                            child: Container(
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: tab == 0 ? p.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'جدول ارقام و پلکان',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: tab == 0 ? p.textPrimary : p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => tab = 1),
                            child: Container(
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: tab == 1 ? p.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'تصویر برگه کاغذی',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: tab == 1 ? p.textPrimary : p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: tab == 1
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.asset(
                                'assets/images/real-breshna-paper-bill.jpg',
                                fit: BoxFit.contain,
                              ),
                            )
                          : Column(
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: p.subtle,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Column(
                                    children: <Widget>[
                                      _confirmRow(p, 'نمبر بل', bill.billNo),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'مشترک',
                                        '${bill.customerNameDari} (${bill.fatherNameDari})',
                                      ),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'اشتراک / میتر',
                                        '${bill.subscriptionNo} / ${bill.meterNo}',
                                        ltr: true,
                                      ),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'نشانی و جنکشن',
                                        '${bill.addressDari} · ${bill.junctionDari}',
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                PBankSurfaceCard(
                                  borderRadius: 18,
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    children: <Widget>[
                                      Text(
                                        'گذشته: ${AfghanDariFormatters.toDariDigits(bill.previousKwh.toString())}  ·  حالیه: ${AfghanDariFormatters.toDariDigits(bill.currentKwh.toString())}  ·  مصرف: ${AfghanDariFormatters.toDariDigits(bill.consumedKwh.toString())} kWh',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const Divider(height: 18),
                                      _confirmRow(p, 'پله ۱ (۰ تا ۱۰۰ کیلووات · فی ۲.۵۰)', '۲۵۰ افغانی'),
                                      const SizedBox(height: 6),
                                      _confirmRow(p, 'پله ۲ (۱۰۱ تا ۲۰۰ کیلووات · فی ۳.۷۵)', '۳۷۵ افغانی'),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'پله ۳ (مازاد بر ۲۰۰ کیلووات · فی ۶.۲۵)',
                                        '${AfghanDariFormatters.formatWebAfn((bill.payableAfn - 625 - bill.miscAfn).clamp(0, 99999))} افغانی',
                                      ),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'قرطاسیه و خدمات میتر',
                                        '${AfghanDariFormatters.toDariDigits(bill.miscAfn.toString())} افغانی',
                                      ),
                                      const Divider(height: 18),
                                      _confirmRow(
                                        p,
                                        'مبلغ قابل تادیه',
                                        '${AfghanDariFormatters.formatWebAfn(bill.payableAfn)} افغانی',
                                        green: true,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PBankPrimaryPillButton(
                    height: 48,
                    usePistachio: true,
                    label: 'بستن',
                    onPressed: () => Navigator.of(sCtx).pop(),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openBreshnaQrModal() {
    final qrDigitsCtrl = TextEditingController(text: '136478');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: p.border)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'اسکن بارکد بل برق برشنا',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      PBankCircleIconButton(
                        size: 38,
                        backgroundColor: p.subtle,
                        onTap: () => Navigator.of(ctx).pop(),
                        child: Icon(Icons.close_rounded, size: 18, color: p.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    height: 156,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0D0C),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFA3E063), width: 1.5),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.qr_code_scanner_rounded, size: 54, color: Color(0xFFA3E063)),
                        SizedBox(height: 8),
                        Text(
                          'کد QR پایین برگه بل کاغذی برشنا را در کادر قرار دهید',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFF3F5F2),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: qrDigitsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: PBankInputDecoration.filled(
                        p,
                        hintText: 'نمبر اشتراک روی بارکد (مثلاً: 136478)',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: PBankPrimaryPillButton(
                      height: 50,
                      usePistachio: true,
                      icon: Icons.bolt_rounded,
                      label: 'خواندن بارکد و نمایش بل',
                      onPressed: () {
                        final clean = AfghanDariFormatters.toEnglishDigits(qrDigitsCtrl.text)
                            .replaceAll(RegExp(r'\D'), '');
                        if (clean.length >= 5) {
                          widget.onAddMeter(nicknameDari: 'منزل', meterDigits: clean);
                          setState(() => _breshnaMode = 'saved');
                          Navigator.of(ctx).pop();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);

    if (_doneReceipt != null) {
      return _buildDoneReceiptView(p);
    }

    return switch (_activeView) {
      _ServiceViewId.grid => _buildGridHub(p),
      _ServiceViewId.mobileCredit => _buildMobileCreditSubView(p),
      _ServiceViewId.electricityBill => _buildElectricitySubView(p),
      _ServiceViewId.allTools => AfghanDailyToolsScreen(
          initialToolId: _initialToolId,
          onBackToServices: () => _setView(_ServiceViewId.grid),
        ),
    };
  }

  // ===========================================================================
  // OFFICIAL PAYMENT RECEIPT VIEW
  // ===========================================================================
  Widget _buildDoneReceiptView(PBankPalette p) {
    final rec = _doneReceipt!;
    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: <Widget>[
            PBankSurfaceCard(
              borderRadius: 28,
              padding: const EdgeInsets.all(22),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(color: p.pistachioSoft, shape: BoxShape.circle),
                    child: Icon(Icons.check_rounded, size: 28, color: p.pistachioInk),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    rec.isBreshna ? 'بل برق برشنا تسویه شد' : 'کریدت موبایل ارسال شد',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    rec.subtitleFa,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: <Widget>[
                        Text(
                          '${AfghanDariFormatters.formatWebAfn(rec.amountAfn)} افغانی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${AfghanDariFormatters.numberToDariWords(rec.amountAfn)} افغانی',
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
                  const SizedBox(height: 16),
                  Divider(height: 1, color: p.border),
                  const SizedBox(height: 12),
                  _confirmRow(p, 'کد پیگیری', rec.refCode, ltr: true),
                  if (rec.dabsBillNo != null) ...<Widget>[
                    const SizedBox(height: 8),
                    _confirmRow(p, 'نمبر اشتراک برشنا', rec.dabsBillNo!, ltr: true),
                  ],
                  const SizedBox(height: 8),
                  _confirmRow(p, 'جزئیات', rec.extraLineFa),
                  const SizedBox(height: 8),
                  _confirmRow(
                    p,
                    'موجودی باقی‌مانده',
                    '${AfghanDariFormatters.formatWebAfn(widget.walletBalanceAfn)} افغانی',
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PBankPrimaryPillButton(
                          height: 48,
                          fontSize: 13,
                          usePistachio: false,
                          icon: _copiedRef ? Icons.check_rounded : Icons.copy_rounded,
                          label: _copiedRef ? 'کپی شد ✓' : 'کپی کد پیگیری',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: rec.refCode)).catchError((_) {});
                            setState(() => _copiedRef = true);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PBankPrimaryPillButton(
                          height: 48,
                          fontSize: 13,
                          usePistachio: true,
                          label: 'بازگشت به خدمات',
                          onPressed: () => _setView(_ServiceViewId.grid),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // VIEW 1: MINIMAL SERVICES HUB (2 BENTO PAYMENT CARDS + ELEVATED DAILY TOOLS)
  // ===========================================================================
  Widget _buildGridHub(PBankPalette p) {
    final unpaidCount =
        widget.breshnaMeters.where((BreshnaMeterEntity m) => !m.isPaid).length;

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: <Widget>[
            // 1. Minimal Architectural Header + Live Balance
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Text(
                    'پرداخت و خدمات',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'موجودی: ${AfghanDariFormatters.formatWebAfn(widget.walletBalanceAfn)} ؋',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: p.pistachioInk,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 2. Side-by-Side Core Payment Bento Cards (کریدیت موبایل + صرفیه برق برشنا)
            Row(
              children: <Widget>[
                Expanded(
                  child: _buildBentoServiceCard(
                    p: p,
                    key: const Key('service-card-mobile-credit'),
                    title: 'کریدیت موبایل',
                    subtitle: 'شارژ فوری و بسته‌های اینترنت',
                    metaLine: 'روشن · اتصالات · بیسیم · اتوما · سلام',
                    icon: Icons.sim_card_rounded,
                    isAccent: true,
                    onTap: () => _setView(_ServiceViewId.mobileCredit),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildBentoServiceCard(
                    p: p,
                    key: const Key('service-card-breshna-bill'),
                    title: 'صرفیه برق برشنا',
                    subtitle: unpaidCount > 0
                        ? '${AfghanDariFormatters.toDariDigits(unpaidCount.toString())} بل آماده پرداخت'
                        : 'استعلام با شماره یا بارکد QR',
                    metaLine: 'د افغانستان برشنا شرکت',
                    icon: Icons.bolt_rounded,
                    isAccent: false,
                    onTap: () => _setView(_ServiceViewId.electricityBill),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 3. Compact Single-Card Entry to the 12 Afghan Daily Tools (`ابزارهای روزمره`)
            PBankSurfaceCard(
              key: const ValueKey<String>('open-all-afghan-tools'),
              borderRadius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              onTap: () => _setView(_ServiceViewId.allTools),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: p.pistachioInk.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Icon(
                      Icons.grid_view_rounded,
                      size: 21,
                      color: p.pistachioInk,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                'ابزارهای روزمره',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: p.pistachioSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '۱۲ ابزار',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.pistachioInk,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'نرخ اسعار سرای شهزاده · طلا و توله · تقویم · جریب · زکات و...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: p.subtle,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.chevron_left_rounded,
                      size: 19,
                      color: p.pistachioInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBentoServiceCard({
    required PBankPalette p,
    required Key key,
    required String title,
    required String subtitle,
    required String metaLine,
    required IconData icon,
    required bool isAccent,
    required VoidCallback onTap,
  }) {
    return PBankSurfaceCard(
      key: key,
      borderRadius: 24,
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isAccent ? p.pistachioFill : p.pistachioSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: isAccent ? p.pistachioOnFill : p.pistachioInk,
                ),
              ),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: p.subtle,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_outward_rounded, size: 15, color: p.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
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
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            metaLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11,
              color: p.textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // VIEW 2: MINIMAL MOBILE CREDIT & INTERNET BUNDLES (`کریدیت موبایل`)
  // ===========================================================================
  Widget _buildMobileCreditSubView(PBankPalette p) {
    final op = _detectOperator(_phoneSubCtrl.text);
    final creditAmt = _creditAmount;
    final netSimAfn = creditAmt >= 20 ? (creditAmt - (creditAmt ~/ 10)) : 0;
    final atraTaxAfn = creditAmt >= 20 ? (creditAmt ~/ 10) : 0;

    final filteredBundles = op.carrier == null
        ? widget.bundles
        : widget.bundles
            .where((TelecomBundleEntity b) => b.carrier == op.carrier)
            .toList();
    final effectiveBundles =
        filteredBundles.isNotEmpty ? filteredBundles : widget.bundles;
    final activeBundle = effectiveBundles
            .where((TelecomBundleEntity b) => b.id == _selectedBundleId)
            .firstOrNull ??
        (effectiveBundles.isNotEmpty ? effectiveBundles.first : null);

    final quickContacts = widget.beneficiaries
        .where((BeneficiaryEntity b) => b.phone.trim().isNotEmpty)
        .take(5)
        .toList();

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          children: <Widget>[
            // 1. Clean Top Header Bar (No giant 210px stock image banner)
            _buildSubViewHeader(
              p: p,
              title: 'خرید کریدیت موبایل',
              onBack: () => _setView(_ServiceViewId.grid),
            ),
            const SizedBox(height: 14),

            // 2. Mode Switcher: کریدیت مستقیم | بسته‌های اینترنت
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: p.subtle,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border.withValues(alpha: 0.7)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _mobileTab = 0;
                        _creditError = null;
                      }),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _mobileTab == 0 ? p.surface : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'کریدیت مستقیم',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            fontWeight: _mobileTab == 0 ? FontWeight.w800 : FontWeight.w600,
                            color: _mobileTab == 0 ? p.textPrimary : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _mobileTab = 1;
                        _creditError = null;
                      }),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _mobileTab == 1 ? p.surface : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'بسته‌های اینترنت',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            fontWeight: _mobileTab == 1 ? FontWeight.w800 : FontWeight.w600,
                            color: _mobileTab == 1 ? p.textPrimary : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 3. Phone Number & Quick Contact Avatars Card
            PBankSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Text(
                              'شماره موبایل',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            if (op.nameFa.isNotEmpty) ...<Widget>[
                              const SizedBox(width: 8),
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: op.dotColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  _selectedContactName.isNotEmpty
                                      ? '${op.nameFa} · $_selectedContactName'
                                      : op.nameFa,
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
                            ],
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: _openContactsPicker,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(Icons.people_outline_rounded, size: 15, color: p.pistachioInk),
                            const SizedBox(width: 4),
                            Text(
                              'همه مخاطبین',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: p.pistachioInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Container(
                      height: 54,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: p.subtle,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: <Widget>[
                          const AfghanistanFlagMiniSvg(width: 20, height: 14),
                          const SizedBox(width: 8),
                          Text(
                            '+93',
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 22,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            color: p.border,
                          ),
                          Expanded(
                            child: TextField(
                              controller: _phoneSubCtrl,
                              keyboardType: TextInputType.phone,
                              onChanged: (_) => setState(() {
                                _selectedContactName = '';
                                _creditError = null;
                              }),
                              style: TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 17.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: p.textPrimary,
                              ),
                              decoration: const InputDecoration(
                                hintText: '799 123 456',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                          if (_phoneSubCtrl.text.isNotEmpty)
                            IconButton(
                              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                              padding: EdgeInsets.zero,
                              onPressed: () => setState(() {
                                _phoneSubCtrl.clear();
                                _selectedContactName = '';
                                _creditError = null;
                              }),
                              icon: Icon(Icons.close_rounded, size: 17, color: p.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (quickContacts.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          for (final c in quickContacts)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: GestureDetector(
                                onTap: () => _selectContactForTopUp(c.nameDari, c.phone),
                                child: Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _selectedContactName == c.nameDari
                                        ? p.pistachioSoft
                                        : p.subtle,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: _selectedContactName == c.nameDari
                                          ? p.pistachioInk
                                          : p.border,
                                    ),
                                  ),
                                  child: Text(
                                    c.nameDari.split(' ').first,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: _selectedContactName == c.nameDari
                                          ? p.pistachioInk
                                          : p.textPrimary,
                                    ),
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
            const SizedBox(height: 14),

            // 4A. Direct Credit Amount Card + 10% ATRA Tax Transparency
            if (_mobileTab == 0)
              PBankSurfaceCard(
                borderRadius: 24,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            'مبلغ کریدیت',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'موجودی: ${AfghanDariFormatters.formatWebAfn(widget.walletBalanceAfn)} افغانی',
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
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Text(
                          'افغانی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: TextField(
                              controller: _creditAmtCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() => _creditError = null),
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                              decoration: const InputDecoration(
                                hintText: '100',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        for (final amt in const <int>[50, 100, 250, 500, 1000]) ...<Widget>[
                          if (amt != 50) const SizedBox(width: 6),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() {
                                _creditAmtCtrl.text = amt.toString();
                                _creditError = null;
                              }),
                              child: Container(
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: creditAmt == amt ? p.pistachioFill : p.subtle,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  AfghanDariFormatters.toDariDigits(amt.toString()),
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: creditAmt == amt ? p.pistachioOnFill : p.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (creditAmt >= 20) ...<Widget>[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'خالص دریافتی در سیم‌کارت (پس از ۱۰٪ مالیات اترا)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11.5,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${AfghanDariFormatters.formatWebAfn(netSimAfn)} ؋ (-${AfghanDariFormatters.toDariDigits(atraTaxAfn.toString())})',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: p.pistachioInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              )
            // 4B. Telecom Data Bundles List
            else
              PBankSurfaceCard(
                borderRadius: 24,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            op.nameFa.isNotEmpty
                                ? 'بسته‌های اینترنت ${op.nameFa}'
                                : 'بسته‌های اینترنت شبکه‌ها',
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
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'موجودی: ${AfghanDariFormatters.formatWebAfn(widget.walletBalanceAfn)} ؋',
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
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final b in effectiveBundles)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _selectedBundleId = b.id;
                            _creditError = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: activeBundle?.id == b.id ? p.pistachioSoft : p.subtle,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: activeBundle?.id == b.id ? p.pistachioInk : p.border,
                                width: activeBundle?.id == b.id ? 1.4 : 0.8,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        b.titleDari,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${b.carrierNameDari} · اعتبار ${b.validityDari}',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${AfghanDariFormatters.formatWebAfn(b.priceAfn)} افغانی',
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
                      ),
                  ],
                ),
              ),

            if (_creditError != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _creditError!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.danger,
                ),
              ),
            ],

            const SizedBox(height: 16),
            Builder(
              builder: (_) {
                final payableAmount =
                    _mobileTab == 0 ? creditAmt : (activeBundle?.priceAfn ?? 0);
                final ctaLabel = _mobileTab == 0
                    ? 'ارسال کریدیت · ${AfghanDariFormatters.formatWebAfn(payableAmount)} افغانی'
                    : 'فعال‌سازی بسته · ${AfghanDariFormatters.formatWebAfn(payableAmount)} افغانی';

                return PBankPrimaryPillButton(
                  height: 52,
                  usePistachio: true,
                  label: ctaLabel,
                  onPressed: payableAmount < 20
                      ? null
                      : () {
                          final phone10 = _normalizedTenDigitPhone();
                          if (!RegExp(r'^07\d{8}$').hasMatch(phone10)) {
                            setState(
                              () => _creditError =
                                  'شماره موبایل باید ۱۰ رقم و با ۰۷ شروع شود (مثال: ۰۷۹۹۱۲۳۴۵۶)',
                            );
                            return;
                          }
                          if (payableAmount > widget.walletBalanceAfn) {
                            final diff = payableAmount - widget.walletBalanceAfn;
                            setState(
                              () => _creditError =
                                  'موجودی کافی نیست. کسری: ${AfghanDariFormatters.formatWebAfn(diff)} افغانی.',
                            );
                            return;
                          }
                          final opLabel = op.nameFa.isEmpty
                              ? (_mobileTab == 1 && activeBundle != null
                                  ? activeBundle.carrierNameDari
                                  : 'روشن')
                              : op.nameFa;
                          final formatted =
                              '${phone10.substring(0, 4)} ${phone10.substring(4, 7)} ${phone10.substring(7, 10)}';
                          final bundleTitle =
                              _mobileTab == 1 ? activeBundle?.titleDari : null;

                          _openConfirmPaymentSheet(
                            amount: payableAmount,
                            recipientLineFa: bundleTitle ?? 'کریدت موبایل $opLabel',
                            recipientCodeLtr: formatted,
                            detailLineFa: bundleTitle != null
                                ? 'فعال‌سازی آنی بسته اینترنت $opLabel'
                                : 'خالص سیم‌کارت: ${AfghanDariFormatters.formatWebAfn(netSimAfn)} افغانی (۱۰٪ مالیات اترا)',
                            onConfirmed: () {
                              final ok = widget.onExecuteTopUp(
                                phone: phone10,
                                carrierNameDari: opLabel,
                                amountAfn: payableAmount,
                                bundleTitleDari: bundleTitle,
                              );
                              if (ok) {
                                setState(() {
                                  _copiedRef = false;
                                  _doneReceipt = (
                                    isBreshna: false,
                                    amountAfn: payableAmount,
                                    subtitleFa:
                                        '$opLabel · ${AfghanDariFormatters.toDariDigits(formatted)}',
                                    refCode:
                                        'PB-${(DateTime.now().millisecondsSinceEpoch % 900000) + 100000}',
                                    extraLineFa:
                                        bundleTitle ?? 'شارژ مستقیم سیم‌کارت $opLabel',
                                    dabsBillNo: null,
                                  );
                                });
                              }
                            },
                          );
                        },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // VIEW 3: MINIMAL BRESHNA ELECTRICITY BILL (`صرفیه برق برشنا`)
  // ===========================================================================
  Widget _buildElectricitySubView(PBankPalette p) {
    final hasSavedMeters = widget.breshnaMeters.isNotEmpty;
    final effectiveMode = hasSavedMeters ? _breshnaMode : 'new';
    final selectedBill = hasSavedMeters
        ? (widget.breshnaMeters
                .where((BreshnaMeterEntity m) => m.id == _selectedMeterId)
                .firstOrNull ??
            widget.breshnaMeters.first)
        : null;

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          children: <Widget>[
            // 1. Clean Top Header Bar
            _buildSubViewHeader(
              p: p,
              title: 'پرداخت بل برق برشنا',
              onBack: () => _setView(_ServiceViewId.grid),
            ),
            const SizedBox(height: 14),

            // 2. Saved Meters Horizontal Selector + "+ بل جدید"
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final meter in widget.breshnaMeters) ...<Widget>[
                    Builder(
                      builder: (_) {
                        final selected =
                            effectiveMode == 'saved' && meter.id == selectedBill?.id;
                        return GestureDetector(
                          onTap: () => setState(() {
                            _breshnaMode = 'saved';
                            _selectedMeterId = meter.id;
                          }),
                          child: Container(
                            width: 150,
                            margin: const EdgeInsets.only(left: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: selected ? p.textPrimary : p.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: selected ? null : Border.all(color: p.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Flexible(
                                      child: Text(
                                        meter.nicknameDari,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: selected ? p.canvas : p.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: meter.isPaid
                                            ? const Color(0xFFA3E063)
                                            : const Color(0xFFD97706),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  meter.isPaid
                                      ? 'تسویه شده ✓'
                                      : '${AfghanDariFormatters.formatWebAfn(meter.payableAfn)} افغانی',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? p.canvas.withValues(alpha: 0.85)
                                        : p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  GestureDetector(
                    onTap: () => setState(() => _breshnaMode = 'new'),
                    child: Container(
                      width: 146,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: effectiveMode == 'new' ? p.pistachioFill : p.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: effectiveMode == 'new'
                            ? null
                            : Border.all(color: p.pistachioInk.withValues(alpha: 0.45)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.add_rounded,
                                size: 16,
                                color: effectiveMode == 'new'
                                    ? p.pistachioOnFill
                                    : p.pistachioInk,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'استعلام بل جدید',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: effectiveMode == 'new'
                                        ? p.pistachioOnFill
                                        : p.pistachioInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'بارکد QR یا نمبر اشتراک',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11,
                              color: (effectiveMode == 'new'
                                      ? p.pistachioOnFill
                                      : p.pistachioInk)
                                  .withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 3A. Selected Digital Bill Pass
            if (effectiveMode == 'saved' && selectedBill != null) ...<Widget>[
              PBankSurfaceCard(
                borderRadius: 24,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                selectedBill.customerNameDari,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${selectedBill.addressDari} · ${selectedBill.cycleDari}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          selectedBill.isPaid ? 'پرداخت‌شده' : 'قابل پرداخت',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: selectedBill.isPaid ? p.pistachioInk : p.warning,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.subtle,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  'مبلغ قابل تادیه',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  '${AfghanDariFormatters.formatWebAfn(selectedBill.payableAfn)} افغانی',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Divider(height: 1, color: p.border),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  children: <Widget>[
                                    Text(
                                      'مصرف دوره',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 11.5,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      '${AfghanDariFormatters.toDariDigits(selectedBill.consumedKwh.toString())} کیلووات',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(width: 1, height: 26, color: p.border),
                              Expanded(
                                child: Column(
                                  children: <Widget>[
                                    Text(
                                      'مهلت تادیه',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 11.5,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      selectedBill.dueDateDari,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.warning,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(width: 1, height: 26, color: p.border),
                              Expanded(
                                child: Column(
                                  children: <Widget>[
                                    Text(
                                      'نمبر اشتراک',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 11.5,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(
                                        selectedBill.subscriptionNo,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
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
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: PBankPrimaryPillButton(
                            height: 44,
                            fontSize: 12.5,
                            usePistachio: false,
                            icon: Icons.analytics_outlined,
                            label: 'ریز درجات و پلکان',
                            onPressed: () => _openFullBillModal(selectedBill, initialTab: 0),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: PBankPrimaryPillButton(
                            height: 44,
                            fontSize: 12.5,
                            usePistachio: false,
                            icon: Icons.receipt_long_outlined,
                            label: 'تصویر برگه بل',
                            onPressed: () => _openFullBillModal(selectedBill, initialTab: 1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Divider(height: 1, color: p.border),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'دریافت خودکار بل هر دوره',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Switch.adaptive(
                          value: selectedBill.autoMonthlyFetch,
                          activeTrackColor: p.pistachioFill,
                          onChanged: (_) =>
                              widget.onToggleBreshnaAutoMonthly?.call(selectedBill.id),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (selectedBill.isPaid)
                Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.pistachioSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'این دوره تسویه شده است ✓',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                )
              else
                PBankPrimaryPillButton(
                  height: 52,
                  usePistachio: true,
                  label:
                      'پرداخت بل برق · ${AfghanDariFormatters.formatWebAfn(selectedBill.payableAfn)} افغانی',
                  onPressed: () {
                    if (selectedBill.payableAfn > widget.walletBalanceAfn) {
                      setState(
                        () => _breshnaError =
                            'موجودی حساب برای پرداخت این بل کافی نیست.',
                      );
                      return;
                    }
                    _openConfirmPaymentSheet(
                      amount: selectedBill.payableAfn,
                      recipientLineFa: 'برشنا (${selectedBill.nicknameDari})',
                      recipientCodeLtr: selectedBill.subscriptionNo,
                      detailLineFa:
                          '${selectedBill.customerNameDari} · میتر ${selectedBill.meterNo}',
                      onConfirmed: () {
                        final ok = widget.onExecuteBreshnaPayment(selectedBill);
                        if (ok) {
                          setState(() {
                            _copiedRef = false;
                            _doneReceipt = (
                              isBreshna: true,
                              amountAfn: selectedBill.payableAfn,
                              subtitleFa:
                                  '${selectedBill.customerNameDari} · میتر ${AfghanDariFormatters.toDariDigits(selectedBill.meterNo)}',
                              refCode:
                                  'PB-${(DateTime.now().millisecondsSinceEpoch % 900000) + 100000}',
                              extraLineFa: selectedBill.cycleDari,
                              dabsBillNo: selectedBill.subscriptionNo,
                            );
                          });
                        }
                      },
                    );
                  },
                ),
            ]
            // 3B. New Bill Inquiry & QR Scan Card
            else
              PBankSurfaceCard(
                borderRadius: 24,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: _openBreshnaQrModal,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.pistachioSoft,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: p.pistachioFill,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                Icons.qr_code_scanner_rounded,
                                size: 21,
                                color: p.pistachioOnFill,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'اسکن بارکد QR بل کاغذی',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'خواندن خودکار مشخصات و مبلغ از روی برگه بل',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 11.5,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, size: 19, color: p.pistachioInk),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'یا استعلام با نمبر اشتراک / میتر',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        controller: _meterLookupCtrl,
                        keyboardType: TextInputType.number,
                        decoration: PBankInputDecoration.filled(
                          p,
                          hintText: 'مثلاً: 136478',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _meterNicknameCtrl,
                      decoration: PBankInputDecoration.filled(
                        p,
                        hintText: 'نام دلخواه (مثلاً: منزل، دکان...)',
                      ),
                    ),
                    if (_breshnaError != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _breshnaError!,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.danger,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    PBankPrimaryPillButton(
                      height: 50,
                      usePistachio: true,
                      icon: Icons.search_rounded,
                      label: 'استعلام و نمایش بل برق',
                      onPressed: () {
                        final clean = AfghanDariFormatters.toEnglishDigits(
                          _meterLookupCtrl.text,
                        ).replaceAll(RegExp(r'\D'), '');
                        if (clean.length < 5) {
                          setState(
                            () => _breshnaError =
                                'نمبر اشتراک (مانند ۱۳۶۴۷۸) یا نمبر میتر را وارد کنید.',
                          );
                          return;
                        }
                        widget.onAddMeter(
                          nicknameDari: _meterNicknameCtrl.text.trim(),
                          meterDigits: clean,
                        );
                        setState(() {
                          _breshnaError = null;
                          _meterLookupCtrl.clear();
                          _meterNicknameCtrl.clear();
                          _breshnaMode = 'saved';
                        });
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubViewHeader({
    required PBankPalette p,
    required String title,
    required VoidCallback onBack,
  }) {
    return Container(
      padding: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.7))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          PBankCircleIconButton(
            key: const Key('service-subview-back-btn'),
            size: 42,
            semanticLabel: 'بازگشت',
            onTap: onBack,
            child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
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
          const SizedBox(width: 42),
        ],
      ),
    );
  }
}
