import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/white_card_validator.dart';

/// PBank Instant-Issue White Card Studio (`کارت سفید پی‌بانک · شبکه ملی AfPay`).
///
/// Mirrors the exact iconic vertical front/back composition of a modern blank white
/// instant-issue debit card (Front: pure matte vertical finish with centered `For Pioneers.`
/// / `برای پیشگامان` and lower-center bold `PBank•` wordmark; Back: full-height left magnetic
/// stripe, vertically stacked 4×4 16-digit PAN, `CVV2 : ...` & `EXP : ...` directly underneath,
/// and subtle `AfPay` emblem in the bottom-right), backed by a complete binary/ISO-8583
/// lifecycle & edge-case state machine.
class WhiteCardScreen extends StatefulWidget {
  const WhiteCardScreen({
    super.key,
    required this.cardholderNameDari,
    this.username = 'pioneer_af',
    this.iban = 'AF93 0012 0000 4821 9040',
    this.walletBalanceAfn = 0,
    this.isKycVerified = true,
    this.isPremium = false,
    this.embedded = false,
    this.monthlySpentAfn = 0,
    this.initialIsLinked = false,
    this.initialCardStatus = 'not_issued',
    this.initialColor = 'white',
    this.initialSerial = '',
    this.initialPan = '',
    this.initialFrozen = false,
    this.initialAtmEnabled = true,
    this.initialPosEnabled = true,
    this.initialNfcTapEnabled = true,
    this.initialOnlineEnabled = true,
    this.initialOnlineLimitK = 100,
    this.initialAtmLimitK = 50,
    this.initialPosLimitK = 150,
    this.initialPinBlockHex = '',
    this.initialPinWrongTries = 0,
    this.initialAtc = 1,
    this.initialDeliveryAddress = '',
    this.initialOrderTrackingCode = '',
    this.initialOrderHandoverPin = '',
    this.initialConsumedQrTokens = const <String>[],
    this.initialHasVirtualCard = false,
    this.initialCardIssuedCount = 0,
    this.atmSpentTodayAfn = 0,
    this.posSpentTodayAfn = 0,
    this.onlineSpentTodayAfn = 0,
    this.cardTransactions = const <TransactionRecordEntity>[],
    this.disputedCardTxIds = const <String>[],
    this.onCardStateChanged,
    this.onCardPurchaseApproved,
    this.onChargeReissueFee,
    this.onDisputeCardTx,
    this.onRequestTopUp,
    this.onOpenKyc,
  });

  final String cardholderNameDari;
  final String username;
  final String iban;
  final int walletBalanceAfn;
  final bool isKycVerified;
  final bool isPremium;
  final bool embedded;
  final int monthlySpentAfn;
  final bool initialIsLinked;
  final String initialCardStatus;
  final String initialColor;
  final String initialSerial;
  final String initialPan;
  final bool initialFrozen;
  final bool initialAtmEnabled;
  final bool initialPosEnabled;
  final bool initialNfcTapEnabled;
  final bool initialOnlineEnabled;
  final int initialOnlineLimitK;
  final int initialAtmLimitK;
  final int initialPosLimitK;
  final String initialPinBlockHex;
  final int initialPinWrongTries;
  final int initialAtc;
  final String initialDeliveryAddress;
  final String initialOrderTrackingCode;
  final String initialOrderHandoverPin;
  final List<String> initialConsumedQrTokens;
  final bool initialHasVirtualCard;
  final int initialCardIssuedCount;
  final int atmSpentTodayAfn;
  final int posSpentTodayAfn;
  final int onlineSpentTodayAfn;
  final List<TransactionRecordEntity> cardTransactions;
  final List<String> disputedCardTxIds;

  final void Function({
    bool? isCardLinked,
    String? cardStatus,
    String? cardColor,
    String? cardSerial,
    String? cardNumber,
    bool? cardFrozen,
    bool? cardAtmEnabled,
    bool? cardPosNfcEnabled,
    bool? cardNfcTapEnabled,
    bool? cardOnlineEnabled,
    int? cardOnlineLimitK,
    int? cardAtmLimitK,
    int? cardPosLimitK,
    String? cardPinBlockHex,
    int? cardPinWrongTries,
    int? cardAtc,
    String? cardDeliveryAddress,
    String? cardOrderTrackingCode,
    String? cardOrderHandoverPin,
    List<String>? consumedCardQrTokens,
    bool? hasVirtualCard,
    int? cardIssuedCount,
  })? onCardStateChanged;

  final void Function({
    required int amountAfn,
    required String merchantNameDari,
    required String channelLabelDari,
    required String authCode,
    String channelKey,
  })? onCardPurchaseApproved;

  final bool Function({
    required int feeAfn,
    required String reasonDari,
  })? onChargeReissueFee;

  final bool Function(String txId)? onDisputeCardTx;

  final VoidCallback? onRequestTopUp;
  final VoidCallback? onOpenKyc;

  @override
  State<WhiteCardScreen> createState() => _WhiteCardScreenState();
}

class _WhiteCardScreenState extends State<WhiteCardScreen> {
  final WhiteCardValidator _validator = const WhiteCardValidator();

  late CardLifecycleStatus _status = _parseStatus(
    widget.initialCardStatus,
    isLinked: widget.initialIsLinked,
    isFrozen: widget.initialFrozen,
  );
  bool _isCardFlipped = false;
  bool _showSensitiveInfo = true;
  String _activeSubTab = 'controls'; // 'controls' | 'limits'

  late String _cardColor =
      (widget.initialColor.isEmpty || widget.initialColor == 'white')
          ? 'pistachio'
          : widget.initialColor;
  late String _cardSerial =
      widget.initialSerial.isEmpty ? 'PB-PST-9040' : widget.initialSerial;
  late String _cardNumber =
      widget.initialPan.isEmpty ? '9704100048219040' : widget.initialPan;
  final String _expirySolar = '1409/06';
  final String _expiryYyMm = '3009';
  late final Set<String> _consumedQrTokens = Set<String>.from(widget.initialConsumedQrTokens);

  late bool _atmEnabled = widget.initialAtmEnabled;
  late bool _posNfcEnabled = widget.initialPosEnabled;
  late bool _nfcTapEnabled = widget.initialNfcTapEnabled;
  late bool _onlineEnabled = widget.initialOnlineEnabled;
  late int _onlineDailyStepK = widget.initialOnlineLimitK;
  late int _atmDailyStepK = widget.initialAtmLimitK;
  late int _posDailyStepK = widget.initialPosLimitK;
  late String _pinBlockHex = widget.initialPinBlockHex.isEmpty
      ? _validator.encodeIso9564Format0PinBlock(pan16: _cardNumber, pin4: '4829')
      : widget.initialPinBlockHex;
  late int _pinWrongTries = widget.initialPinWrongTries;
  late int _atc = widget.initialAtc;
  late String _deliveryAddress = widget.initialDeliveryAddress;
  late String _orderTrackingCode = widget.initialOrderTrackingCode;
  late String _orderHandoverPin = widget.initialOrderHandoverPin;
  late bool _hasVirtualCard = widget.initialHasVirtualCard;
  late int _cardIssuedCount = widget.initialCardIssuedCount;

  String? _copiedField; // 'pan' | 'cvv2' | 'exp' | 'tracking'
  Timer? _clipboardClearTimer;
  String? _statusNotice;
  Timer? _otpTimer;
  String? _dynamicOtp;
  int _otpSeconds = 0;
  Timer? _revealAutoHideTimer;
  int _revealSecondsLeft = 0;
  DateTime? _lastSecurityVerifiedAt;

  bool get _hasActiveOrManagedCard =>
      _status == CardLifecycleStatus.active ||
      _status == CardLifecycleStatus.frozen ||
      _status == CardLifecycleStatus.pinLocked ||
      _status == CardLifecycleStatus.expired;

  bool get _isFrozen => _status == CardLifecycleStatus.frozen;

  static CardLifecycleStatus _parseStatus(
    String raw, {
    required bool isLinked,
    required bool isFrozen,
  }) {
    return switch (raw) {
      'ordered_in_transit' => CardLifecycleStatus.orderedInTransit,
      'active' => CardLifecycleStatus.active,
      'frozen' => CardLifecycleStatus.frozen,
      'pin_locked' => CardLifecycleStatus.pinLocked,
      'expired' => CardLifecycleStatus.expired,
      'permanently_closed' => CardLifecycleStatus.permanentlyClosed,
      _ => isLinked
          ? (isFrozen ? CardLifecycleStatus.frozen : CardLifecycleStatus.active)
          : CardLifecycleStatus.notIssued,
    };
  }

