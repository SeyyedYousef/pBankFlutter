import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/white_card_validator.dart';

/// Luxury Physical PBank Card Studio (`کارت فیزیکی پی‌بانک · شبکه ملی AfPay`).
class WhiteCardScreen extends StatefulWidget {
  const WhiteCardScreen({
    super.key,
    required this.cardholderNameDari,
    this.username = 'pioneer_af',
    this.iban = 'AF93 0012 0000 4821 9040',
    this.embedded = false,
    this.monthlySpentAfn = 0,
    this.initialIsLinked = false,
    this.initialColor = 'pistachio',
    this.initialSerial = '',
    this.initialPan = '',
    this.initialFrozen = false,
    this.initialAtmEnabled = true,
    this.initialPosEnabled = true,
    this.initialOnlineLimitK = 100,
    this.onCardStateChanged,
  });

  final String cardholderNameDari;
  final String username;
  final String iban;
  final bool embedded;
  final int monthlySpentAfn;
  final bool initialIsLinked;
  final String initialColor;
  final String initialSerial;
  final String initialPan;
  final bool initialFrozen;
  final bool initialAtmEnabled;
  final bool initialPosEnabled;
  final int initialOnlineLimitK;
  final void Function({
    bool? isCardLinked,
    String? cardColor,
    String? cardSerial,
    String? cardNumber,
    bool? cardFrozen,
    bool? cardAtmEnabled,
    bool? cardPosNfcEnabled,
    int? cardOnlineLimitK,
  })? onCardStateChanged;

  @override
  State<WhiteCardScreen> createState() => _WhiteCardScreenState();
}

class _WhiteCardScreenState extends State<WhiteCardScreen> {
  final WhiteCardValidator _validator = const WhiteCardValidator();

  late bool _isCardLinked = widget.initialIsLinked;
  bool _isCardFlipped = false;
  bool _showSensitiveInfo = false;
  late bool _cardFrozen = widget.initialFrozen;
  String _activeSubTab = 'controls'; // 'controls' | 'limits'

  late String _cardColor = widget.initialColor.isEmpty ? 'pistachio' : widget.initialColor;
  late String _cardSerial = widget.initialSerial.isEmpty ? 'PB-PST-9040' : widget.initialSerial;
  late String _cardNumber =
      widget.initialPan.isEmpty ? '9704100000000008' : widget.initialPan;
  final String _cardExpiry = '09/30';

  late bool _atmEnabled = widget.initialAtmEnabled;
  late bool _posNfcEnabled = widget.initialPosEnabled;
  late int _onlineDailyStepK = widget.initialOnlineLimitK;
  bool _copiedPan = false;

  Timer? _otpTimer;
  String? _dynamicOtp;
  int _otpSeconds = 0;

  static const List<(String id, String nameFa, Color swatch, String serial, String pan)>
      _colorFinishes = <(String, String, Color, String, String)>[
    ('pistachio', 'پسته‌ای پیشگام', Color(0xFFA3E063), 'PB-PST-9040', '9704100000000008'),
    ('lapis', 'لاجوردی بدخشان', Color(0xFF2563EB), 'PB-BLU-4812', '9704200000000006'),
    ('obsidian', 'مشکی ابسیدین', Color(0xFF171C19), 'PB-BLK-7731', '9704300000000004'),
    ('white', 'سفید صدفی', Color(0xFFF5F7F4), 'PB-WHT-6105', '9704400000000002'),
  ];

  @override
  void dispose() {
    _otpTimer?.cancel();
    super.dispose();
  }

  void _syncParent() {
    widget.onCardStateChanged?.call(
      isCardLinked: _isCardLinked,
      cardColor: _cardColor,
      cardSerial: _cardSerial,
      cardNumber: _cardNumber,
      cardFrozen: _cardFrozen,
      cardAtmEnabled: _atmEnabled,
      cardPosNfcEnabled: _posNfcEnabled,
      cardOnlineLimitK: _onlineDailyStepK,
    );
  }

