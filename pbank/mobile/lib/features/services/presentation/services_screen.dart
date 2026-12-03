import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import 'afghan_daily_tools_screen.dart';

enum _ServiceViewId { grid, mobileCredit, electricityBill, allTools }

/// 1:1 Pixel-Exact Clone of `src/components/ServicesTab.tsx`.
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
  String _selectedContactName = '';
  String? _creditError;
  int? _openCreditFaqIdx;

  // Breshna State
  String _breshnaMode = 'saved'; // 'saved' | 'new'
  String _selectedMeterId = '';
  final TextEditingController _meterLookupCtrl = TextEditingController();
  String? _breshnaError;
  int? _openBreshnaFaqIdx;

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
    super.dispose();
  }

  void _setView(_ServiceViewId next) {
    setState(() {
      _activeView = next;
      _doneReceipt = null;
      _creditError = null;
      _breshnaError = null;
    });
    widget.onSubViewChanged?.call(next != _ServiceViewId.grid);
  }

  ({String id, String nameFa, Color dotColor}) _detectOperator(String rawSub) {
    final digits = AfghanDariFormatters.toEnglishDigits(rawSub).replaceAll(RegExp(r'\D'), '');
    final full = digits.startsWith('0') ? digits : '0$digits';
    final p3 = full.length >= 3 ? full.substring(0, 3) : '';
    return switch (p3) {
      '079' || '072' => (id: 'roshan', nameFa: 'روشن', dotColor: const Color(0xFFE11D48)),
      '078' || '073' => (id: 'etisalat', nameFa: 'اتصالات', dotColor: const Color(0xFF65A30D)),
      '070' || '071' => (id: 'awcc', nameFa: 'افغان بیسیم', dotColor: const Color(0xFF2563EB)),
      '077' || '076' => (id: 'atoma', nameFa: 'اتوما', dotColor: const Color(0xFF1D4ED8)),
      '074' => (id: 'salaam', nameFa: 'سلام', dotColor: const Color(0xFF0284C7)),
      _ => (id: 'unknown', nameFa: '', dotColor: const Color(0xFF215928)),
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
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
                        'انتخاب شماره از مخاطبین شما',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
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
                      child: Column(
                        children: <Widget>[
                          Icon(Icons.people_outline_rounded, size: 28, color: p.pistachioInk),
                          const SizedBox(height: 8),
                          Text(
                            'هنوز مخاطبی در حساب شما ذخیره نشده است',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'شماره موبایل موردنظر را مستقیماً در کادر بالا وارد کنید یا از بخش ارسال پول مخاطب اضافه نمایید.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              height: 1.55,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...<Widget>[
                    TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        hintText: 'جستجوی نام یا شماره...',
                        filled: true,
                        fillColor: p.subtle,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: list.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: p.border),
                        itemBuilder: (_, int i) {
                          final item = list[i];
                          return InkWell(
                            onTap: () {
                              final sub = item.$3.length >= 10 ? item.$3.substring(1, 10) : item.$3;
                              setState(() {
                                _phoneSubCtrl.text = sub.length == 9
                                    ? '${sub.substring(0, 3)} ${sub.substring(3, 6)} ${sub.substring(6, 9)}'
                                    : sub;
                                _selectedContactName = item.$1;
                              });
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
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        item.$2,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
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
                                        fontWeight: FontWeight.w800,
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
                        fontWeight: FontWeight.w900,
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
                              fontWeight: FontWeight.w900,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'افغانی',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: p.pistachioInk,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'به حروف: ${AfghanDariFormatters.numberToDariWords(amount)} افغانی',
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
                const SizedBox(height: 14),
                _confirmRow(p, 'ذینفع / خدمت', recipientLineFa),
                const SizedBox(height: 8),
                _confirmRow(p, 'شماره / شناسه', recipientCodeLtr, ltr: true),
                const SizedBox(height: 8),
                _confirmRow(p, 'جزئیات', detailLineFa),
                const SizedBox(height: 10),
                Divider(height: 1, color: p.border),
                const SizedBox(height: 10),
                _confirmRow(p, 'حساب مبدأ', 'پی‌بانک · AF93 •••• 9040'),
                const SizedBox(height: 8),
                _confirmRow(p, 'کارمزد پی‌بانک', '۰ افغانی (رایگان)', green: true),
                const SizedBox(height: 18),
                PBankPrimaryPillButton(
                  height: 54,
                  usePistachio: true,
                  icon: Icons.verified_user_outlined,
                  label: 'تأیید و پرداخت امن ${AfghanDariFormatters.formatWebAfn(amount)} افغانی',
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onConfirmed();
                  },
                ),
                const SizedBox(height: 8),
                PBankPrimaryPillButton(
                  height: 46,
                  fontSize: 13,
                  usePistachio: false,
                  label: 'بازگشت و ویرایش',
                  onPressed: () => Navigator.of(ctx).pop(),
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
      style: TextStyle(
        fontFamily: ltr ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: green ? p.pistachioInk : p.textPrimary,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          k,
          style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13, color: p.textSecondary),
        ),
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
              constraints: BoxConstraints(maxHeight: MediaQuery.of(sCtx).size.height * 0.88),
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
                          fontWeight: FontWeight.w900,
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
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: tab == 0 ? p.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'تصویر برگه بل',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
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
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: tab == 1 ? p.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'جدول ارقام و پلکان',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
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
                      child: tab == 0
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
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: p.subtle,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(
                                    children: <Widget>[
                                      _confirmRow(p, 'نمبر بل:', bill.billNo),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'اسم مشترک:',
                                        '${bill.customerNameDari} فرزند ${bill.fatherNameDari}',
                                      ),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'نمبر اشتراک و میتر:',
                                        '${bill.subscriptionNo} / ${bill.meterNo}',
                                        ltr: true,
                                      ),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'سکونت و جنکشن:',
                                        '${bill.addressDari} (${bill.junctionDari})',
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                PBankSurfaceCard(
                                  borderRadius: 16,
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    children: <Widget>[
                                      Text(
                                        'گذشته: ${AfghanDariFormatters.toDariDigits(bill.previousKwh.toString())}  |  حالیه: ${AfghanDariFormatters.toDariDigits(bill.currentKwh.toString())}  |  ${AfghanDariFormatters.toDariDigits(bill.consumedKwh.toString())} کیلووات',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const Divider(height: 18),
                                      _confirmRow(
                                        p,
                                        '۰ - ۱۰۰ کیلووات ساعت (فی ۲.۵۰)',
                                        '۲۵۰ افغانی',
                                      ),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        '۱۰۱ - ۲۰۰ کیلووات ساعت (فی ۳.۷۵)',
                                        '۳۷۵ افغانی',
                                      ),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        '۲۰۱ - ۳۵۰ کیلووات ساعت (فی ۶.۲۵)',
                                        '${AfghanDariFormatters.formatWebAfn((bill.payableAfn - 625 - bill.miscAfn).clamp(0, 99999))} افغانی',
                                      ),
                                      const SizedBox(height: 6),
                                      _confirmRow(
                                        p,
                                        'کمیشن بانکی و قرطاسیه',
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
                    height: 50,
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
    final qrDigitsCtrl = TextEditingController();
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
                        'اسکن کد کیوآر بل برشنا',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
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
                  const SizedBox(height: 16),
                  Container(
                    width: 184,
                    height: 184,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0D0C),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFA8E66B), width: 2),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.qr_code_scanner_rounded, size: 72, color: Color(0xFFA8E66B)),
                        SizedBox(height: 8),
                        Text(
                          'کد کیوآر پایین برگه بل را در کادر بگیرید',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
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
                      decoration: InputDecoration(
                        hintText: 'نمبر اشتراک روی بارکد (مثلاً: 136478)',
                        filled: true,
                        fillColor: p.subtle,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: PBankPrimaryPillButton(
                      height: 50,
                      usePistachio: true,
                      label: 'ثبت و استعلام بل برشنا',
                      onPressed: () {
                        final clean = AfghanDariFormatters.toEnglishDigits(qrDigitsCtrl.text)
                            .replaceAll(RegExp(r'\D'), '');
                        if (clean.length >= 5) {
                          widget.onAddMeter(nicknameDari: '', meterDigits: clean);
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
          onBackToServices: () => _setView(_ServiceViewId.grid),
        ),
    };
  }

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
              padding: const EdgeInsets.all(24),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(color: p.pistachioSoft, shape: BoxShape.circle),
                    child: Icon(Icons.check_rounded, size: 30, color: p.pistachioInk),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    rec.isBreshna ? 'بل برق برشنا تسویه شد' : 'کریدت موبایل ارسال شد',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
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
                    padding: const EdgeInsets.all(16),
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
                            fontWeight: FontWeight.w900,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'تسویه فوری · کارمزد پی‌بانک: ۰ افغانی',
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
                          label: _copiedRef ? 'کپی شد' : 'کپی کد پیگیری',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: rec.refCode));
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

  /// VIEW 1: Main Services Hub (`ServicesTab.tsx` `activeView === 'grid'`)
  Widget _buildGridHub(PBankPalette p) {
    final unpaidCount =
        widget.breshnaMeters.where((BreshnaMeterEntity m) => !m.isPaid).length;

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: <Widget>[
            // 1. Page Title Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                'پرداخت و خدمات',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: p.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Top Showcase Banner (`ابزارهای کاربردی پیشگام` · `۱۲ ابزار`)
            PBankSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(14),
              onTap: () => _setView(_ServiceViewId.allTools),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(Icons.auto_awesome_outlined, size: 22, color: p.pistachioInk),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'ابزارهای کاربردی پیشگام',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'اسعار، مالیات، هوا، تقویم و ۸ ابزار دیگر',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '۱۲ ابزار',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: p.pistachioInk,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.chevron_right_rounded, size: 18, color: p.textTertiary),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. Photographic Card 1: کریدیت موبایل
            PBankSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(14),
              onTap: () => _setView(_ServiceViewId.mobileCredit),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 72,
                    height: 58,
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      'assets/images/real-credit-cards-hero.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'کریدیت موبایل',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'روشن · اتصالات · بیسیم · اتوما · سلام',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                  Icon(Icons.chevron_right_rounded, size: 20, color: p.textTertiary),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 4. Photographic Card 2: صرفیه برق برشنا
            PBankSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(14),
              onTap: () => _setView(_ServiceViewId.electricityBill),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 72,
                    height: 58,
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      'assets/images/breshna_electricity_hero_1795288284971.jpg',
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'صرفیه برق برشنا',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          unpaidCount > 0
                              ? '${AfghanDariFormatters.toDariDigits(unpaidCount.toString())} بل جدید · اسکن کیوآر و پرداخت'
                              : 'اسکن کیوآر و دریافت خودکار بل ماهانه',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                  Icon(Icons.chevron_right_rounded, size: 20, color: p.textTertiary),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// VIEW 3A: Mobile Credit Sub-View (`خرید کریدیت موبایل`)
  Widget _buildMobileCreditSubView(PBankPalette p) {
    final op = _detectOperator(_phoneSubCtrl.text);
    final creditAmt = _creditAmount;

    const faqs = <(String, String)>[
      (
        'چگونه کریدت موبایل به شماره دلخواه ارسال می‌شود؟',
        'شماره موبایل را وارد کنید یا از دکمه «مخاطبین» انتخاب نمایید. پی‌بانک شرکت مخابراتی (روشن، اتصالات، افغان بیسیم، اتوما یا سلام) را به‌صورت خودکار تشخیص داده و کریدت را بلافاصله به سیم‌کارت ارسال می‌کند.'
      ),
      (
        'چرا هنگام خرید ۱۰۰ افغانی کریدت، ۹۰ افغانی به سیم‌کارت می‌رسد؟',
        'طبق مقررات رسمی ۱۰٪ محصول خدمات مخابراتی در افغانستان، شبکه‌های مخابراتی ۱۰٪ مالیات دولتی را روی سیم‌کارت کسر می‌کنند و پی‌بانک هیچ کارمزد اضافی دریافت نمی‌کند.'
      ),
      (
        'آیا خرید کریدت در پی‌بانک کارمزد اضافی دارد؟',
        'خیر؛ کریدت به نرخ رسمی و با کارمزد صفر (بدون اضافه‌ستانی دکان‌ها) ارسال می‌شود.'
      ),
    ];

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 36),
          children: <Widget>[
            // Full-Bleed 210px Hero Banner
            SizedBox(
              height: 210,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Image.asset(
                    'assets/images/real-credit-cards-hero.png',
                    fit: BoxFit.cover,
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: <Color>[p.canvas, p.canvas.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: PBankCircleIconButton(
                      backgroundColor: p.surface.withValues(alpha: 0.90),
                      onTap: () => _setView(_ServiceViewId.grid),
                      child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'خرید کریدیت موبایل',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ارسال مستقیم به تمام شبکه‌های مخابراتی افغانستان بدون کارمزد',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Surface 1: Phone Input Card
                  PBankSurfaceCard(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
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
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: op.dotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    op.nameFa,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                                if (_selectedContactName.isNotEmpty) ...<Widget>[
                                  Text(
                                    ' · $_selectedContactName',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            GestureDetector(
                              onTap: _openContactsPicker,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(Icons.people_outline_rounded, size: 15, color: p.pistachioInk),
                                  const SizedBox(width: 4),
                                  Text(
                                    'انتخاب از مخاطبین',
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
                        ),
                        const SizedBox(height: 10),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Container(
                            height: 56,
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
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w900,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 24,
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
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.0,
                                      color: p.textPrimary,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: '799 123 456',
                                      border: InputBorder.none,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: InkWell(
                                    onTap: () async {
                                      final data = await Clipboard.getData('text/plain');
                                      if (data?.text != null && data!.text!.trim().isNotEmpty) {
                                        setState(() => _phoneSubCtrl.text = data.text!.trim());
                                      }
                                    },
                                    child: Container(
                                      height: 34,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: p.surface,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: p.border),
                                      ),
                                      child: Text(
                                        'چسباندن',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: p.pistachioInk,
                                        ),
                                      ),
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
                  const SizedBox(height: 14),

                  // Surface 2: Credit Amount Card
                  PBankSurfaceCard(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              'مبلغ کریدیت',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              'موجودی: ${AfghanDariFormatters.formatWebAfn(widget.walletBalanceAfn)} افغانی',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            Text(
                              'افغانی',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: p.textSecondary,
                              ),
                            ),
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: TextField(
                                  controller: _creditAmtCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() => _creditError = null),
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 32,
                                    fontWeight: FontWeight.w900,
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
                            for (final amt in const <int>[50, 100, 250, 500]) ...<Widget>[
                              if (amt != 50) const SizedBox(width: 8),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _creditAmtCtrl.text = amt.toString();
                                    _creditError = null;
                                  }),
                                  child: Container(
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: creditAmt == amt ? p.textPrimary : p.subtle,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      AfghanDariFormatters.toDariDigits(amt.toString()),
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: creditAmt == amt ? p.canvas : p.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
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
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.danger,
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),
                  PBankPrimaryPillButton(
                    height: 54,
                    usePistachio: true,
                    label:
                        'ارسال کریدیت · ${AfghanDariFormatters.formatWebAfn(creditAmt)} افغانی',
                    onPressed: creditAmt < 20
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
                            if (creditAmt > widget.walletBalanceAfn) {
                              final diff = creditAmt - widget.walletBalanceAfn;
                              setState(
                                () => _creditError =
                                    'موجودی کافی نیست. کسری: ${AfghanDariFormatters.formatWebAfn(diff)} افغانی.',
                              );
                              return;
                            }
                            final opLabel = op.nameFa.isEmpty ? 'روشن' : op.nameFa;
                            final formatted =
                                '${phone10.substring(0, 4)} ${phone10.substring(4, 7)} ${phone10.substring(7, 10)}';
                            _openConfirmPaymentSheet(
                              amount: creditAmt,
                              recipientLineFa: 'کریدت موبایل $opLabel',
                              recipientCodeLtr: formatted,
                              detailLineFa: 'شارژ مستقیم آنی سیم‌کارت',
                              onConfirmed: () {
                                final ok = widget.onExecuteTopUp(
                                  phone: phone10,
                                  carrierNameDari: opLabel,
                                  amountAfn: creditAmt,
                                );
                                if (ok) {
                                  setState(() {
                                    _copiedRef = false;
                                    _doneReceipt = (
                                      isBreshna: false,
                                      amountAfn: creditAmt,
                                      subtitleFa:
                                          '$opLabel · ${AfghanDariFormatters.toDariDigits(formatted)}',
                                      refCode:
                                          'PB-${(DateTime.now().millisecondsSinceEpoch % 900000) + 100000}',
                                      extraLineFa: 'شارژ مستقیم سیم‌کارت $opLabel',
                                      dabsBillNo: null,
                                    );
                                  });
                                }
                              },
                            );
                          },
                  ),
                  const SizedBox(height: 16),

                  // FAQ Accordion Card
                  _buildFaqAccordion(
                    p: p,
                    items: faqs,
                    openIdx: _openCreditFaqIdx,
                    onToggle: (int i) => setState(
                      () => _openCreditFaqIdx = _openCreditFaqIdx == i ? null : i,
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

  /// VIEW 3B: Breshna Electricity Bill Sub-View (`پرداخت بل برق برشنا`)
  Widget _buildElectricitySubView(PBankPalette p) {
    final hasSavedMeters = widget.breshnaMeters.isNotEmpty;
    final effectiveMode = hasSavedMeters ? _breshnaMode : 'new';
    final selectedBill = hasSavedMeters
        ? (widget.breshnaMeters
                .where((BreshnaMeterEntity m) => m.id == _selectedMeterId)
                .firstOrNull ??
            widget.breshnaMeters.first)
        : null;

    const faqs = <(String, String)>[
      (
        'چگونه بدون تایپ کردن شماره، بل برق برشنا را پرداخت کنم؟',
        'روی دکمه «اسکن کیوآر» بزنید و کمره را مقابل کد کیوآر پایین برگه بل کاغذی برشنا بگیرید تا شماره بل، مشخصات مشترک و مبلغ قابل تادیه خودکار وارد شود.'
      ),
      (
        'دریافت خودکار بل برق ماهانه در اپ چگونه کار می‌کند؟',
        'با یک‌بار ثبت یا اسکن میتر و روشن بودن «دریافت خودکار ماهانه»، در هر دوره میترخوانی جدید برگه بل برق مستقیماً داخل پی‌بانک دریافت و قابل مشاهده می‌شود.'
      ),
      (
        'کدام شماره روی برگه بل کاغذی برای استعلام کافی است؟',
        'می‌توانید «نمبر بل»، «نمبر اشتراک» (مانند ۱۳۶۴۷۸) یا «نمبر میتر» (مانند ۱۶۷۴۲۹۶۷) را وارد نمایید.'
      ),
    ];

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 36),
          children: <Widget>[
            // Full-Bleed 204px Tappable Hero Banner
            GestureDetector(
              onTap: selectedBill == null ? null : () => _openFullBillModal(selectedBill, initialTab: 0),
              child: SizedBox(
                height: 204,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Image.asset(
                      'assets/images/breshna_electricity_hero_1795288284971.jpg',
                      fit: BoxFit.cover,
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: 64,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: <Color>[p.canvas, p.canvas.withValues(alpha: 0)],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 16,
                      right: 16,
                      child: PBankCircleIconButton(
                        backgroundColor: p.surface.withValues(alpha: 0.90),
                        onTap: () => _setView(_ServiceViewId.grid),
                        child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Header Strip
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'پرداخت بل برق برشنا',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              'د افغانستان برشنا شرکت · تسویه فوری بدون کارمزد',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            'موجودی حساب',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: p.textSecondary,
                            ),
                          ),
                          Text(
                            '${AfghanDariFormatters.formatWebAfn(widget.walletBalanceAfn)} ؋',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Saved Meters Strip
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'میترهای ثبت‌شده شما',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      Text(
                        '${AfghanDariFormatters.toDariDigits(widget.breshnaMeters.length.toString())} اشتراک فعال',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
                                  width: 152,
                                  margin: const EdgeInsets.only(left: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: selected ? p.textPrimary : p.surface,
                                    borderRadius: BorderRadius.circular(20),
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
                                                fontWeight: FontWeight.w900,
                                                color: selected ? p.canvas : p.textPrimary,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: meter.isPaid
                                                  ? const Color(0xFFA3E063)
                                                  : const Color(0xFFD97706),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        meter.isPaid
                                            ? 'تسویه شده ✓'
                                            : '${AfghanDariFormatters.formatWebAfn(meter.payableAfn)} افغانی',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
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
                        // "+ بل جدید" Card
                        GestureDetector(
                          onTap: () => setState(() => _breshnaMode = 'new'),
                          child: Container(
                            width: 152,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: effectiveMode == 'new' ? p.pistachioFill : p.surface,
                              borderRadius: BorderRadius.circular(20),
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
                                    Text(
                                      'بل جدید',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: effectiveMode == 'new'
                                            ? p.pistachioOnFill
                                            : p.pistachioInk,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'اسکن کیوآر یا شماره',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: (effectiveMode == 'new'
                                            ? p.pistachioOnFill
                                            : p.pistachioInk)
                                        .withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Workspace Mode A: Selected Digital Bill Pass
                  if (effectiveMode == 'saved' && selectedBill != null) ...<Widget>[
                    PBankSurfaceCard(
                      borderRadius: 26,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '${selectedBill.customerNameDari} فرزند ${selectedBill.fatherNameDari}',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w900,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        selectedBill.addressDari,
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
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: p.subtle,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    selectedBill.cycleDari,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: p.subtle,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              children: <Widget>[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Text(
                                      'مبلغ قابل تادیه',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: <Widget>[
                                        Text(
                                          AfghanDariFormatters.formatWebAfn(
                                            selectedBill.payableAfn,
                                          ),
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 30,
                                            fontWeight: FontWeight.w900,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'افغانی',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: p.pistachioInk,
                                          ),
                                        ),
                                      ],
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
                                              fontSize: 11,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            '${AfghanDariFormatters.toDariDigits(selectedBill.consumedKwh.toString())} کیلووات',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w900,
                                              color: p.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(width: 1, height: 28, color: p.border),
                                    Expanded(
                                      child: Column(
                                        children: <Widget>[
                                          Text(
                                            'مهلت پرداخت',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 11,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            selectedBill.dueDateDari,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w900,
                                              color: p.warning,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(width: 1, height: 28, color: p.border),
                                    Expanded(
                                      child: Column(
                                        children: <Widget>[
                                          Text(
                                            'نمبر اشتراک',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 11,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                          Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Text(
                                              AfghanDariFormatters.groupDigitsLtr(
                                                selectedBill.subscriptionNo,
                                                groupSize: 3,
                                              ),
                                              style: TextStyle(
                                                fontFamily: 'JetBrainsMono',
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w900,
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
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => _openFullBillModal(selectedBill, initialTab: 0),
                                    child: Container(
                                      height: 44,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: p.pistachioSoft,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            Icons.visibility_outlined,
                                            size: 16,
                                            color: p.pistachioInk,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'تصویر واقعی بل',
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
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => _openFullBillModal(selectedBill, initialTab: 1),
                                    child: Container(
                                      height: 44,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: p.subtle,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            Icons.description_outlined,
                                            size: 16,
                                            color: p.textSecondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'ریز درجات و پلکان',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: p.textPrimary,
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
                          Divider(height: 1, color: p.border),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.notifications_active_outlined,
                                      size: 16,
                                      color: p.pistachioInk,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'دریافت خودکار بل ماهانه در اپ',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                Switch(
                                  value: selectedBill.autoMonthlyFetch,
                                  activeThumbColor: Colors.white,
                                  activeTrackColor: p.pistachioInk,
                                  onChanged: (_) =>
                                      widget.onToggleBreshnaAutoMonthly?.call(selectedBill.id),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (selectedBill.isPaid)
                      Container(
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.pistachioSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(Icons.check_rounded, size: 18, color: p.pistachioInk),
                            const SizedBox(width: 6),
                            Text(
                              'این دوره تسویه شده است',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: p.pistachioInk,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      PBankPrimaryPillButton(
                        height: 54,
                        usePistachio: true,
                        label:
                            'پرداخت بل برق · ${AfghanDariFormatters.formatWebAfn(selectedBill.payableAfn)} افغانی',
                        onPressed: () {
                          _openConfirmPaymentSheet(
                            amount: selectedBill.payableAfn,
                            recipientLineFa: 'د افغانستان برشنا شرکت (${selectedBill.nicknameDari})',
                            recipientCodeLtr: selectedBill.subscriptionNo,
                            detailLineFa:
                                '${selectedBill.customerNameDari} فرزند ${selectedBill.fatherNameDari} · میتر ${selectedBill.meterNo}',
                            onConfirmed: () {
                              final ok = widget.onExecuteBreshnaPayment(selectedBill);
                              if (ok) {
                                setState(() {
                                  _copiedRef = false;
                                  _doneReceipt = (
                                    isBreshna: true,
                                    amountAfn: selectedBill.payableAfn,
                                    subtitleFa:
                                        '${selectedBill.customerNameDari} فرزند ${selectedBill.fatherNameDari} · میتر ${AfghanDariFormatters.toDariDigits(selectedBill.meterNo)}',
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
                  ] else ...<Widget>[
                    // Workspace Mode B: New Bill Inquiry & QR Scan
                    PBankSurfaceCard(
                      borderRadius: 26,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _openBreshnaQrModal,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: p.pistachioSoft,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: p.pistachioInk.withValues(alpha: 0.2)),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: p.pistachioFill,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      Icons.qr_code_scanner_rounded,
                                      size: 22,
                                      color: p.pistachioOnFill,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'اسکن کد کیوآر بل کاغذی',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          'خواندن خودکار شماره و مبلغ از روی برگه بل',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 12,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: p.pistachioInk,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Expanded(child: Divider(color: p.border)),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  'یا ورود دستی شماره',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider(color: p.border)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'نمبر اشتراک، میتر یا نمبر بل',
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
                              decoration: InputDecoration(
                                hintText: '136478',
                                filled: true,
                                fillColor: p.subtle,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                              ),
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
                          const SizedBox(height: 12),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            icon: Icons.search_rounded,
                            label: 'استعلام و افزودن به میترها',
                            onPressed: () {
                              final clean = AfghanDariFormatters.toEnglishDigits(
                                _meterLookupCtrl.text,
                              ).replaceAll(RegExp(r'\D'), '');
                              if (clean.length < 5) {
                                setState(
                                  () => _breshnaError =
                                      'شماره بل، نمبر اشتراک (مانند ۱۳۶۴۷۸) یا میتر را وارد کنید.',
                                );
                                return;
                              }
                              widget.onAddMeter(nicknameDari: '', meterDigits: clean);
                              setState(() {
                                _breshnaError = null;
                                _meterLookupCtrl.clear();
                                _breshnaMode = 'saved';
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
                  _buildFaqAccordion(
                    p: p,
                    items: faqs,
                    openIdx: _openBreshnaFaqIdx,
                    onToggle: (int i) => setState(
                      () => _openBreshnaFaqIdx = _openBreshnaFaqIdx == i ? null : i,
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

  Widget _buildFaqAccordion({
    required PBankPalette p,
    required List<(String, String)> items,
    required int? openIdx,
    required ValueChanged<int> onToggle,
  }) {
    return PBankSurfaceCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.help_outline_rounded, size: 16, color: p.pistachioInk),
              const SizedBox(width: 6),
              Text(
                'آموزش و سوالات متداول',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: p.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < items.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, color: p.border),
            InkWell(
              onTap: () => onToggle(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            items[i].$1,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Icon(
                          openIdx == i
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: openIdx == i ? p.pistachioInk : p.textSecondary,
                        ),
                      ],
                    ),
                    if (openIdx == i) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        items[i].$2,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          height: 1.6,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