  static String _serializeStatus(CardLifecycleStatus status) {
    return switch (status) {
      CardLifecycleStatus.notIssued => 'not_issued',
      CardLifecycleStatus.orderedInTransit => 'ordered_in_transit',
      CardLifecycleStatus.active => 'active',
      CardLifecycleStatus.frozen => 'frozen',
      CardLifecycleStatus.pinLocked => 'pin_locked',
      CardLifecycleStatus.expired => 'expired',
      CardLifecycleStatus.permanentlyClosed => 'permanently_closed',
    };
  }

  @override
  void dispose() {
    _otpTimer?.cancel();
    _revealAutoHideTimer?.cancel();
    _clipboardClearTimer?.cancel();
    super.dispose();
  }

  void _copyFieldWithAutoClear(String fieldKey, String value, {bool isSensitive = true}) {
    Clipboard.setData(ClipboardData(text: value)).catchError((_) {});
    _clipboardClearTimer?.cancel();
    setState(() => _copiedField = fieldKey);
    _clipboardClearTimer = Timer(Duration(seconds: isSensitive ? 30 : 8), () {
      if (isSensitive) {
        Clipboard.setData(const ClipboardData(text: '')).catchError((_) {});
      }
      if (mounted && _copiedField == fieldKey) {
        setState(() => _copiedField = null);
      }
    });
  }

  void _syncParent() {
    widget.onCardStateChanged?.call(
      isCardLinked: _hasActiveOrManagedCard,
      cardStatus: _serializeStatus(_status),
      cardColor: _cardColor,
      cardSerial: _cardSerial,
      cardNumber: _cardNumber,
      cardFrozen: _isFrozen,
      cardAtmEnabled: _atmEnabled,
      cardPosNfcEnabled: _posNfcEnabled,
      cardNfcTapEnabled: _nfcTapEnabled,
      cardOnlineEnabled: _onlineEnabled,
      cardOnlineLimitK: _onlineDailyStepK,
      cardAtmLimitK: _atmDailyStepK,
      cardPosLimitK: _posDailyStepK,
      cardPinBlockHex: _pinBlockHex,
      cardPinWrongTries: _pinWrongTries,
      cardAtc: _atc,
      cardDeliveryAddress: _deliveryAddress,
      cardOrderTrackingCode: _orderTrackingCode,
      cardOrderHandoverPin: _orderHandoverPin,
      consumedCardQrTokens: _consumedQrTokens.toList(),
      hasVirtualCard: _hasVirtualCard,
      cardIssuedCount: _cardIssuedCount,
    );
  }

  ({
    String nameFa,
    List<Color> surfaceGrad,
    Color textPrimary,
    Color textSecondary,
    Color dotColor,
    Color dotCoreColor,
    Color symbolPrimary,
    Color symbolAccent,
    Color symbolHalo,
    Color symbolRing,
    Color stripeColor,
    Color guillocheColor,
    Color borderColor,
    Color innerBevelColor,
  }) _resolveTheme() {
    return switch (_cardColor) {
      'lapis' => (
          nameFa: 'لاجوردی بدخشان',
          surfaceGrad: const <Color>[Color(0xFF2563EB), Color(0xFF1D4ED8), Color(0xFF172E6E)],
          textPrimary: Colors.white,
          textSecondary: const Color(0xFFDBEAFE),
          dotColor: const Color(0xFFA3E063),
          dotCoreColor: const Color(0xFF0E2413),
          symbolPrimary: Colors.white,
          symbolAccent: const Color(0xFFA3E063),
          symbolHalo: const Color(0x28FFFFFF),
          symbolRing: const Color(0x4593C5FD),
          stripeColor: const Color(0xFF0C1326),
          guillocheColor: const Color(0x18FFFFFF),
          borderColor: const Color(0x5993C5FD),
          innerBevelColor: const Color(0x33FFFFFF),
        ),
      'obsidian' => (
          nameFa: 'مشکی ابسیدین',
          surfaceGrad: const <Color>[Color(0xFF232A25), Color(0xFF151917), Color(0xFF0B0E0C)],
          textPrimary: const Color(0xFFF5F7F5),
          textSecondary: const Color(0xFFA7B3AA),
          dotColor: const Color(0xFFA3E063),
          dotCoreColor: const Color(0xFF0E2413),
          symbolPrimary: const Color(0xFFF5F7F5),
          symbolAccent: const Color(0xFFA3E063),
          symbolHalo: const Color(0x1FA3E063),
          symbolRing: const Color(0x40A3E063),
          stripeColor: const Color(0xFF050706),
          guillocheColor: const Color(0x16A3E063),
          borderColor: const Color(0x45A3E063),
          innerBevelColor: const Color(0x24FFFFFF),
        ),
      _ => (
          nameFa: 'پسته‌ای پیشگام',
          surfaceGrad: const <Color>[Color(0xFFBAF088), Color(0xFFA5E267), Color(0xFF8BCE48)],
          textPrimary: const Color(0xFF0A1D0E),
          textSecondary: const Color(0xFF1A3A20),
          dotColor: const Color(0xFF0A1D0E),
          dotCoreColor: const Color(0xFFBAF088),
          symbolPrimary: const Color(0xFF0A1D0E),
          symbolAccent: const Color(0xFF132E18),
          symbolHalo: const Color(0x140A1D0E),
          symbolRing: const Color(0x320A1D0E),
          stripeColor: const Color(0xFF0D140F),
          guillocheColor: const Color(0x120A1D0E),
          borderColor: const Color(0xFF74B835),
          innerBevelColor: const Color(0x80FFFFFF),
        ),
    };
  }