  ({
    String nameFa,
    List<Color> frontGrad,
    Color textPrimary,
    Color textSecondary,
    Color dotColor,
    Color guillocheColor,
    Color borderColor,
  }) _resolveTheme() {
    return switch (_cardColor) {
      'lapis' => (
          nameFa: 'لاجوردی بدخشان',
          frontGrad: const <Color>[Color(0xFF2563EB), Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
          textPrimary: Colors.white,
          textSecondary: const Color(0xFFDBEAFE),
          dotColor: const Color(0xFFA8E66B),
          guillocheColor: const Color(0x28FFFFFF),
          borderColor: const Color(0x4D93C5FD),
        ),
      'obsidian' => (
          nameFa: 'مشکی ابسیدین',
          frontGrad: const <Color>[Color(0xFF232925), Color(0xFF151917), Color(0xFF0B0E0C)],
          textPrimary: const Color(0xFFF3F5F2),
          textSecondary: const Color(0xFFA8E66B),
          dotColor: const Color(0xFFA8E66B),
          guillocheColor: const Color(0x22A8E66B),
          borderColor: const Color(0x45A8E66B),
        ),
      'white' => (
          nameFa: 'سفید صدفی',
          frontGrad: const <Color>[Color(0xFFFFFFFF), Color(0xFFF8FAF7), Color(0xFFECEFE9)],
          textPrimary: const Color(0xFF111512),
          textSecondary: const Color(0xFF505A53),
          dotColor: const Color(0xFF215928),
          guillocheColor: const Color(0x1C215928),
          borderColor: const Color(0xFFD2D8D0),
        ),
      _ => (
          nameFa: 'پسته‌ای پیشگام',
          frontGrad: const <Color>[Color(0xFFB3EE7A), Color(0xFF9BE15D), Color(0xFF7ECB3C)],
          textPrimary: const Color(0xFF0B1D0E),
          textSecondary: const Color(0xFF1B3B20),
          dotColor: const Color(0xFF0B1D0E),
          guillocheColor: const Color(0x220B1D0E),
          borderColor: const Color(0x660B1D0E),
        ),
    };
  }

  void _selectColorPreview(String colorId) {
    final match = _colorFinishes.firstWhere(
      ((String, String, Color, String, String) f) => f.$1 == colorId,
      orElse: () => _colorFinishes.first,
    );
    setState(() {
      _cardColor = match.$1;
      if (!_isCardLinked) {
        _cardSerial = match.$4;
        _cardNumber = match.$5;
      }
    });
    _syncParent();
  }

  void _triggerPurchaseCode() {
    if (_cardFrozen) return;
    final code = ((DateTime.now().millisecondsSinceEpoch % 900000) + 100000).toString();
    Clipboard.setData(ClipboardData(text: code));
    _otpTimer?.cancel();
    setState(() {
      _dynamicOtp = code;
      _otpSeconds = 60;
    });
    _otpTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted || _otpSeconds <= 1) {
        t.cancel();
        if (mounted) setState(() => _dynamicOtp = null);
      } else {
        setState(() => _otpSeconds -= 1);
      }
    });
  }

  void _openQrPairingWizard({bool pinOnly = false}) {
    final activeFinish = _colorFinishes.firstWhere(
      ((String, String, Color, String, String) f) => f.$1 == _cardColor,
      orElse: () => _colorFinishes.first,
    );
    String wizardStep = pinOnly ? 'pin' : 'scan'; // 'scan' | 'confirm' | 'pin' | 'done'
    String scannedSerial = _isCardLinked ? _cardSerial : activeFinish.$4;
    String scannedColor = _cardColor;
    String scannedPan = _isCardLinked ? _cardNumber : activeFinish.$5;
    final serialCtrl = TextEditingController(text: scannedSerial);
    String pin = '';
    String? pinErr;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return StatefulBuilder(
          builder: (BuildContext sCtx, StateSetter setModalState) {
            void pickFinish((String, String, Color, String, String) f) {
              setModalState(() {
                scannedColor = f.$1;
                scannedSerial = f.$4;
                scannedPan = f.$5;
                serialCtrl.text = f.$4;
              });
            }

            final colorName = switch (scannedColor) {
              'lapis' => 'لاجوردی بدخشان',
              'obsidian' => 'مشکی ابسیدین',
              'white' => 'سفید صدفی',
              _ => 'پسته‌ای پیشگام',
            };

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(sCtx).viewInsets.bottom),
              child: Container(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(sCtx).size.height * 0.90),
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
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              pinOnly
                                  ? 'تغییر رمز ۴ رقمی کارت'
                                  : 'فعال‌سازی کارت فیزیکی پی‌بانک',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 16,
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
                        const SizedBox(height: 16),
                        if (wizardStep == 'scan') ...<Widget>[
                          Center(
                            child: Container(
                              width: 176,
                              height: 176,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0B0D0C),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: const Color(0xFFA8E66B), width: 2),
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Icon(
                                    Icons.qr_code_scanner_rounded,
                                    size: 64,
                                    color: Color(0xFFA8E66B),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'اسکن کد QR پشت کارت فیزیکی',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'رنگ و سریال کارت خود را انتخاب یا وارد نمایید:',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: _colorFinishes.map(((String, String, Color, String, String) f) {
                              final active = scannedColor == f.$1;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => pickFinish(f),
                                  child: Container(
                                    height: 40,
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    decoration: BoxDecoration(
                                      color: active ? p.pistachioSoft : p.subtle,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: active ? p.pistachioInk : p.border,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: <Widget>[
                                        Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: f.$3,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: p.border),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            f.$2.split(' ').first,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: active ? p.pistachioInk : p.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: TextField(
                              controller: serialCtrl,
                              onChanged: (String v) {
                                final up = v.trim().toUpperCase();
                                setModalState(() {
                                  scannedSerial = up.isEmpty ? 'PB-PST-9040' : up;
                                  if (up.contains('BLU')) {
                                    scannedColor = 'lapis';
                                    scannedPan = '9704200000000006';
                                  } else if (up.contains('BLK')) {
                                    scannedColor = 'obsidian';
                                    scannedPan = '9704300000000004';
                                  } else if (up.contains('WHT')) {
                                    scannedColor = 'white';
                                    scannedPan = '9704400000000002';
                                  } else {
                                    scannedColor = 'pistachio';
                                    scannedPan = '9704100000000008';
                                  }
                                });
                              },
                              style: TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'PB-PST-9040',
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
                          const SizedBox(height: 14),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            label: 'ادامه و بررسی مشخصات کارت',
                            onPressed: () => setModalState(() => wizardStep = 'confirm'),
                          ),
                        ] else if (wizardStep == 'confirm') ...<Widget>[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: p.subtle,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              children: <Widget>[
                                _infoRow(p, 'سریال کارت', scannedSerial, ltr: true),
                                const SizedBox(height: 10),
                                _infoRow(p, 'رنگ کارت فیزیکی', colorName),
                                const SizedBox(height: 10),
                                _infoRow(
                                  p,
                                  'شماره ۱۶ رقمی AfPay',
                                  AfghanDariFormatters.groupDigitsLtr(scannedPan),
                                  ltr: true,
                                ),
                                const SizedBox(height: 10),
                                _infoRow(p, 'حساب متصل', '@${widget.username}', ltr: true),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            label: 'تأیید و تعیین رمز ۴ رقمی کارت',
                            onPressed: () => setModalState(() => wizardStep = 'pin'),
                          ),
                        ] else if (wizardStep == 'pin') ...<Widget>[
                          Text(
                            'رمز ۴ رقمی خودپرداز (ATM) و کارت‌خوان (POS) را انتخاب کنید',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List<Widget>.generate(4, (int i) {
                                final has = pin.length > i;
                                return Container(
                                  width: 48,
                                  height: 50,
                                  margin: const EdgeInsets.symmetric(horizontal: 6),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.subtle,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: has ? p.pistachioInk : p.border,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Text(
                                    has ? '●' : '',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: p.pistachioInk,
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                          if (pinErr != null) ...<Widget>[
                            const SizedBox(height: 8),
                            Text(
                              pinErr!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.danger,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          PBankNumericKeypad(
                            onDigit: (String d) {
                              if (pin.length < 4) {
                                setModalState(() {
                                  pin = '$pin$d';
                                  pinErr = null;
                                });
                              }
                            },
                            onBackspace: () {
                              if (pin.isNotEmpty) {
                                setModalState(() => pin = pin.substring(0, pin.length - 1));
                              }
                            },
                            leftActionLabel: 'پاک',
                            onLeftAction: () => setModalState(() => pin = ''),
                            frameless: true,
                          ),
                          const SizedBox(height: 10),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            label: pinOnly ? 'ثبت رمز جدید کارت' : 'نهایی‌سازی و فعال‌سازی کارت',
                            onPressed: pin.length < 4
                                ? null
                                : () {
                                    if (!_validator.isStrongPin(pin)) {
                                      setModalState(
                                        () => pinErr =
                                            'رمز تکراری یا متوالی (مانند ۱۱۱۱ یا ۱۲۳۴) مجاز نیست.',
                                      );
                                      return;
                                    }
                                    setState(() {
                                      _isCardLinked = true;
                                      _isCardFlipped = false;
                                      _cardColor = scannedColor;
                                      _cardSerial = scannedSerial;
                                      _cardNumber = scannedPan;
                                    });
                                    _syncParent();
                                    setModalState(() => wizardStep = 'done');
                                  },
                          ),
                        ] else ...<Widget>[
                          Center(
                            child: Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: p.pistachioSoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.check_rounded, size: 32, color: p.pistachioInk),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            pinOnly
                                ? 'رمز ۴ رقمی کارت با موفقیت به‌روزرسانی شد'
                                : 'کارت «$colorName» به حساب شما متصل شد',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            label: 'مشاهده کارت',
                            onPressed: () => Navigator.of(sCtx).pop(),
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

  void _openInfoSheet(String title, List<String> lines) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                for (final l in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '• $l',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        height: 1.55,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                PBankPrimaryPillButton(
                  height: 50,
                  usePistachio: true,
                  label: 'متوجه شدم',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _infoRow(PBankPalette p, String k, String v, {bool ltr = false}) {
    final val = Text(
      v,
      style: TextStyle(
        fontFamily: ltr ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: p.textPrimary,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(k, style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 12.5, color: p.textSecondary)),
        ltr ? Directionality(textDirection: TextDirection.ltr, child: val) : val,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final body = _buildBody(p);
    if (widget.embedded) {
      return body;
    }
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                PBankCircleIconButton(
                  size: 40,
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                ),
                Text(
                  'کارت پی‌بانک و سقف تراکنش',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 40),
              ],
            ),
            const SizedBox(height: 16),
            body,
          ],
        ),
      ),
    );
  }

  Widget _buildMetallicEmvChip() {
    return Container(
      width: 42,
      height: 50,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFFF6E7B8),
            Color(0xFFD7BC72),
            Color(0xFFB59449),
          ],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x886E5623)),
      ),
      child: CustomPaint(
        painter: _EmvChipContactPainter(),
      ),
    );
  }

  Widget _buildVerticalCardWidget(PBankPalette p) {
    final theme = _resolveTheme();
    final panRows = AfghanDariFormatters.formatVerticalFourByFourPan(
      _cardNumber,
      reveal: _showSensitiveInfo,
    );
    final cvvDigits = DynamicCvv2TotpGenerator.generateCurrent(cardSerial: _cardSerial).cvv3Digits;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: _isCardFlipped ? math.pi : 0.0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (BuildContext context, double angle, Widget? _) {
        final showingBack = angle > (math.pi / 2);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0011)
            ..rotateY(angle),
          child: Container(
            width: 228,
            height: 358,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: theme.frontGrad,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: theme.borderColor, width: 1.2),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x380B0D0C),
                  blurRadius: 28,
                  offset: Offset(0, 14),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Transform(
              alignment: Alignment.center,
              transform: showingBack ? (Matrix4.identity()..rotateY(math.pi)) : Matrix4.identity(),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  AfghanCardMicroGuilloche(lineColor: theme.guillocheColor),
                  if (!showingBack)
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                _buildMetallicEmvChip(),
                                Icon(
                                  Icons.contactless_outlined,
                                  size: 24,
                                  color: theme.textPrimary.withValues(alpha: 0.85),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'For Pioneers.',
                                  style: TextStyle(
                                    fontFamily: 'PlusJakartaSans',
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.2,
                                    color: theme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: Text(
                                    _isCardLinked
                                        ? widget.cardholderNameDari
                                        : 'کارت رسمی شبکه ملی AfPay',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: theme.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: <Widget>[
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Text(
                                          'PBank',
                                          style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                            color: theme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: theme.dotColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: theme.textPrimary.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'AfPay',
                                    style: TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      color: theme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    // BACK OF VERTICAL CARD (Magnetic Stripe + 4x4 Vertical PAN + Clean CVV2 + QR)
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        children: <Widget>[
                          const SizedBox(width: 14),
                          Container(width: 34, color: const Color(0xFF111512)),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 18, 14, 18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      Flexible(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Directionality(
                                              textDirection: TextDirection.rtl,
                                              child: Text(
                                                widget.cardholderNameDari,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Vazirmatn',
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: theme.textPrimary,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              _cardSerial,
                                              style: TextStyle(
                                                fontFamily: 'JetBrainsMono',
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: theme.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.qr_code_2_rounded,
                                          size: 32,
                                          color: Color(0xFF111512),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          for (final g in panRows)
                                            Text(
                                              g,
                                              style: TextStyle(
                                                fontFamily: 'JetBrainsMono',
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: 1.6,
                                                color: theme.textPrimary,
                                              ),
                                            ),
                                        ],
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: <Widget>[
                                          Text(
                                            'EXP $_cardExpiry',
                                            style: TextStyle(
                                              fontFamily: 'JetBrainsMono',
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: theme.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _showSensitiveInfo ? 'CVV2 $cvvDigits' : 'CVV2 •••',
                                            style: TextStyle(
                                              fontFamily: 'JetBrainsMono',
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: theme.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      Text(
                                        'PBank.',
                                        style: TextStyle(
                                          fontFamily: 'PlusJakartaSans',
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: theme.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'AfPay · AFN',
                                        style: TextStyle(
                                          fontFamily: 'PlusJakartaSans',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: theme.textPrimary,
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
                  if (_cardFrozen && _isCardLinked)
                    Container(
                      color: const Color(0xC80B140E),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(16),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(Icons.ac_unit_rounded, size: 32, color: Color(0xFFA8E66B)),
                          SizedBox(height: 8),
                          Text(
                            'کارت مسدود موقت است',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'برای فعال‌سازی مجدد روی «باز کردن قفل» بزنید',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11.5,
                              color: Color(0xFF9EA9A1),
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
      },
    );
  }

  Widget _buildColorSwatchBar(PBankPalette p) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: _colorFinishes.map(((String, String, Color, String, String) f) {
        final active = _cardColor == f.$1;
        return GestureDetector(
          onTap: () => _selectColorPreview(f.$1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 5),
            padding: EdgeInsets.symmetric(horizontal: active ? 12 : 8, vertical: 6),
            decoration: BoxDecoration(
              color: active ? p.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: active ? p.pistachioInk : p.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: f.$3,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.border),
                  ),
                ),
                if (active) ...<Widget>[
                  const SizedBox(width: 6),
                  Text(
                    f.$2,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
        ),
      ),
    );
  }

  Widget _buildBody(PBankPalette p) {
    final theme = _resolveTheme();
    final spent = widget.monthlySpentAfn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Live 4-Color Card Studio Selector
        _buildColorSwatchBar(p),
        const SizedBox(height: 14),

        // Interactive 3D Vertical Card Stage
        Center(
          child: GestureDetector(
            onTap: () {
              if (_isCardLinked) {
                setState(() => _isCardFlipped = !_isCardFlipped);
              } else {
                _openQrPairingWizard();
              }
            },
            child: _buildVerticalCardWidget(p),
          ),
        ),
        const SizedBox(height: 12),

        if (!_isCardLinked) ...<Widget>[
          Text(
            'رنگ دلخواه خود را انتخاب کنید یا کد QR پشت کارت فیزیکی پی‌بانک را اسکن نمایید تا بلافاصله فعال شود.',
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
            height: 52,
            fontSize: 14,
            usePistachio: true,
            icon: Icons.qr_code_scanner_rounded,
            label: 'فعال‌سازی کارت با کد QR',
            onPressed: _openQrPairingWizard,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: PBankPrimaryPillButton(
                  height: 46,
                  fontSize: 12.5,
                  usePistachio: false,
                  icon: Icons.local_shipping_outlined,
                  label: 'دریافت کارت فیزیکی',
                  onPressed: () => _openInfoSheet(
                    'دریافت کارت فیزیکی پی‌بانک',
                    const <String>[
                      'پاکت پلمپ‌شده کارت پی‌بانک در ۴ رنگ (پسته‌ای، لاجوردی، مشکی و سفید صدفی) در نمایندگی‌های مجاز و شعب همکار آماده تحویل فوری است.',
                      'به‌محض اسکن کد QR پشت کارت، کارت در کمتر از ۱۰ ثانیه به حساب افغانی شما متصل می‌شود.',
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PBankPrimaryPillButton(
                  height: 46,
                  fontSize: 12.5,
                  usePistachio: false,
                  icon: Icons.shield_outlined,
                  label: 'امنیت کارت سفید',
                  onPressed: () => _openInfoSheet(
                    'مزایای کارت بی‌نام و امن پی‌بانک',
                    const <String>[
                      'روی کارت فیزیکی هیچ اطلاعات حساسی چاپ نشده تا در صورت سرقت یا مفقودی، حساب شما ۱۰۰٪ امن بماند.',
                      'کارت به شبکه ملی AfPay و سوئیچ APS د افغانستان بانک متصل است و خرید فروشگاهی کارمزد صفر دارد.',
                    ],
                  ),
                ),
              ),
            ],
          ),
        ] else ...<Widget>[
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              children: <Widget>[
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => setState(() => _isCardFlipped = !_isCardFlipped),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.flip_camera_android_rounded, size: 15, color: p.pistachioInk),
                        const SizedBox(width: 5),
                        Text(
                          _isCardFlipped ? 'نمایش روی کارت' : 'چرخش به پشت کارت',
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
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _cardNumber));
                    setState(() => _copiedPan = true);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          _copiedPan ? Icons.check_rounded : Icons.copy_rounded,
                          size: 14,
                          color: p.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _copiedPan ? 'شماره کارت کپی شد' : 'کپی شماره ۱۶ رقمی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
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

          // 4 Circular Quick Actions
          Row(
            children: <Widget>[
              _quickCircleAction(
                p: p,
                icon: _showSensitiveInfo
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                label: _showSensitiveInfo ? 'پوشاندن ارقام' : 'مشاهده ارقام',
                onTap: () => setState(() {
                  _showSensitiveInfo = !_showSensitiveInfo;
                  if (_showSensitiveInfo) _isCardFlipped = true;
                }),
              ),
              _quickCircleAction(
                p: p,
                icon: Icons.verified_user_outlined,
                label: 'کد تأیید خرید',
                onTap: _triggerPurchaseCode,
              ),
              _quickCircleAction(
                p: p,
                icon: _cardFrozen ? Icons.lock_open_rounded : Icons.ac_unit_rounded,
                label: _cardFrozen ? 'باز کردن قفل' : 'مسدود موقت',
                dangerFill: _cardFrozen,
                onTap: () {
                  setState(() => _cardFrozen = !_cardFrozen);
                  _syncParent();
                },
              ),
              _quickCircleAction(
                p: p,
                icon: Icons.vpn_key_outlined,
                label: 'تغییر رمز',
                pistachioFill: true,
                onTap: () => _openQrPairingWizard(pinOnly: true),
              ),
            ],
          ),

          if (_dynamicOtp != null) ...<Widget>[
            const SizedBox(height: 12),
            PBankSurfaceCard(
              borderRadius: 18,
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'کد یک‌بارمصرف خرید اینترنتی (${AfghanDariFormatters.toDariDigits(_otpSeconds.toString())} ثانیه)',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _dynamicOtp!,
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            color: p.pistachioInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'کپی شد ✓',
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

        const SizedBox(height: 18),

        // 2-Tab Segmented Switcher (`تنظیمات کارت` | `سقف تراکنش‌ها`)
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
                  onTap: () => setState(() => _activeSubTab = 'controls'),
                  child: Container(
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _activeSubTab == 'controls' ? p.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'تنظیمات امنیتی کارت',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _activeSubTab == 'controls' ? p.textPrimary : p.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeSubTab = 'limits'),
                  child: Container(
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _activeSubTab == 'limits' ? p.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'سقف‌های مجاز حساب',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _activeSubTab == 'limits' ? p.textPrimary : p.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_activeSubTab == 'controls')
          PBankSurfaceCard(
            borderRadius: 24,
            child: Column(
              children: <Widget>[
                _menuRow(
                  p: p,
                  icon: Icons.qr_code_scanner_rounded,
                  title: _isCardLinked ? 'تعویض کارت فیزیکی با کد QR' : 'اتصال کارت فیزیکی با کد QR',
                  subtitle: _isCardLinked
                      ? 'کارت متصل: $_cardSerial (${theme.nameFa})'
                      : 'اتصال فوری کارت سفید به موجودی افغانی',
                  onTap: _openQrPairingWizard,
                ),
                Divider(height: 1, indent: 64, color: p.border),
                _menuRow(
                  p: p,
                  icon: Icons.vpn_key_outlined,
                  title: 'تنظیم یا تغییر رمز ۴ رقمی کارت',
                  subtitle: 'رمز خودپردازهای عضو شبکه ملی AfPay و پایانه‌های فروشگاهی',
                  onTap: () => _openQrPairingWizard(pinOnly: _isCardLinked),
                ),
                Divider(height: 1, indent: 64, color: p.border),
                SwitchListTile(
                  secondary: Icon(Icons.account_balance_outlined, color: p.pistachioInk),
                  title: Text(
                    'برداشت نقدی از خودپرداز (ATM)',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'فعال در تمام خودپردازهای متصل به سوئیچ ملی APS',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 11.5,
                      color: p.textSecondary,
                    ),
                  ),
                  value: _atmEnabled,
                  activeTrackColor: p.pistachioInk,
                  onChanged: (bool v) {
                    setState(() => _atmEnabled = v);
                    _syncParent();
                  },
                ),
                Divider(height: 1, indent: 64, color: p.border),
                SwitchListTile(
                  secondary: Icon(Icons.contactless_outlined, color: p.pistachioInk),
                  title: Text(
                    'خرید فروشگاهی (POS) و بی‌سیم (NFC)',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'پرداخت آنی بدون کارمزد در فروشگاه‌های سراسر افغانستان',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 11.5,
                      color: p.textSecondary,
                    ),
                  ),
                  value: _posNfcEnabled,
                  activeTrackColor: p.pistachioInk,
                  onChanged: (bool v) {
                    setState(() => _posNfcEnabled = v);
                    _syncParent();
                  },
                ),
              ],
            ),
          )
        else
          PBankSurfaceCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'سقف‌های رسمی تراکنش (د افغانستان بانک)',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'سطح ۲ · حساب تأییدشده با تذکره الکترونیکی',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.pistachioInk,
                  ),
                ),
                const SizedBox(height: 14),
                for (final lim in <(String, String, double)>[
                  (
                    'برداشت نقدی روزانه از خودپرداز (ATM)',
                    '۰ از ۵۰,۰۰۰ ؋',
                    0.0,
                  ),
                  (
                    'خرید روزانه فروشگاهی (POS)',
                    '${AfghanDariFormatters.formatWebAfn(spent.clamp(0, 150000))} از ۱۵۰,۰۰۰ ؋',
                    (spent / 150000.0).clamp(0.0, 1.0),
                  ),
                  (
                    'انتقال وجه روزانه',
                    '${AfghanDariFormatters.formatWebAfn(spent.clamp(0, 250000))} از ۲۵۰,۰۰۰ ؋',
                    (spent / 250000.0).clamp(0.0, 1.0),
                  ),
                  (
                    'سقف کل گردش ماهانه حساب',
                    '${AfghanDariFormatters.formatWebAfn(spent.clamp(0, 500000))} از ۵۰۰,۰۰۰ ؋',
                    (spent / 500000.0).clamp(0.0, 1.0),
                  ),
                ]) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                lim.$1,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                            Text(
                              lim.$2,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: lim.$3,
                            minHeight: 5,
                            backgroundColor: p.subtle,
                            valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'سقف مجاز خرید اینترنتی روزانه:',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    for (final step in const <int>[25, 50, 100, 150]) ...<Widget>[
                      if (step != 25) const SizedBox(width: 6),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _onlineDailyStepK = step);
                            _syncParent();
                          },
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _onlineDailyStepK == step ? p.pistachioFill : p.subtle,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${AfghanDariFormatters.toDariDigits(step.toString())} هزار',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: _onlineDailyStepK == step
                                    ? p.pistachioOnFill
                                    : p.textSecondary,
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
      ],
    );
  }

  Widget _quickCircleAction({
    required PBankPalette p,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool dangerFill = false,
    bool pistachioFill = false,
  }) {
    final bg = dangerFill
        ? const Color(0xFFEF4444)
        : pistachioFill
            ? p.pistachioFill
            : p.surface;
    final fg = dangerFill
        ? Colors.white
        : pistachioFill
            ? p.pistachioOnFill
            : p.textPrimary;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: (dangerFill || pistachioFill) ? null : Border.all(color: p.border),
              ),
              child: Icon(icon, size: 20, color: fg),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuRow({
    required PBankPalette p,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: p.pistachioSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 20, color: p.pistachioInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 11.5,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: p.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _EmvChipContactPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = const Color(0x665B4518);
    final w = size.width;
    final h = size.height;
    canvas.drawLine(Offset(w * 0.34, 4), Offset(w * 0.34, h - 4), p);
    canvas.drawLine(Offset(w * 0.66, 4), Offset(w * 0.66, h - 4), p);
    canvas.drawLine(Offset(4, h * 0.33), Offset(w * 0.34, h * 0.33), p);
    canvas.drawLine(Offset(4, h * 0.66), Offset(w * 0.34, h * 0.66), p);
    canvas.drawLine(Offset(w * 0.66, h * 0.33), Offset(w - 4, h * 0.33), p);
    canvas.drawLine(Offset(w * 0.66, h * 0.66), Offset(w - 4, h * 0.66), p);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.5), width: w * 0.28, height: h * 0.44),
        const Radius.circular(3),
      ),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