  /// Biometric / App Passcode re-authentication gate before sensitive actions (CVV2, PIN, Burn).
  void _requireSecurityVerification({
    required String actionLabelDari,
    required VoidCallback onVerified,
  }) {
    final now = DateTime.now();
    if (_lastSecurityVerifiedAt != null &&
        now.difference(_lastSecurityVerifiedAt!).inSeconds <= 90) {
      onVerified();
      return;
    }

    final passCtrl = TextEditingController();
    String? err;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return StatefulBuilder(
          builder: (BuildContext sCtx, StateSetter setModalState) {
            void grant() {
              _lastSecurityVerifiedAt = DateTime.now();
              Navigator.of(sCtx).pop();
              onVerified();
            }

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(sCtx).viewInsets.bottom),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(top: BorderSide(color: p.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                            Text(
                              'تأیید هویت امنیتی',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 16,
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
                        const SizedBox(height: 6),
                        Text(
                          'برای «$actionLabelDari» هویت خود را با بیومتریک یا رمز ۴ رقمی برنامه تأیید کنید.',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        PBankPrimaryPillButton(
                          height: 52,
                          usePistachio: true,
                          icon: Icons.fingerprint_rounded,
                          label: 'تأیید سریع با اثر انگشت / چهره',
                          onPressed: grant,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: TextField(
                                  controller: passCtrl,
                                  obscureText: true,
                                  maxLength: 4,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) {
                                    if (err != null) setModalState(() => err = null);
                                  },
                                  style: TextStyle(
                                    fontFamily: 'JetBrainsMono',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 6,
                                    color: p.textPrimary,
                                  ),
                                  decoration: PBankInputDecoration.filled(
                                    p,
                                    hintText: 'رمز ورود (مثلاً 1405)',
                                    radius: 14,
                                  ).copyWith(counterText: ''),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: () {
                                  if (passCtrl.text.trim().length == 4) {
                                    grant();
                                  } else {
                                    setModalState(() => err = 'رمز ۴ رقمی ورود به برنامه را وارد کنید.');
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: p.subtle,
                                  foregroundColor: p.textPrimary,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text(
                                  'تأیید',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (err != null) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            err!,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              color: p.dangerRed,
                            ),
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

  /// Toggles sensitive PAN/CVV2 visibility on the back of the card.
  void _toggleSensitiveReveal() {
    if (_showSensitiveInfo) {
      _revealAutoHideTimer?.cancel();
      setState(() {
        _showSensitiveInfo = false;
        _revealSecondsLeft = 0;
      });
      return;
    }
    _revealAutoHideTimer?.cancel();
    setState(() {
      _showSensitiveInfo = true;
      _isCardFlipped = true;
      _revealSecondsLeft = 30;
    });
    _revealAutoHideTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted || _revealSecondsLeft <= 1) {
        t.cancel();
        if (mounted) {
          setState(() {
            _revealSecondsLeft = 0;
          });
        }
      } else {
        setState(() => _revealSecondsLeft -= 1);
      }
    });
  }

  String? _triggerPurchaseCode() {
    final guard = _validator.canGenerateOnlineOtp(
      status: _status,
      onlineEnabled: _onlineEnabled,
      hasVirtualCard: _hasVirtualCard,
    );
    if (!guard.allowed) {
      setState(() => _statusNotice = guard.reasonDari);
      return null;
    }
    final code = ((DateTime.now().millisecondsSinceEpoch % 900000) + 100000).toString();
    Clipboard.setData(ClipboardData(text: code)).catchError((_) {});
    _otpTimer?.cancel();
    setState(() {
      _statusNotice = null;
      _dynamicOtp = code;
      _otpSeconds = 60;
    });
    _otpTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted || _otpSeconds <= 1) {
        t.cancel();
        if (mounted) {
          setState(() {
            _dynamicOtp = null;
            _otpSeconds = 0;
          });
        }
      } else {
        setState(() => _otpSeconds -= 1);
      }
    });
    return code;
  }

  // ===========================================================================
  // 1. ONE-TIME QR SCANNER & INSTANT CARD ACTIVATION / ONLINE PIN WIZARD
  // ===========================================================================
  void _openActivationWizard({bool pinOnly = false, bool isReplacing = false}) {
    if (!pinOnly && !widget.isKycVerified) {
      setState(
        () => _statusNotice =
            'برای فعال‌سازی کارت پی‌بانک، ابتدا احراز هویت با تذکره الکترونیکی را تکمیل کنید.',
      );
      widget.onOpenKyc?.call();
      return;
    }

    // Steps: 'input' | 'confirm' | 'pin' | 'pin_confirm' | 'done'
    String wizardStep = pinOnly ? 'pin' : 'input';
    String inputMode = 'qr'; // 'qr' | 'manual_pan'
    bool torchOn = false;
    final usedTokensForLookup = <String>{
      ..._consumedQrTokens,
      if (isReplacing && _cardSerial.isNotEmpty && _cardNumber.isNotEmpty)
        'OTQR-$_cardSerial-$_cardNumber',
    };
    final nextFactoryPan = _validator.nextUnusedFactoryPacket(usedTokensForLookup);
    final nextFactoryDecoded = _validator.decodeOneTimeQrPayload(
      nextFactoryPan,
      consumedTokens: usedTokensForLookup,
    );
    final defaultQrSerial = nextFactoryDecoded.serial ?? 'PB-PST-9040';
    final defaultQrPan = nextFactoryDecoded.pan16 ?? nextFactoryPan;
    final defaultQrColor = nextFactoryDecoded.colorId ?? 'pistachio';
    String scannedSerial =
        _hasActiveOrManagedCard && !isReplacing ? _cardSerial : defaultQrSerial;
    String scannedColor =
        _hasActiveOrManagedCard && !isReplacing ? _cardColor : defaultQrColor;
    String scannedPan =
        _hasActiveOrManagedCard && !isReplacing ? _cardNumber : defaultQrPan;
    String activeOneTimeToken = 'OTQR-$scannedSerial-$scannedPan';
    final panCtrl = TextEditingController(text: AfghanDariFormatters.groupDigitsLtr(scannedPan));
    String? inputErr;
    String pin = '';
    String confirmPin = '';
    String? pinErr;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return StatefulBuilder(
          builder: (BuildContext sCtx, StateSetter setModalState) {
            final colorName = switch (scannedColor) {
              'lapis' => 'لاجوردی بدخشان',
              'obsidian' => 'مشکی ابسیدین',
              _ => 'پسته‌ای پیشگام',
            };

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(sCtx).viewInsets.bottom),
              child: Container(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(sCtx).size.height * 0.92),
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
                            Expanded(
                              child: Text(
                                pinOnly
                                    ? (_status == CardLifecycleStatus.pinLocked
                                        ? 'رفع قفل و تعیین رمز جدید'
                                        : 'تغییر رمز اول کارت (آنلاین)')
                                    : isReplacing
                                        ? 'تعویض با کارت جدید پی‌بانک'
                                        : 'اسکن کد QR یک‌بارمصرف کارت',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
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
                        const SizedBox(height: 14),

                        if (wizardStep == 'input') ...<Widget>[
                          if (isReplacing) ...<Widget>[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: p.dangerRed.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: p.dangerRed.withValues(alpha: 0.30)),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(Icons.warning_amber_rounded, size: 19, color: p.dangerRed),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'با اسکن کارت جدید، کارت قبلی شما به‌صورت خودکار و دائم باطل می‌شود.',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: p.dangerRed,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Switch between One-Time QR Scan & Manual 16-digit PAN entry
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: p.subtle,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setModalState(() {
                                      inputMode = 'qr';
                                      inputErr = null;
                                    }),
                                    child: Container(
                                      height: 40,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: inputMode == 'qr' ? p.surface : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        'اسکن QR یک‌بارمصرف',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: inputMode == 'qr'
                                              ? p.textPrimary
                                              : p.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setModalState(() {
                                      inputMode = 'manual_pan';
                                      inputErr = null;
                                    }),
                                    child: Container(
                                      height: 40,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: inputMode == 'manual_pan'
                                            ? p.surface
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        'ورود شماره کارت',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: inputMode == 'manual_pan'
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
                          const SizedBox(height: 16),

                          if (inputMode == 'qr') ...<Widget>[
                            Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                width: 212,
                                height: 212,
                                decoration: BoxDecoration(
                                  color: torchOn
                                      ? const Color(0xFF1A261D)
                                      : const Color(0xFF0E1310),
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: torchOn
                                        ? const Color(0xFFC5F296)
                                        : const Color(0xFFA3E063).withValues(alpha: 0.72),
                                    width: torchOn ? 2.4 : 1.6,
                                  ),
                                ),
                                child: Stack(
                                  children: <Widget>[
                                    Positioned.fill(
                                      child: CustomPaint(
                                        painter: _ScannerCornerFramePainter(
                                          color: torchOn
                                              ? const Color(0xFFD5F9AF)
                                              : const Color(0xFFA3E063),
                                        ),
                                      ),
                                    ),
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(18),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: <Widget>[
                                            Icon(
                                              Icons.qr_code_scanner_rounded,
                                              size: 66,
                                              color: torchOn
                                                  ? const Color(0xFFD5F9AF)
                                                  : const Color(0xFFA3E063),
                                            ),
                                            const SizedBox(height: 10),
                                            const Text(
                                              'بارکد یک‌بارمصرف (QR) داخل پاکت کارت را مقابل دوربین بگیرید',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontFamily: 'Vazirmatn',
                                                fontSize: 11.5,
                                                height: 1.45,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => setModalState(() => torchOn = !torchOn),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: torchOn ? p.pistachioSoft : p.subtle,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: torchOn ? p.pistachioInk : p.border,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        torchOn
                                            ? Icons.flashlight_on_rounded
                                            : Icons.flashlight_off_outlined,
                                        size: 16,
                                        color: torchOn ? p.pistachioInk : p.textSecondary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        torchOn ? 'چراغ‌قوه روشن است' : 'روشن کردن چراغ‌قوه',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: torchOn ? p.pistachioInk : p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'طرح و مشخصات کارت شما به‌صورت خودکار از روی کد QR یک‌بارمصرف پاکت خوانده می‌شود.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                height: 1.5,
                                color: p.textSecondary,
                              ),
                            ),
                          ] else ...<Widget>[
                            Text(
                              'شماره ۱۶ رقمی درج‌شده در پشت کارت را وارد کنید:',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: p.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: TextField(
                                controller: panCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (String v) {
                                  final digits = v.replaceAll(RegExp(r'[^0-9]'), '');
                                  setModalState(() {
                                    scannedPan = digits;
                                    inputErr = null;
                                  });
                                },
                                style: TextStyle(
                                  fontFamily: 'JetBrainsMono',
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                  color: p.textPrimary,
                                ),
                                decoration: PBankInputDecoration.filled(
                                  p,
                                  hintText: '9704 2000 6105 7465',
                                  radius: 14,
                                ),
                              ),
                            ),
                          ],

                          if (inputErr != null) ...<Widget>[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: p.dangerRed.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                inputErr!,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.dangerRed,
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            icon: Icons.qr_code_scanner_rounded,
                            label: inputMode == 'qr'
                                ? 'اسکن کد QR یک‌بارمصرف و ادامه'
                                : 'بررسی شماره کارت و ادامه',
                            onPressed: () {
                              final rawPayload = inputMode == 'qr' ? defaultQrPan : scannedPan;
                              final decoded = _validator.decodeOneTimeQrPayload(
                                rawPayload,
                                consumedTokens: _consumedQrTokens,
                              );
                              if (!decoded.isValid) {
                                setModalState(() => inputErr = decoded.errorDari);
                                return;
                              }
                              setModalState(() {
                                scannedPan = decoded.pan16!;
                                scannedSerial = decoded.serial!;
                                scannedColor = decoded.colorId!;
                                activeOneTimeToken = decoded.oneTimeToken!;
                                inputErr = null;
                                wizardStep = 'confirm';
                              });
                            },
                          ),
                        ] else if (wizardStep == 'confirm') ...<Widget>[
                          Builder(
                            builder: (BuildContext _) {
                              final feeAfn = _validator.calculateReissueFeeAfn(
                                issuedCount: _cardIssuedCount,
                                isReplacingOrReissuing: isReplacing ||
                                    _status == CardLifecycleStatus.permanentlyClosed ||
                                    _status == CardLifecycleStatus.expired,
                                isPremium: widget.isPremium,
                              );
                              final hasBalanceForFee = widget.walletBalanceAfn >= feeAfn;
                              final feeLabel = feeAfn == 0
                                  ? (widget.isPremium && _cardIssuedCount > 0
                                      ? 'رایگان (مزایای پریمیوم)'
                                      : 'رایگان (کارت اول)')
                                  : '${AfghanDariFormatters.formatWebAfn(feeAfn)} افغانی';

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: p.subtle,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Column(
                                      children: <Widget>[
                                        _infoRow(p, 'وضعیت در سوئیچ AfPay', 'آماده اتصال ✓'),
                                        const SizedBox(height: 10),
                                        _infoRow(p, 'رنگ کارت فیزیکی', colorName),
                                        const SizedBox(height: 10),
                                        _infoRow(
                                          p,
                                          'شماره ۱۶ رقمی کارت',
                                          AfghanDariFormatters.groupDigitsLtr(scannedPan),
                                          ltr: true,
                                        ),
                                        const SizedBox(height: 10),
                                        _infoRow(p, 'سریال پاکت', scannedSerial, ltr: true),
                                        const SizedBox(height: 10),
                                        _infoRow(p, 'اتصال به حساب', '@${widget.username}', ltr: true),
                                        const SizedBox(height: 10),
                                        _infoRow(p, 'کارمزد صدور', feeLabel),
                                      ],
                                    ),
                                  ),
                                  if (!hasBalanceForFee) ...<Widget>[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: p.dangerRed.withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              'موجودی حساب برای کسر کارمزد ${AfghanDariFormatters.formatWebAfn(feeAfn)} افغانی کافی نیست.',
                                              style: TextStyle(
                                                fontFamily: 'Vazirmatn',
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: p.dangerRed,
                                              ),
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () {
                                              Navigator.of(sCtx).pop();
                                              widget.onRequestTopUp?.call();
                                            },
                                            child: const Text(
                                              'افزایش موجودی',
                                              style: TextStyle(
                                                fontFamily: 'Vazirmatn',
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  PBankPrimaryPillButton(
                                    height: 52,
                                    usePistachio: true,
                                    label: isReplacing
                                        ? 'تأیید ابطال کارت قبلی و تعیین رمز'
                                        : 'تأیید و تعیین رمز ۴ رقمی',
                                    onPressed: hasBalanceForFee
                                        ? () => setModalState(() => wizardStep = 'pin')
                                        : null,
                                  ),
                                ],
                              );
                            },
                          ),
                        ] else if (wizardStep == 'pin' || wizardStep == 'pin_confirm') ...<Widget>[
                          Text(
                            wizardStep == 'pin'
                                ? 'رمز ۴ رقمی کارت (برای خودپرداز و کارت‌خوان) را انتخاب کنید'
                                : 'برای اطمینان، رمز ۴ رقمی را دوباره وارد کنید',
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
                                final activePin = wizardStep == 'pin' ? pin : confirmPin;
                                final has = activePin.length > i;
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
                                      fontWeight: FontWeight.w700,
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
                                color: p.dangerRed,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          PBankNumericKeypad(
                            onDigit: (String d) {
                              setModalState(() {
                                pinErr = null;
                                if (wizardStep == 'pin' && pin.length < 4) {
                                  pin = '$pin$d';
                                } else if (wizardStep == 'pin_confirm' && confirmPin.length < 4) {
                                  confirmPin = '$confirmPin$d';
                                }
                              });
                            },
                            onBackspace: () {
                              setModalState(() {
                                if (wizardStep == 'pin' && pin.isNotEmpty) {
                                  pin = pin.substring(0, pin.length - 1);
                                } else if (wizardStep == 'pin_confirm' && confirmPin.isNotEmpty) {
                                  confirmPin = confirmPin.substring(0, confirmPin.length - 1);
                                }
                              });
                            },
                            leftActionLabel: 'پاک',
                            onLeftAction: () => setModalState(() {
                              if (wizardStep == 'pin') {
                                pin = '';
                              } else {
                                confirmPin = '';
                              }
                            }),
                            frameless: true,
                          ),
                          const SizedBox(height: 10),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            label: wizardStep == 'pin'
                                ? 'ادامه و تکرار رمز'
                                : (pinOnly ? 'ثبت آنلاین رمز جدید' : 'فعال‌سازی آنی کارت'),
                            onPressed: (wizardStep == 'pin' ? pin.length < 4 : confirmPin.length < 4)
                                ? null
                                : () {
                                    if (wizardStep == 'pin') {
                                      if (!_validator.isStrongPin(pin)) {
                                        setModalState(
                                          () => pinErr =
                                              'رمز ساده، تکراری یا متوالی (مانند ۱۱۱۱ یا ۱۲۳۴) مجاز نیست.',
                                        );
                                        return;
                                      }
                                      setModalState(() {
                                        confirmPin = '';
                                        pinErr = null;
                                        wizardStep = 'pin_confirm';
                                      });
                                      return;
                                    }
                                    if (confirmPin != pin) {
                                      setModalState(() {
                                        confirmPin = '';
                                        pinErr = 'تکرار رمز با رمز اول مطابقت ندارد؛ دوباره وارد کنید.';
                                      });
                                      return;
                                    }
                                    final targetPan = pinOnly ? _cardNumber : scannedPan;
                                    final nextPinBlock = _validator.encodeIso9564Format0PinBlock(
                                      pan16: targetPan,
                                      pin4: pin,
                                    );
                                    if (!pinOnly) {
                                      final feeAfn = _validator.calculateReissueFeeAfn(
                                        issuedCount: _cardIssuedCount,
                                        isReplacingOrReissuing: isReplacing ||
                                            _status == CardLifecycleStatus.permanentlyClosed ||
                                            _status == CardLifecycleStatus.expired,
                                        isPremium: widget.isPremium,
                                      );
                                      if (feeAfn > 0) {
                                        final paid = widget.onChargeReissueFee?.call(
                                              feeAfn: feeAfn,
                                              reasonDari: 'صدور مجدد / تعویض کارت سفید پی‌بانک',
                                            ) ??
                                            true;
                                        if (!paid) {
                                          setModalState(
                                            () => pinErr =
                                                'موجودی حساب برای پرداخت کارمزد ۲۵۰ افغانی کافی نیست.',
                                          );
                                          return;
                                        }
                                      }
                                    }
                                    setState(() {
                                      _status = CardLifecycleStatus.active;
                                      _pinWrongTries = 0;
                                      _pinBlockHex = nextPinBlock;
                                      _statusNotice = null;
                                      if (!pinOnly) {
                                        _consumedQrTokens.add(activeOneTimeToken);
                                        _isCardFlipped = false;
                                        _cardColor = scannedColor;
                                        _cardSerial = scannedSerial;
                                        _cardNumber = scannedPan;
                                        _atmEnabled = true;
                                        _posNfcEnabled = true;
                                        _nfcTapEnabled = true;
                                        _onlineEnabled = true;
                                        _atc = 1;
                                        _hasVirtualCard = false;
                                        _cardIssuedCount += 1;
                                      }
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
                                ? 'رمز اول کارت آنلاین ذخیره شد'
                                : 'کارت «$colorName» بلافاصله فعال و به حساب متصل شد',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            pinOnly
                                ? 'رمز جدید هم‌اکنون در شبکه آنلاین AfPay فعال است و با اولین استفاده در خودپرداز یا کارت‌خوان، روی تراشه فیزیکی (EMV) کارت نیز همگام‌سازی می‌شود.'
                                : 'اکنون می‌توانید در تمام فروشگاه‌ها (POS)، خودپردازها و درگاه‌های اینترنتی از کارت استفاده کنید.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              height: 1.55,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          PBankPrimaryPillButton(
                            height: 52,
                            usePistachio: true,
                            label: 'مشاهده کارت فعال',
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

  // ===========================================================================
  // 3. PERMANENT CARD BURN / DEACTIVATION CONFIRMATION (LOST OR STOLEN)
  // ===========================================================================
  void _openPermanentCloseSheet() {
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
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
          child: SafeArea(
            top: false,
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
                const SizedBox(height: 16),
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: p.dangerRed.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.block_rounded, size: 26, color: p.dangerRed),
                ),
                const SizedBox(height: 14),
                Text(
                  'غیرفعال‌سازی دائم کارت؟',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'اگر کارت گم یا دزدیده شده، این عملیات کارت را برای همیشه در شبکه AfPay باطل می‌کند و غیرقابل بازگشت است. موجودی حساب شما محفوظ می‌ماند.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12.5,
                    height: 1.6,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: PBankPrimaryPillButton(
                        height: 48,
                        usePistachio: false,
                        label: 'انصراف',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _status = CardLifecycleStatus.permanentlyClosed;
                              _showSensitiveInfo = false;
                              _dynamicOtp = null;
                              _statusNotice = null;
                            });
                            _syncParent();
                            Navigator.of(ctx).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFB91C1C),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'ابطال دائم کارت',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openDisputeSheet(TransactionRecordEntity tx) {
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
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                  Text(
                    'پیگیری مغایرت و بازگشت وجه (AfPay)',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'اگر مبلغ ${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} افغانی از حساب شما کسر شده اما کالا یا وجه نقد دریافت نکرده‌اید، درخواست برگشت آنی ثبت می‌شود.',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      height: 1.6,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: <Widget>[
                        _infoRow(p, 'پذیرنده', tx.counterpartyName),
                        const SizedBox(height: 8),
                        _infoRow(p, 'کد پیگیری', tx.referenceCode, ltr: true),
                        const SizedBox(height: 8),
                        _infoRow(
                          p,
                          'مبلغ قابل بازگشت',
                          '${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} افغانی',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PBankPrimaryPillButton(
                    height: 52,
                    usePistachio: true,
                    label: 'ثبت مغایرت و بازگشت وجه به حساب',
                    onPressed: () {
                      final ok = widget.onDisputeCardTx?.call(tx.id) ?? false;
                      Navigator.of(ctx).pop();
                      if (ok) {
                        setState(
                          () => _statusNotice =
                              'مبلغ ${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} افغانی با موفقیت به حساب شما بازگردانده شد.',
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _infoRow(PBankPalette p, String k, String v, {bool ltr = false}) {
    final val = Text(
      v,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: TextStyle(
        fontFamily: ltr ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: p.textPrimary,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Flexible(
          child: Text(
            k,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 12.2, color: p.textSecondary),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: ltr ? Directionality(textDirection: TextDirection.ltr, child: val) : val,
        ),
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
                  size: 44,
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                ),
                Text(
                  'کارت پی‌بانک',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 44),
              ],
            ),
            const SizedBox(height: 16),
            body,
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // ICONIC VERTICAL PBANK CARD (BESPOKE BRAND SYMBOL + MINIMAL LUXURY CRAFT)
  // ===========================================================================
  Widget _buildVerticalCardWidget(PBankPalette p) {
    final theme = _resolveTheme();
    final revealDigits = _showSensitiveInfo;
    final panRows = AfghanDariFormatters.formatVerticalFourByFourPan(
      _cardNumber,
      reveal: revealDigits,
    );
    final cvvDigits = _validator.deriveCvv2(_cardNumber, expiryYyMm: _expiryYyMm);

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
            width: 232,
            height: 366,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: const Alignment(-0.85, -1.0),
                end: const Alignment(0.9, 1.0),
                colors: theme.surfaceGrad,
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: theme.borderColor, width: 1.35),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x1E0B150E),
                  blurRadius: 30,
                  offset: Offset(0, 14),
                ),
                BoxShadow(
                  color: Color(0x0C0B150E),
                  blurRadius: 8,
                  offset: Offset(0, 3),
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
                  // Soft studio ceramic sheen
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment(-0.95, -0.9),
                          end: Alignment(0.95, 0.9),
                          colors: <Color>[
                            Color(0x2EFFFFFF),
                            Color(0x00FFFFFF),
                            Color(0x12FFFFFF),
                            Color(0x00000000),
                          ],
                          stops: <double>[0.0, 0.36, 0.62, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // Inner precision 1px specular bevel rim for tactile physical card depth
                  IgnorePointer(
                    child: Container(
                      margin: const EdgeInsets.all(1.2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24.6),
                        border: Border.all(
                          color: theme.innerBevelColor,
                          width: 1.0,
                        ),
                      ),
                    ),
                  ),

                  if (!showingBack) ...<Widget>[
                    // Subtle banknote guilloche micro-pattern etched into the card surface
                    Positioned.fill(
                      child: AfghanCardMicroGuilloche(
                        lineColor: theme.textPrimary.withValues(alpha: 0.065),
                      ),
                    ),
                    // ---------------------------------------------------------
                    // FRONT FACE (2026 Quiet-Luxury Architectural Pistachio Edition):
                    // Top Row: Iconic `PBank•` wordmark on left + contactless NFC wave on right
                    // Middle-Left: Precision Brushed Metallic EMV Smart Chip
                    // Bottom Row: `For Pioneers.` / `برای پیشگامان` + `@username` handle pill
                    // ---------------------------------------------------------
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            // 1. Top Header: Clean PBank• wordmark + Contactless NFC wave
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: <Widget>[
                                        Text(
                                          'PBank',
                                          style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.9,
                                            height: 1.0,
                                            color: theme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 2.5),
                                        Container(
                                          width: 6.5,
                                          height: 6.5,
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
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.textPrimary.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'AfPay',
                                        style: TextStyle(
                                          fontFamily: 'PlusJakartaSans',
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.4,
                                          color: theme.textPrimary.withValues(alpha: 0.85),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    CustomPaint(
                                      size: const Size(18, 18),
                                      painter: _ContactlessWavePainter(
                                        color: theme.textPrimary.withValues(alpha: 0.72),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const Spacer(flex: 3),

                            // 2. Precision Brushed-Metal EMV Smart Chip (Left-Aligned)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: 46,
                                height: 35,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: <Color>[
                                      Color(0xFFF6F2E4),
                                      Color(0xFFDCCFA8),
                                      Color(0xFFEAE1C5),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: const Color(0x550A1D0E),
                                    width: 0.9,
                                  ),
                                  boxShadow: const <BoxShadow>[
                                    BoxShadow(
                                      color: Color(0x18000000),
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: CustomPaint(
                                  painter: _EmvSmartChipPainter(
                                    lineColor: const Color(0x552B2514),
                                  ),
                                ),
                              ),
                            ),
                            const Spacer(flex: 5),

                            // 3. Minimal Architectural Footer: Motto + Cardholder Handle
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'For Pioneers.',
                                          style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.3,
                                            color: theme.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Directionality(
                                        textDirection: TextDirection.rtl,
                                        child: Text(
                                          'برای پیشگامان',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: theme.textSecondary.withValues(alpha: 0.92),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.textPrimary.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '@${widget.username}',
                                        style: TextStyle(
                                          fontFamily: 'JetBrainsMono',
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: theme.textPrimary.withValues(alpha: 0.88),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else
                    // ---------------------------------------------------------
                    // BACK FACE: Exact reference layout
                    // Left edge: Full-height thick matte magnetic stripe
                    // Right area: Stacked 4×4 large PAN + `CVV2 : ...` + `EXP : ...`
                    // Bottom-right: Subtle AfPay network emblem
                    // ---------------------------------------------------------
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const SizedBox(width: 14),
                          Container(
                            width: 36,
                            decoration: BoxDecoration(
                              color: theme.stripeColor,
                              border: Border(
                                right: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  width: 0.8,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 34, 16, 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  for (final g in panRows)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text(
                                        g,
                                        style: TextStyle(
                                          fontFamily: 'JetBrainsMono',
                                          fontSize: 23,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 2.2,
                                          height: 1.2,
                                          color: theme.textPrimary,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 22),
                                  Row(
                                    children: <Widget>[
                                      SizedBox(
                                        width: 44,
                                        child: Text(
                                          'CVV2',
                                          style: TextStyle(
                                            fontFamily: 'JetBrainsMono',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: theme.textSecondary,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        ':  ${revealDigits ? cvvDigits : '•••'}',
                                        style: TextStyle(
                                          fontFamily: 'JetBrainsMono',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: theme.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: <Widget>[
                                      SizedBox(
                                        width: 44,
                                        child: Text(
                                          'EXP',
                                          style: TextStyle(
                                            fontFamily: 'JetBrainsMono',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: theme.textSecondary,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        ':  $_expirySolar',
                                        style: TextStyle(
                                          fontFamily: 'JetBrainsMono',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: theme.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  Align(
                                    alignment: Alignment.bottomRight,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Text(
                                          'AfPay',
                                          style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                            color: theme.textPrimary.withValues(alpha: 0.80),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Container(
                                          width: 17,
                                          height: 17,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: theme.textPrimary.withValues(alpha: 0.68),
                                              width: 1.5,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Container(
                                            width: 5.5,
                                            height: 5.5,
                                            decoration: BoxDecoration(
                                              color: theme.dotColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // State Overlays: Frozen / PIN Locked / Expired / Permanently Closed
                  if (_status == CardLifecycleStatus.frozen)
                    _cardStateOverlay(
                      bgColor: const Color(0xCC0D1610),
                      icon: Icons.ac_unit_rounded,
                      iconColor: const Color(0xFFA3E063),
                      title: 'کارت مسدود موقت است',
                      subtitle: 'تمام پرداخت‌ها متوقف شده · قابل بازگشایی با یک ضربه',
                    ),
                  if (_status == CardLifecycleStatus.pinLocked)
                    _cardStateOverlay(
                      bgColor: const Color(0xD41B1408),
                      icon: Icons.lock_clock_rounded,
                      iconColor: const Color(0xFFFBBF24),
                      title: 'رمز کارت قفل شده است',
                      subtitle: '۳ بار رمز اشتباه · برای بازگشایی رمز جدید تعیین کنید',
                    ),
                  if (_status == CardLifecycleStatus.expired)
                    _cardStateOverlay(
                      bgColor: const Color(0xD41D1508),
                      icon: Icons.event_busy_rounded,
                      iconColor: const Color(0xFFFBBF24),
                      title: 'کارت منقضی شده است',
                      subtitle: 'تاریخ اعتبار به پایان رسیده · تمدید فوری با کارت جدید',
                    ),
                  if (_status == CardLifecycleStatus.permanentlyClosed)
                    _cardStateOverlay(
                      bgColor: const Color(0xD91F0B0B),
                      icon: Icons.block_rounded,
                      iconColor: const Color(0xFFF87171),
                      title: 'کارت باطل شده است',
                      subtitle: 'غیرفعال دائم در شبکه AfPay · کارت جدید فعال کنید',
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _cardStateOverlay({
    required Color bgColor,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return Container(
      color: bgColor,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 32, color: iconColor),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              height: 1.5,
              color: Color(0xFFC5CFC8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _guideStepRow({
    required PBankPalette p,
    required String stepNumberDari,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.pistachioSoft,
            shape: BoxShape.circle,
          ),
          child: Text(
            stepNumberDari,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: p.pistachioInk,
            ),
          ),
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
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  height: 1.5,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody(PBankPalette p) {
    final spent = widget.monthlySpentAfn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_statusNotice != null) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: p.dangerRed.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _statusNotice!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.dangerRed,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // =====================================================================
        // STATE A: NO CARD YET (`notIssued`) OR PERMANENTLY BURNED (`permanentlyClosed`)
        // Pure Guide + One-Time QR Scan Onboarding (No pre-rendered card, no color picker!)
        // =====================================================================
        if (_status == CardLifecycleStatus.notIssued ||
            _status == CardLifecycleStatus.orderedInTransit ||
            _status == CardLifecycleStatus.permanentlyClosed) ...<Widget>[
          PBankSurfaceCard(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
            borderRadius: 26,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 82,
                    height: 112,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment(-0.85, -1.0),
                        end: Alignment(0.9, 1.0),
                        colors: <Color>[Color(0xFFBAF088), Color(0xFFA5E267), Color(0xFF8BCE48)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF74B835), width: 1.2),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x1E0B150E),
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        Positioned(
                          top: 10,
                          right: 10,
                          child: CustomPaint(
                            size: const Size(12, 12),
                            painter: _ContactlessWavePainter(
                              color: const Color(0xFF0A1D0E).withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const Icon(
                              Icons.qr_code_2_rounded,
                              size: 38,
                              color: Color(0xFF0A1D0E),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'PBank•',
                              style: TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                                color: Color(0xFF0A1D0E),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _status == CardLifecycleStatus.permanentlyClosed
                      ? 'فعال‌سازی کارت جدید پی‌بانک'
                      : 'فعال‌سازی کارت پی‌بانک',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _status == CardLifecycleStatus.permanentlyClosed
                      ? 'کارت قبلی شما باطل شده است. کد QR یک‌بارمصرف داخل پاکت کارت جدید را اسکن کنید تا در لحظه فعال شود.'
                      : 'کد QR یک‌بارمصرف داخل پاکت کارت را اسکن کنید تا کارت در لحظه به حساب شما متصل و فعال شود.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12.8,
                    height: 1.65,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                if (!widget.isKycVerified) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0x14D97706),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0x40D97706)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(Icons.verified_user_outlined, size: 20, color: Color(0xFFB45309)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'برای فعال‌سازی کارت پی‌بانک، ابتدا احراز هویت با تذکره الکترونیکی را تکمیل کنید.',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.2,
                              height: 1.55,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PBankPrimaryPillButton(
                    height: 54,
                    fontSize: 14.5,
                    usePistachio: true,
                    icon: Icons.verified_user_outlined,
                    label: 'تکمیل احراز هویت (تذکره)',
                    onPressed: widget.onOpenKyc,
                  ),
                ] else ...<Widget>[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: p.border.withValues(alpha: 0.75)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _guideStepRow(
                          p: p,
                          stepNumberDari: '۱',
                          title: 'باز کردن پاکت کارت',
                          subtitle: 'پاکت پلمپ‌شده کارت پی‌بانک را باز کنید.',
                        ),
                        const SizedBox(height: 14),
                        _guideStepRow(
                          p: p,
                          stepNumberDari: '۲',
                          title: 'اسکن بارکد داخل پاکت (QR)',
                          subtitle: 'بارکد داخل پاکت را مقابل دوربین قرار دهید.',
                        ),
                        const SizedBox(height: 14),
                        _guideStepRow(
                          p: p,
                          stepNumberDari: '۳',
                          title: 'تعیین رمز ۴ رقمی',
                          subtitle: 'رمز دلخواه خود را وارد کنید تا کارت فوراً فعال شود.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  PBankPrimaryPillButton(
                    height: 54,
                    fontSize: 14.5,
                    usePistachio: true,
                    icon: Icons.qr_code_scanner_rounded,
                    label: 'اسکن کد QR یک‌بارمصرف',
                    onPressed: _openActivationWizard,
                  ),
                ],
              ],
            ),
          ),
        ]

        // =====================================================================
        // STATE C: ACTIVE / FROZEN / PIN LOCKED / EXPIRED
        // Displays the user's scanned physical card (in its scanned finish) + minimal controls
        // =====================================================================
        else ...<Widget>[
          Center(
            child: GestureDetector(
              onTap: () => setState(() => _isCardFlipped = !_isCardFlipped),
              child: _buildVerticalCardWidget(p),
            ),
          ),
          const SizedBox(height: 14),

          // Tactile Elevated Pill Bar (Flip Card + 1-Tap Copy PAN/CVV2)
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _cardPillButton(
                  p: p,
                  icon: Icons.flip_camera_android_rounded,
                  label: _isCardFlipped ? 'نمایش روی کارت' : 'مشاهده پشت کارت',
                  isHighlighted: true,
                  onTap: () => setState(() => _isCardFlipped = !_isCardFlipped),
                ),
                _cardPillButton(
                  p: p,
                  icon: _copiedField == 'pan' ? Icons.check_rounded : Icons.copy_rounded,
                  label: _copiedField == 'pan' ? 'شماره کپی شد ✓' : 'کپی شماره کارت',
                  isHighlighted: _copiedField == 'pan',
                  onTap: () => _copyFieldWithAutoClear('pan', _cardNumber),
                ),
                if (_isCardFlipped && _showSensitiveInfo)
                  _cardPillButton(
                    p: p,
                    icon: _copiedField == 'cvv2' ? Icons.check_rounded : Icons.copy_rounded,
                    label: _copiedField == 'cvv2' ? 'CVV2 کپی شد ✓' : 'کپی CVV2',
                    isHighlighted: _copiedField == 'cvv2',
                    onTap: () => _copyFieldWithAutoClear(
                      'cvv2',
                      _validator.deriveCvv2(_cardNumber, expiryYyMm: _expiryYyMm),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_status == CardLifecycleStatus.pinLocked) ...<Widget>[
            PBankSurfaceCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 20,
              onTap: () => _requireSecurityVerification(
                actionLabelDari: 'تعیین رمز اول جدید',
                onVerified: () => _openActivationWizard(pinOnly: true),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.lock_reset_rounded, size: 22, color: p.dangerRed),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'رمز کارت به دلیل ۳ اشتباه قفل شد · برای تعیین رمز جدید بزنید',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.dangerRed,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_left_rounded, size: 18, color: p.dangerRed),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_status == CardLifecycleStatus.expired) ...<Widget>[
            PBankSurfaceCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 20,
              onTap: () => _openActivationWizard(isReplacing: true),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.event_busy_rounded, size: 22, color: Color(0xFFD97706)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'تاریخ اعتبار کارت به پایان رسیده · برای تمدید فوری بزنید',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_left_rounded, size: 18, color: Color(0xFFD97706)),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // 4 Symmetric Bento Quick Action Tiles
          Row(
            children: <Widget>[
              _quickCircleAction(
                p: p,
                icon: _showSensitiveInfo
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                label: _showSensitiveInfo ? 'پوشاندن ارقام' : 'نمایش ارقام',
                isActive: !_showSensitiveInfo,
                onTap: _toggleSensitiveReveal,
              ),
              const SizedBox(width: 8),
              _quickCircleAction(
                p: p,
                icon: _isFrozen ? Icons.lock_open_rounded : Icons.ac_unit_rounded,
                label: _isFrozen ? 'باز کردن قفل' : 'مسدود موقت',
                dangerFill: _isFrozen,
                onTap: () {
                  if (_status == CardLifecycleStatus.expired) {
                    setState(
                      () => _statusNotice = 'این کارت منقضی شده است؛ لطفاً کارت جدید جایگزین کنید.',
                    );
                    return;
                  }
                  setState(() {
                    _statusNotice = null;
                    _status = _isFrozen ? CardLifecycleStatus.active : CardLifecycleStatus.frozen;
                    if (_isFrozen) {
                      _dynamicOtp = null;
                      _otpSeconds = 0;
                      _otpTimer?.cancel();
                    }
                  });
                  _syncParent();
                },
              ),
              const SizedBox(width: 8),
              _quickCircleAction(
                p: p,
                icon: Icons.vpn_key_outlined,
                label: 'تغییر رمز',
                onTap: () {
                  if (_status == CardLifecycleStatus.expired) {
                    setState(
                      () => _statusNotice = 'امکان تغییر رمز روی کارت منقضی‌شده وجود ندارد.',
                    );
                    return;
                  }
                  _requireSecurityVerification(
                    actionLabelDari: 'تغییر آنلاین رمز اول کارت',
                    onVerified: () => _openActivationWizard(pinOnly: true),
                  );
                },
              ),
              const SizedBox(width: 8),
              _quickCircleAction(
                p: p,
                icon: Icons.verified_user_outlined,
                label: 'کد 3DS',
                pistachioFill: _dynamicOtp != null,
                onTap: _triggerPurchaseCode,
              ),
            ],
          ),

          if (_dynamicOtp != null) ...<Widget>[
            const SizedBox(height: 12),
            PBankSurfaceCard(
              borderRadius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'کد تأیید خرید اینترنتی (${AfghanDariFormatters.toDariDigits(_otpSeconds.toString())} ثانیه)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            _dynamicOtp!,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.2,
                              color: p.pistachioInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'کپی شد ✓',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: p.pistachioInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // 3-Tab Segmented Switcher (`تنظیمات` | `سقف‌ها` | `تراکنش‌ها`)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: <(String id, String label)>[
                ('controls', 'تنظیمات'),
                ('limits', 'سقف‌ها'),
                ('history', 'تراکنش‌ها'),
              ].map(((String, String) tab) {
                final active = _activeSubTab == tab.$1;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _activeSubTab = tab.$1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active ? p.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: active ? Border.all(color: p.border) : null,
                        boxShadow: active
                            ? const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x0A0B150E),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        tab.$2,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.8,
                          fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                          color: active ? p.textPrimary : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          if (_activeSubTab == 'controls') ...<Widget>[
            _channelSwitchRow(
              p: p,
              icon: Icons.point_of_sale_outlined,
              title: 'خرید فروشگاهی (POS)',
              subtitle: 'پرداخت در تمام دستگاه‌های کارت‌خوان فروشگاهی',
              value: _posNfcEnabled,
              onChanged: _status == CardLifecycleStatus.expired
                  ? null
                  : (bool v) {
                      setState(() => _posNfcEnabled = v);
                      _syncParent();
                    },
            ),
            const SizedBox(height: 10),
            _channelSwitchRow(
              p: p,
              icon: Icons.contactless_outlined,
              title: 'پرداخت بی‌سیم بدون رمز (NFC)',
              subtitle: 'پرداخت تماسی سریع تا سقف ۲,۰۰۰ افغانی',
              value: _nfcTapEnabled,
              onChanged: _status == CardLifecycleStatus.expired
                  ? null
                  : (bool v) {
                      setState(() => _nfcTapEnabled = v);
                      _syncParent();
                    },
            ),
            const SizedBox(height: 10),
            _channelSwitchRow(
              p: p,
              icon: Icons.language_rounded,
              title: 'خرید اینترنتی (درگاه‌های آنلاین)',
              subtitle: 'پرداخت آنلاین با کد تأیید یک‌بارمصرف (3DS)',
              value: _onlineEnabled,
              onChanged: _status == CardLifecycleStatus.expired
                  ? null
                  : (bool v) {
                      setState(() => _onlineEnabled = v);
                      _syncParent();
                    },
            ),
            const SizedBox(height: 10),
            _channelSwitchRow(
              p: p,
              icon: Icons.account_balance_outlined,
              title: 'برداشت نقدی از خودپرداز (ATM)',
              subtitle: 'دریافت وجه نقد از تمام خودپردازهای کشور',
              value: _atmEnabled,
              onChanged: _status == CardLifecycleStatus.expired
                  ? null
                  : (bool v) {
                      setState(() => _atmEnabled = v);
                      _syncParent();
                    },
            ),
            const SizedBox(height: 12),
            PBankSurfaceCard(
              borderRadius: 24,
              child: Column(
                children: <Widget>[
                  _menuRow(
                    p: p,
                    icon: Icons.qr_code_scanner_rounded,
                    title: 'تعویض یا تمدید با کارت جدید',
                    subtitle: widget.isPremium
                        ? 'رایگان (مزایای پریمیوم) · ابطال خودکار کارت قبلی'
                        : 'کارمزد صدور مجدد ۲۵۰ افغانی · ابطال خودکار کارت قبلی',
                    onTap: () => _openActivationWizard(isReplacing: true),
                  ),
                  Divider(height: 1, indent: 64, color: p.border),
                  _menuRow(
                    p: p,
                    icon: Icons.block_rounded,
                    title: 'مسدودسازی دائم کارت (مفقودی یا سرقت)',
                    subtitle: 'ابطال فوری و همیشگی کارت در شبکه AfPay',
                    isDanger: true,
                    onTap: () => _requireSecurityVerification(
                      actionLabelDari: 'غیرفعال‌سازی دائم کارت',
                      onVerified: _openPermanentCloseSheet,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_activeSubTab == 'limits') ...<Widget>[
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
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final lim in <(String, String, double)>[
                    (
                      'برداشت نقدی روزانه (ATM)',
                      '${AfghanDariFormatters.formatWebAfn(widget.atmSpentTodayAfn.clamp(0, _atmDailyStepK * 1000))} از ${AfghanDariFormatters.formatWebAfn(_atmDailyStepK * 1000)} ؋',
                      (widget.atmSpentTodayAfn / (_atmDailyStepK * 1000)).clamp(0.0, 1.0),
                    ),
                    (
                      'خرید فروشگاهی روزانه (POS)',
                      '${AfghanDariFormatters.formatWebAfn(widget.posSpentTodayAfn.clamp(0, _posDailyStepK * 1000))} از ${AfghanDariFormatters.formatWebAfn(_posDailyStepK * 1000)} ؋',
                      (widget.posSpentTodayAfn / (_posDailyStepK * 1000)).clamp(0.0, 1.0),
                    ),
                    (
                      'خرید اینترنتی روزانه (3DS)',
                      '${AfghanDariFormatters.formatWebAfn(widget.onlineSpentTodayAfn.clamp(0, _onlineDailyStepK * 1000))} از ${AfghanDariFormatters.formatWebAfn(_onlineDailyStepK * 1000)} ؋',
                      (widget.onlineSpentTodayAfn / (_onlineDailyStepK * 1000)).clamp(0.0, 1.0),
                    ),
                    (
                      'سقف کل گردش ماهانه',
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
                              minHeight: 6,
                              backgroundColor: p.subtle,
                              valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Divider(height: 20, color: p.border),
                  _limitStepSelector(
                    p: p,
                    title: 'تنظیم سقف روزانه برداشت خودپرداز (ATM):',
                    steps: const <int>[10, 25, 35, 50],
                    selected: _atmDailyStepK,
                    onSelect: (int step) {
                      setState(() => _atmDailyStepK = step);
                      _syncParent();
                    },
                  ),
                  const SizedBox(height: 14),
                  _limitStepSelector(
                    p: p,
                    title: 'تنظیم سقف روزانه خرید فروشگاهی (POS):',
                    steps: const <int>[25, 50, 100, 150],
                    selected: _posDailyStepK,
                    onSelect: (int step) {
                      setState(() => _posDailyStepK = step);
                      _syncParent();
                    },
                  ),
                  const SizedBox(height: 14),
                  _limitStepSelector(
                    p: p,
                    title: 'تنظیم سقف روزانه خرید اینترنتی (3DS):',
                    steps: const <int>[25, 50, 100, 150],
                    selected: _onlineDailyStepK,
                    onSelect: (int step) {
                      setState(() => _onlineDailyStepK = step);
                      _syncParent();
                    },
                  ),
                ],
              ),
            ),
          ] else ...<Widget>[
            // Dedicated Card Transactions & 1-Tap Dispute/Refund Tab
            PBankSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(18),
              child: widget.cardTransactions.isEmpty
                  ? Column(
                      children: <Widget>[
                        const SizedBox(height: 6),
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: p.pistachioSoft,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(
                            Icons.receipt_long_outlined,
                            size: 26,
                            color: p.pistachioInk,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'هنوز تراکنش کارتی ثبت نشده است',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13.8,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'پرداخت‌های فروشگاهی، اینترنتی و خودپرداز این کارت به همراه امکان پیگیری آنلاین مغایرت در اینجا نمایش داده می‌شوند.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            height: 1.55,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    )
                  : Column(
                      children: <Widget>[
                        for (var i = 0; i < widget.cardTransactions.length; i++) ...<Widget>[
                          if (i > 0) Divider(height: 18, color: p.border),
                          Builder(
                            builder: (BuildContext _) {
                              final tx = widget.cardTransactions[i];
                              final isDisputed = widget.disputedCardTxIds.contains(tx.id);
                              final canDispute = tx.category == 'card_payment' && !isDisputed;
                              return Row(
                                children: <Widget>[
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: tx.isInbound ? p.pistachioSoft : p.subtle,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      tx.isInbound
                                          ? Icons.replay_rounded
                                          : Icons.credit_card_rounded,
                                      size: 18,
                                      color: tx.isInbound ? p.pistachioInk : p.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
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
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${tx.counterpartyAlias} · ${tx.referenceCode}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 11,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      Text(
                                        '${tx.isInbound ? '+' : '-'}${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} ؋',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: tx.isInbound ? p.pistachioInk : p.textPrimary,
                                        ),
                                      ),
                                      if (canDispute)
                                        GestureDetector(
                                          onTap: () => _openDisputeSheet(tx),
                                          child: Text(
                                            'پیگیری مغایرت',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: p.pistachioInk,
                                            ),
                                          ),
                                        )
                                      else if (isDisputed)
                                        Text(
                                          'بازگشت وجه ✓',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: p.pistachioInk,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _cardPillButton({
    required PBankPalette p,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isHighlighted = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isHighlighted ? p.pistachioSoft : p.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isHighlighted ? p.pistachioInk.withValues(alpha: 0.32) : p.border,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x080B150E),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 15,
                color: isHighlighted ? p.pistachioInk : p.textPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isHighlighted ? p.pistachioInk : p.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _channelSwitchRow({
    required PBankPalette p,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final enabled = onChanged != null;
    return PBankSurfaceCard(
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      onTap: !enabled
          ? null
          : () {
              HapticFeedback.selectionClick();
              onChanged(!value);
            },
      child: Row(
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: value ? p.pistachioSoft : p.subtle,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: value ? p.pistachioInk.withValues(alpha: 0.25) : p.border,
              ),
            ),
            child: Icon(
              icon,
              size: 20,
              color: value ? p.pistachioInk : p.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        title,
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
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: value ? p.pistachioSoft : p.subtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        value ? 'فعال' : 'خاموش',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: value ? p.pistachioInk : p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 11.4,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _buildLuxuryToggleSwitch(p: p, value: value, enabled: enabled),
        ],
      ),
    );
  }

  Widget _buildLuxuryToggleSwitch({
    required PBankPalette p,
    required bool value,
    required bool enabled,
  }) {
    final trackBg = value
        ? const Color(0xFFA3E063)
        : (p.isDark ? const Color(0xFF222A25) : const Color(0xFFE4E9E5));
    final thumbBg = value
        ? const Color(0xFF0B1F0E)
        : (p.isDark ? const Color(0xFF8A968E) : Colors.white);
    final iconColor = value
        ? const Color(0xFFA6EE76)
        : (p.isDark ? const Color(0xFF18201B) : const Color(0xFF8A968E));

    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: 50,
        height: 28,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: trackBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: value ? const Color(0xFF72C236) : p.border,
          ),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          alignment: value ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: thumbBg,
              shape: BoxShape.circle,
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Icon(
              value ? Icons.check_rounded : Icons.close_rounded,
              size: 12,
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickCircleAction({
    required PBankPalette p,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool dangerFill = false,
    bool pistachioFill = false,
    bool isActive = false,
  }) {
    final badgeBg = dangerFill
        ? const Color(0xFFEF4444)
        : pistachioFill
            ? p.pistachioFill
            : isActive
                ? p.pistachioInk
                : p.pistachioSoft;
    final badgeFg = dangerFill
        ? Colors.white
        : pistachioFill
            ? p.pistachioOnFill
            : isActive
                ? Colors.white
                : p.pistachioInk;
    final tileBorder = dangerFill
        ? const Color(0xFFEF4444).withValues(alpha: 0.45)
        : (pistachioFill || isActive)
            ? p.pistachioInk.withValues(alpha: 0.35)
            : p.border;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: tileBorder),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x070B150E),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(icon, size: 20, color: badgeFg),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                    color: dangerFill ? const Color(0xFFDC2626) : p.textPrimary,
                  ),
                ),
              ],
            ),
          ),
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
    bool isDanger = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isDanger ? p.dangerRed.withValues(alpha: 0.12) : p.pistachioSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 19, color: isDanger ? p.dangerRed : p.pistachioInk),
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
                      color: isDanger ? p.dangerRed : p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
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
            Icon(
              Icons.chevron_left_rounded,
              size: 18,
              color: isDanger ? p.dangerRed : p.textTertiary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _limitStepSelector({
    required PBankPalette p,
    required String title,
    required List<int> steps,
    required int selected,
    required ValueChanged<int> onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            for (var i = 0; i < steps.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  onTap: () => onSelect(steps[i]),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected == steps[i] ? p.pistachioFill : p.subtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected == steps[i]
                            ? p.pistachioInk.withValues(alpha: 0.45)
                            : p.border,
                      ),
                    ),
                    child: Text(
                      '${AfghanDariFormatters.toDariDigits(steps[i].toString())} هزار',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.8,
                        fontWeight: FontWeight.w800,
                        color: selected == steps[i] ? p.pistachioOnFill : p.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _ScannerCornerFramePainter extends CustomPainter {
  const _ScannerCornerFramePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const inset = 14.0;
    const len = 24.0;

    // Top-left
    canvas.drawLine(const Offset(inset, inset + len), const Offset(inset, inset), paint);
    canvas.drawLine(const Offset(inset, inset), const Offset(inset + len, inset), paint);
    // Top-right
    canvas.drawLine(
      Offset(size.width - inset - len, inset),
      Offset(size.width - inset, inset),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - inset, inset),
      Offset(size.width - inset, inset + len),
      paint,
    );
    // Bottom-left
    canvas.drawLine(
      Offset(inset, size.height - inset - len),
      Offset(inset, size.height - inset),
      paint,
    );
    canvas.drawLine(
      Offset(inset, size.height - inset),
      Offset(inset + len, size.height - inset),
      paint,
    );
    // Bottom-right
    canvas.drawLine(
      Offset(size.width - inset - len, size.height - inset),
      Offset(size.width - inset, size.height - inset),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - inset, size.height - inset - len),
      Offset(size.width - inset, size.height - inset),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerCornerFramePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Precision metallic EMV Smart Chip micro-groove painter for the physical card front face.
class _EmvSmartChipPainter extends CustomPainter {
  const _EmvSmartChipPainter({required this.lineColor});

  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.85
      ..style = PaintingStyle.stroke;

    final w = size.width;
    final h = size.height;

    // Central rounded die pad
    final centerRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.5), width: w * 0.36, height: h * 0.58),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(centerRect, paint);

    // Horizontal contact splits on left & right wings
    canvas.drawLine(Offset(0, h * 0.34), Offset(w * 0.32, h * 0.34), paint);
    canvas.drawLine(Offset(0, h * 0.66), Offset(w * 0.32, h * 0.66), paint);
    canvas.drawLine(Offset(w * 0.68, h * 0.34), Offset(w, h * 0.34), paint);
    canvas.drawLine(Offset(w * 0.68, h * 0.66), Offset(w, h * 0.66), paint);
  }

  @override
  bool shouldRepaint(covariant _EmvSmartChipPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}

/// Precision 4-arc EMV Contactless Wave indicator on the top-right of the card front.
class _ContactlessWavePainter extends CustomPainter {
  const _ContactlessWavePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.55
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final origin = Offset(size.width * 0.18, size.height * 0.5);
    for (var i = 1; i <= 4; i++) {
      final r = i * 3.1;
      canvas.drawArc(
        Rect.fromCircle(center: origin, radius: r),
        -math.pi / 3.2,
        (2 * math.pi) / 3.2,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ContactlessWavePainter oldDelegate) =>
      oldDelegate.color != color;
}
