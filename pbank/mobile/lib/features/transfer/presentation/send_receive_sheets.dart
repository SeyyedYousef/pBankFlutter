import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/security/native_security_bridge.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../../premium/domain/premium_plan_usecase.dart';
import '../domain/transfer_usecase.dart';

/// 2026 Flagship Single-Canvas Send Money Flow matching Quiet Luxury Neo-Banking Reference:
/// Header (Back | ارسال پول | QR Scan) -> Send-To Card -> Monumental Centered Amount Card
/// (with blinking emerald cursor, availability/edge-case pill, Deep Forest Obsidian preset pills) ->
/// Optional Note Field -> Instant Zero-Fee Trust Line -> Interactive RTL Slide-to-Send Bar ->
/// Official Receipt with 10-Second Live Undo Countdown.
class SendMoneySheet extends StatefulWidget {
  const SendMoneySheet({
    super.key,
    required this.wallet,
    required this.onSubmitted,
    this.beneficiaries = const <BeneficiaryEntity>[],
    this.initialRecipient,
    this.onUndoSubmittedTx,
    this.onAddContact,
    this.onBoostBeneficiaryToFirst,
    this.onOpenTopUp,
    this.premiumSettings = const PremiumSettingsEntity(),
    this.hidePhoneInReceipts = false,
    this.onSubmittedWithEnvelope,
  });

  final WalletAccountEntity wallet;
  final void Function(int amountAfn, String recipientName, String recipientAlias, String memo)
      onSubmitted;
  final void Function(
    int amountAfn,
    String recipientName,
    String recipientAlias,
    String memo,
    String? giftEnvelopeId,
    String? giftNoteDari,
  )? onSubmittedWithEnvelope;
  final List<BeneficiaryEntity> beneficiaries;
  final BeneficiaryEntity? initialRecipient;
  final ValueChanged<String>? onUndoSubmittedTx;
  final void Function(String nameDari, String phone)? onAddContact;
  final ValueChanged<String>? onBoostBeneficiaryToFirst;
  final VoidCallback? onOpenTopUp;
  final PremiumSettingsEntity premiumSettings;
  final bool hidePhoneInReceipts;

  @override
  State<SendMoneySheet> createState() => _SendMoneySheetState();
}

class _SendMoneySheetState extends State<SendMoneySheet> with SingleTickerProviderStateMixin {
  final TextEditingController _memoCtrl = TextEditingController();
  final TextEditingController _inlineRecipientCtrl = TextEditingController();
  final ValidateP2PTransferUseCase _validator = const ValidateP2PTransferUseCase();

  late final AnimationController _cursorCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  )..repeat(reverse: true);

  late String _recipientId;
  late String _recipientName;
  late String _recipientHandle;
  late String _recipientSubtitle;
  String? _recipientAvatar;
  bool _recipientVerified = true;

  String _amountStr = '250';
  String? _inlineNoticeDari;
  bool _isSending = false;
  bool _showReceipt = false;

  Timer? _undoTimer;
  int _undoSecondsLeft = 0;
  bool _isTransferUndone = false;
  bool _copiedRef = false;
  bool _copiedShare = false;
  String _receiptReference = 'PB-849201';
  int _sentAmountAfn = 0;
  String _sentMemo = '';
  String? _selectedGiftEnvelopeId;

  static const List<int> _quickPresets = <int>[100, 250, 500, 1000];
  static const List<(String, String, String)> _quickFaceDefaults = <(String, String, String)>[
    ('احمد ولی قاسمی', '0799 241 890', 'assets/avatars/contact-ahmad.jpg'),
    ('مریم رحیمی', '0788 412 055', 'assets/avatars/contact-maryam.jpg'),
    ('نصیر احمدی', '0700 631 420', 'assets/avatars/contact-nasir.jpg'),
    ('فرهاد نادری', '0774 190 822', 'assets/avatars/contact-farhad.jpg'),
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialRecipient;
    if (initial != null) {
      _applyRecipientEntity(initial, notify: false);
    } else {
      _recipientId = '';
      _recipientName = '';
      _recipientHandle = '';
      _recipientSubtitle = '';
      _recipientAvatar = null;
      _recipientVerified = false;
    }
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    _cursorCtrl.dispose();
    _memoCtrl.dispose();
    _inlineRecipientCtrl.dispose();
    super.dispose();
  }

  int get _amountNum => int.tryParse(_amountStr) ?? 0;

  bool get _hasRecipient => _recipientName.trim().isNotEmpty && _recipientHandle.trim().isNotEmpty;

  String _formatMaskedAccount(BeneficiaryEntity b) {
    final cleanDigits = AfghanDariFormatters.toEnglishDigits(b.phone).replaceAll(RegExp(r'\D'), '');
    if (cleanDigits.length >= 4) {
      final tail = AfghanDariFormatters.toDariDigits(
        cleanDigits.substring(cleanDigits.length - 4),
      );
      return 'حساب پی‌بانک · •••• $tail';
    }
    if (b.username != null && b.username!.isNotEmpty) {
      return '@${b.username!.replaceFirst('@', '')}';
    }
    return 'حساب تأییدشده پی‌بانک';
  }

  void _applyRecipientEntity(BeneficiaryEntity c, {bool notify = true}) {
    void assign() {
      _recipientId = c.id;
      _recipientName = c.nameDari;
      _recipientHandle = c.username != null && c.username!.isNotEmpty
          ? '@${c.username!.replaceFirst('@', '')}'
          : c.phone;
      _recipientSubtitle = _formatMaskedAccount(c);
      _recipientAvatar = c.avatarAsset;
      _recipientVerified = c.isPBankMember;
      _inlineNoticeDari = null;
    }

    if (notify) {
      widget.onBoostBeneficiaryToFirst?.call(c.id);
      setState(assign);
    } else {
      assign();
    }
  }

  void _applyCustomRecipient({
    required String name,
    required String handle,
    required String subtitle,
  }) {
    setState(() {
      _recipientId = 'custom_$handle';
      _recipientName = name;
      _recipientHandle = handle;
      _recipientSubtitle = subtitle;
      _recipientAvatar = null;
      _recipientVerified = true;
      _inlineNoticeDari = null;
    });
  }

  ({bool matched, String displayLabel, String badge, String suggestedName}) _resolveSmartQuery(
    String raw,
  ) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return (matched: false, displayLabel: '', badge: '', suggestedName: '');
    }
    final ascii = AfghanDariFormatters.toEnglishDigits(trimmed);
    if (ascii.startsWith('@') && ascii.length >= 4) {
      final clean = ascii.substring(1).replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '').toLowerCase();
      if (clean.length >= 3) {
        return (
          matched: true,
          displayLabel: '@$clean',
          badge: 'شناسه رسمی پی‌بانک تأیید شد ✓',
          suggestedName: 'کاربر پی‌بانک (@$clean)',
        );
      }
    }
    final alnum = ascii.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    if ((alnum.startsWith('AF') && alnum.length >= 10) ||
        (alnum.startsWith('9704') && RegExp(r'^\d{12,16}$').hasMatch(alnum))) {
      final label = '${alnum.substring(0, 4)} •••• ${alnum.substring(alnum.length - 4)}';
      return (
        matched: true,
        displayLabel: label,
        badge: 'حساب بانکی / کارت اف‌پی متصل به پی‌بانک ✓',
        suggestedName: 'حساب رسمی ($label)',
      );
    }
    final digits = ascii.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 9 && digits.length <= 12) {
      final norm = digits.startsWith('93') && digits.length >= 11
          ? '0${digits.substring(2, 11)}'
          : (digits.startsWith('7') && digits.length == 9
              ? '0$digits'
              : digits.substring(0, digits.length.clamp(0, 10)));
      if (RegExp(r'^07\d{8}$').hasMatch(norm)) {
        final formattedFa = AfghanDariFormatters.toDariDigits(
          '${norm.substring(0, 4)} ${norm.substring(4, 7)} ${norm.substring(7, 10)}',
        );
        return (
          matched: true,
          displayLabel: formattedFa,
          badge: 'شماره معتبر · حساب فعال پی‌بانک ✓',
          suggestedName: 'کاربر پی‌بانک ($formattedFa)',
        );
      }
    }
    return (matched: false, displayLabel: '', badge: '', suggestedName: '');
  }

  CoPRiskAssessment? _evaluateCoPRisk() {
    if (!_hasRecipient) return null;
    final trusted = widget.beneficiaries
        .map(
          (BeneficiaryEntity b) => (b.nameDari, b.username ?? '', b.phone),
        )
        .toList();
    return CoPFraudShieldEngine.evaluateTransfer(
      typedHandleOrPhone: _recipientHandle,
      amountAfn: _amountNum,
      walletBalanceAfn: widget.wallet.balanceAfn,
      trustedContacts: trusted,
    );
  }

  ({
    bool canSend,
    String? disabledLabel,
    bool isInsufficient,
    bool needsRecipient,
    bool needsAmount,
  }) _resolveSendEligibility() {
    if (!_hasRecipient) {
      return (
        canSend: false,
        disabledLabel: 'ابتدا گیرنده را انتخاب کنید',
        isInsufficient: false,
        needsRecipient: true,
        needsAmount: false,
      );
    }
    if (_amountNum <= 0) {
      return (
        canSend: false,
        disabledLabel: 'مبلغ انتقال را وارد کنید',
        isInsufficient: false,
        needsRecipient: false,
        needsAmount: true,
      );
    }
    if (_amountNum < 10) {
      return (
        canSend: false,
        disabledLabel: 'حداقل مبلغ انتقال ۱۰ افغانی است',
        isInsufficient: false,
        needsRecipient: false,
        needsAmount: true,
      );
    }
    if (_amountNum > widget.wallet.balanceAfn) {
      return (
        canSend: false,
        disabledLabel: widget.onOpenTopUp != null
            ? 'موجودی کافی نیست · شارژ سریع حساب'
            : 'موجودی حساب برای این انتقال کافی نیست',
        isInsufficient: true,
        needsRecipient: false,
        needsAmount: false,
      );
    }
    final verdict = _validator.execute(
      sender: widget.wallet,
      recipientHandleOrPhone: _recipientHandle,
      amountAfn: _amountNum,
    );
    if (!verdict.isValid) {
      return (
        canSend: false,
        disabledLabel: verdict.errorDari ?? 'انتقال مجاز نیست',
        isInsufficient: false,
        needsRecipient: false,
        needsAmount: false,
      );
    }
    return (
      canSend: true,
      disabledLabel: null,
      isInsufficient: false,
      needsRecipient: false,
      needsAmount: false,
    );
  }

  void _openPreSendConfirmationSheet() {
    if (_isSending) return;
    final eligibility = _resolveSendEligibility();
    if (!eligibility.canSend) {
      setState(() => _inlineNoticeDari = eligibility.disabledLabel);
      return;
    }

    unawaited(NativeSecurityBridge.instance.triggerHaptic('selection'));
    final draftMemo = _memoCtrl.text.trim();
    final remainingBalance = (widget.wallet.balanceAfn - _amountNum).clamp(0, 999999999);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        final p = PBankPalette.of(sheetCtx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 42,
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
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: p.pistachioSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.verified_user_outlined,
                                size: 19,
                                color: p.pistachioInk,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                'بررسی و تأیید نهایی انتقال',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      PBankCircleIconButton(
                        size: 38,
                        backgroundColor: p.subtle,
                        onTap: () => Navigator.of(sheetCtx).pop(),
                        child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Hero Amount Preview Box
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                    decoration: BoxDecoration(
                      color: p.pistachioSoft.withValues(alpha: p.isDark ? 0.55 : 0.72),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: p.pistachioInk.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Column(
                      children: <Widget>[
                        Text(
                          'مبلغ قابل پرداخت',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${AfghanDariFormatters.formatWebAfn(_amountNum)} افغانی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${AfghanDariFormatters.numberToDariWords(_amountNum)} افغانی',
                          textAlign: TextAlign.center,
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

                  // Summary Details Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: p.border.withValues(alpha: 0.75)),
                    ),
                    child: Column(
                      children: <Widget>[
                        _confirmSummaryRow(
                          p: p,
                          label: 'گیرنده وجه',
                          value: _recipientName,
                          highlight: true,
                        ),
                        Divider(height: 18, color: p.border),
                        _confirmSummaryRow(
                          p: p,
                          label: 'شناسه / شماره مقصد',
                          value: _recipientHandle,
                          ltr: true,
                        ),
                        Divider(height: 18, color: p.border),
                        _confirmSummaryRow(
                          p: p,
                          label: 'کارمزد انتقال',
                          value: '۰ افغانی (رایگان)',
                          green: true,
                        ),
                        Divider(height: 18, color: p.border),
                        _confirmSummaryRow(
                          p: p,
                          label: 'موجودی پس از انتقال',
                          value: '${AfghanDariFormatters.formatWebAfn(remainingBalance)} افغانی',
                        ),
                        if (draftMemo.isNotEmpty) ...<Widget>[
                          Divider(height: 18, color: p.border),
                          _confirmSummaryRow(
                            p: p,
                            label: 'یادداشت',
                            value: draftMemo,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.wallet.isPremium) ...<Widget>[
                    const SizedBox(height: 12),
                    StatefulBuilder(
                      builder: (BuildContext _, StateSetter setEnvState) {
                        final visuals = PremiumReceiptThemeVisuals.of(
                          widget.premiumSettings.receiptThemeId,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  Icons.card_giftcard_rounded,
                                  size: 15,
                                  color: p.isDark ? visuals.accentColor : p.pistachioInk,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'پاکت هدیه دیجیتال (ویژه پریمیوم)',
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
                                  for (final item in <(String?, String)>[
                                    (null, 'رسید رسمی'),
                                    for (final env in PremiumCatalog.giftEnvelopes)
                                      (env.id, env.shortLabelDari),
                                  ]) ...<Widget>[
                                    if (item.$1 != null) const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setEnvState(() => _selectedGiftEnvelopeId = item.$1);
                                        setState(() => _selectedGiftEnvelopeId = item.$1);
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _selectedGiftEnvelopeId == item.$1
                                              ? p.pistachioFill
                                              : p.subtle,
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(
                                            color: _selectedGiftEnvelopeId == item.$1
                                                ? p.pistachioFill
                                                : p.border,
                                          ),
                                        ),
                                        child: Text(
                                          item.$2,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: _selectedGiftEnvelopeId == item.$1
                                                ? p.pistachioOnFill
                                                : p.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 18),

                  Row(
                    children: <Widget>[
                      Expanded(
                        flex: 4,
                        child: PBankPrimaryPillButton(
                          height: 52,
                          usePistachio: false,
                          label: 'ویرایش',
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 7,
                        child: PBankPrimaryPillButton(
                          key: const Key('pbank_confirm_final_send_btn'),
                          height: 52,
                          usePistachio: true,
                          icon: Icons.check_circle_outline_rounded,
                          label: 'تأیید و ارسال نهایی',
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            _confirmAndSend();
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
  }

  Widget _confirmSummaryRow({
    required PBankPalette p,
    required String label,
    required String value,
    bool ltr = false,
    bool green = false,
    bool highlight = false,
  }) {
    final valWidget = Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: ltr ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: highlight ? 14 : 13,
        fontWeight: FontWeight.w800,
        color: green ? p.pistachioInk : p.textPrimary,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: ltr
              ? Directionality(textDirection: TextDirection.ltr, child: valWidget)
              : valWidget,
        ),
      ],
    );
  }

  void _confirmAndSend() {
    if (_isSending) return;
    final eligibility = _resolveSendEligibility();
    if (!eligibility.canSend) {
      setState(() => _inlineNoticeDari = eligibility.disabledLabel);
      return;
    }

    unawaited(NativeSecurityBridge.instance.triggerHaptic('success'));

    final refNum = (DateTime.now().millisecondsSinceEpoch % 900000) + 100000;
    _receiptReference = 'PB-$refNum';
    _sentAmountAfn = _amountNum;
    _sentMemo = _memoCtrl.text.trim();

    if (widget.onSubmittedWithEnvelope != null) {
      final envMeta = PremiumCatalog.resolveEnvelope(_selectedGiftEnvelopeId);
      widget.onSubmittedWithEnvelope!(
        _sentAmountAfn,
        _recipientName,
        _recipientHandle,
        _sentMemo,
        _selectedGiftEnvelopeId,
        envMeta != null && _sentMemo.isNotEmpty ? _sentMemo : envMeta?.defaultGreetingDari,
      );
    } else {
      widget.onSubmitted(
        _sentAmountAfn,
        _recipientName,
        _recipientHandle,
        _sentMemo,
      );
    }

    if (!mounted) return;
    setState(() {
      _isSending = false;
      _showReceipt = true;
      _isTransferUndone = false;
      _undoSecondsLeft = ValidateP2PTransferUseCase.universalUndoWindowSeconds;
    });

    _undoTimer?.cancel();
    _undoTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_undoSecondsLeft <= 1) {
        t.cancel();
        setState(() => _undoSecondsLeft = 0);
      } else {
        setState(() => _undoSecondsLeft -= 1);
      }
    });
  }

  void _openAmountKeypadSheet() {
    var draftStr = _amountStr;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        final activeChipBg = p.isDark ? p.pistachioFill : const Color(0xFF0F2916);
        final activeChipFg = p.isDark ? p.pistachioOnFill : Colors.white;
        return StatefulBuilder(
          builder: (BuildContext sheetCtx, StateSetter setModalState) {
            final draftVal = int.tryParse(draftStr) ?? 0;
            final exceeds = draftVal > widget.wallet.balanceAfn;

            void addDigit(String d) {
              final curr = draftStr == '0' ? '' : draftStr;
              if (curr.length >= 7) return;
              setModalState(() => draftStr = '$curr$d');
            }

            void backspace() {
              if (draftStr.isEmpty || draftStr == '0') return;
              setModalState(
                () => draftStr = draftStr.length <= 1
                    ? '0'
                    : draftStr.substring(0, draftStr.length - 1),
              );
            }

            return Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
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
                            'وارد کردن مبلغ دلخواه',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          if (widget.wallet.balanceAfn > 0)
                            GestureDetector(
                              onTap: () => setModalState(
                                () => draftStr = widget.wallet.balanceAfn.toString(),
                              ),
                              child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: p.pistachioSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'کل موجودی (${AfghanDariFormatters.formatWebAfn(widget.wallet.balanceAfn)})',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: p.pistachioInk,
                                  ),
                                ),
                              ),
                            )
                          else
                            PBankCircleIconButton(
                              size: 40,
                              backgroundColor: p.subtle,
                              onTap: () => Navigator.of(sheetCtx).pop(),
                              child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: <Widget>[
                              Text(
                                '؋',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  color: p.textTertiary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AfghanDariFormatters.formatWebAfn(draftVal),
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 40,
                                  fontWeight: FontWeight.w700,
                                  color: exceeds ? p.danger : p.textPrimary,
                                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        draftVal > 0
                            ? '${AfghanDariFormatters.numberToDariWords(draftVal)} افغانی'
                            : 'مبلغ را با کیبورد زیر وارد کنید',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: exceeds ? p.danger : p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          for (var i = 0; i < _quickPresets.length; i++) ...<Widget>[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setModalState(
                                  () => draftStr = _quickPresets[i].toString(),
                                ),
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: draftVal == _quickPresets[i] ? activeChipBg : p.subtle,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    AfghanDariFormatters.formatWebAfn(_quickPresets[i]),
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: draftVal == _quickPresets[i]
                                          ? activeChipFg
                                          : p.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      PBankNumericKeypad(
                        usePersianLabels: true,
                        frameless: true,
                        leftActionLabel: 'پاک',
                        onLeftAction: () => setModalState(() => draftStr = '0'),
                        onDigit: addDigit,
                        onBackspace: backspace,
                      ),
                      const SizedBox(height: 12),
                      PBankPrimaryPillButton(
                        height: 52,
                        usePistachio: true,
                        label: 'تأیید مبلغ · ${AfghanDariFormatters.formatWebAfn(draftVal)} افغانی',
                        onPressed: () {
                          setState(() {
                            _amountStr = draftStr.isEmpty ? '0' : draftStr;
                            _inlineNoticeDari = null;
                          });
                          Navigator.of(sheetCtx).pop();
                        },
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

  void _openQrLinkScannerSheet() {
    final linkCtrl = TextEditingController();
    String? feedback;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        return StatefulBuilder(
          builder: (BuildContext sheetCtx, StateSetter setModalState) {
            void parseAndApply(String raw) {
              final trimmed = raw.trim();
              if (trimmed.isEmpty) {
                setModalState(
                  () => feedback = 'لینک پرداخت یا شناسه @کاربری را وارد یا کپی کنید.',
                );
                return;
              }
              final uri = Uri.tryParse(trimmed);
              final toParam = uri?.queryParameters['to']?.trim();
              final amtParam = uri?.queryParameters['amount']?.trim();

              if (toParam != null && toParam.isNotEmpty) {
                final cleanHandle = toParam.startsWith('@') ? toParam : '@$toParam';
                final parsedAmt = int.tryParse(
                  AfghanDariFormatters.toEnglishDigits(amtParam ?? ''),
                );
                _applyCustomRecipient(
                  name: 'کاربر پی‌بانک ($cleanHandle)',
                  handle: cleanHandle,
                  subtitle: 'لینک پرداخت تأییدشده · $cleanHandle',
                );
                if (parsedAmt != null && parsedAmt >= 10) {
                  setState(() => _amountStr = parsedAmt.toString());
                }
                Navigator.of(sheetCtx).pop();
                return;
              }

              final smart = _resolveSmartQuery(trimmed);
              if (smart.matched) {
                _applyCustomRecipient(
                  name: smart.suggestedName,
                  handle: smart.displayLabel,
                  subtitle: smart.badge,
                );
                Navigator.of(sheetCtx).pop();
                return;
              }
              setModalState(
                () => feedback =
                    'فرمت کد یا لینک پرداخت معتبر نیست. مثال: pay.pbank.af/send?to=@ahmad&amount=500',
              );
            }

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(top: BorderSide(color: p.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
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
                            Row(
                              children: <Widget>[
                                ScannerViewfinderIconSvg(size: 20, color: p.pistachioInk),
                                const SizedBox(width: 8),
                                Text(
                                  'اسکن کد QR یا لینک پرداخت',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 15.5,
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
                              child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          height: 136,
                          decoration: BoxDecoration(
                            color: const Color(0xFF101512),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: p.border),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              const SizedBox(
                                width: 96,
                                height: 96,
                                child: Stack(
                                  children: <Widget>[
                                    Positioned(
                                      top: 0,
                                      right: 0,
                                      child: _ScannerCornerBracket(top: true, right: true),
                                    ),
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      child: _ScannerCornerBracket(top: true, right: false),
                                    ),
                                    Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: _ScannerCornerBracket(top: false, right: true),
                                    ),
                                    Positioned(
                                      bottom: 0,
                                      left: 0,
                                      child: _ScannerCornerBracket(top: false, right: false),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 120,
                                height: 2,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: <Color>[
                                      Colors.transparent,
                                      Color(0xFFA8E66B),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: TextField(
                            controller: linkCtrl,
                            onChanged: (_) => setModalState(() => feedback = null),
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 12.5,
                              color: p.textPrimary,
                            ),
                            decoration: PBankInputDecoration.filled(
                              p,
                              hintText: 'https://pay.pbank.af/send?to=@ahmad_wali&amount=250',
                              radius: 16,
                            ),
                          ),
                        ),
                        if (feedback != null) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            feedback!,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.danger,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: PBankPrimaryPillButton(
                                height: 48,
                                fontSize: 13,
                                usePistachio: false,
                                icon: Icons.content_paste_rounded,
                                label: 'خواندن از کلیپ‌بورد',
                                onPressed: () async {
                                  final data = await Clipboard.getData('text/plain');
                                  final txt = data?.text?.trim() ?? '';
                                  if (txt.isEmpty) {
                                    setModalState(
                                      () => feedback = 'لینکی در حافظه کلیپ‌بورد پیدا نشد.',
                                    );
                                    return;
                                  }
                                  linkCtrl.text = txt;
                                  parseAndApply(txt);
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PBankPrimaryPillButton(
                                height: 48,
                                fontSize: 13,
                                usePistachio: true,
                                label: 'اعمال روی ارسال',
                                onPressed: () => parseAndApply(linkCtrl.text),
                              ),
                            ),
                          ],
                        ),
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

  void _openRecipientPickerSheet() {
    final searchCtrl = TextEditingController();
    final newNameCtrl = TextEditingController();
    final newPhoneCtrl = TextEditingController();
    var contactTab = 0; // 0 = PBank, 1 = Invite
    var isAddingNew = false;
    final invitedIds = <String>{};

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        final activePillBg = p.isDark ? p.pistachioFill : const Color(0xFF0F2916);
        final activePillFg = p.isDark ? p.pistachioOnFill : Colors.white;

        return StatefulBuilder(
          builder: (BuildContext sheetCtx, StateSetter setModalState) {
            final query = searchCtrl.text.trim();
            final qLower = query.toLowerCase();
            final smart = _resolveSmartQuery(query);

            final pbankContacts = widget.beneficiaries
                .where((BeneficiaryEntity b) => b.isPBankMember)
                .toList();
            final inviteContacts = widget.beneficiaries
                .where((BeneficiaryEntity b) => !b.isPBankMember)
                .toList();
            final activeList = contactTab == 0 ? pbankContacts : inviteContacts;
            final filtered = activeList.where((BeneficiaryEntity c) {
              if (qLower.isEmpty) return true;
              return c.nameDari.toLowerCase().contains(qLower) ||
                  c.phone.toLowerCase().contains(qLower) ||
                  (c.username?.toLowerCase().contains(qLower) ?? false);
            }).toList();

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetCtx).size.height * 0.84,
                ),
                decoration: BoxDecoration(
                  color: p.canvas,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(top: BorderSide(color: p.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const SizedBox(height: 10),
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
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'انتخاب گیرنده',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Row(
                              children: <Widget>[
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => setModalState(() => isAddingNew = !isAddingNew),
                                  child: Container(
                                    height: 44,
                                    padding: const EdgeInsets.symmetric(horizontal: 14),
                                    decoration: BoxDecoration(
                                      color: isAddingNew ? p.pistachioSoft : p.surface,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: isAddingNew
                                            ? p.pistachioInk.withValues(alpha: 0.35)
                                            : p.border,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Icon(
                                          isAddingNew
                                              ? Icons.close_rounded
                                              : Icons.person_add_alt_1_rounded,
                                          size: 16,
                                          color: isAddingNew ? p.pistachioInk : p.textPrimary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          isAddingNew ? 'بستن' : 'مخاطب جدید',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: isAddingNew ? p.pistachioInk : p.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                PBankCircleIconButton(
                                  size: 44,
                                  onTap: () => Navigator.of(sheetCtx).pop(),
                                  child:
                                      Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Search + 1-Tap Paste bar
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: PBankSurfaceCard(
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                          child: Row(
                            children: <Widget>[
                              Icon(Icons.search_rounded, size: 20, color: p.textTertiary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: searchCtrl,
                                  onChanged: (_) => setModalState(() {}),
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'نام، @کاربری، شماره ۰۷۹ یا IBAN...',
                                    hintStyle: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      color: p.textTertiary,
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                  ),
                                ),
                              ),
                              if (query.isNotEmpty)
                                GestureDetector(
                                  onTap: () {
                                    searchCtrl.clear();
                                    setModalState(() {});
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child:
                                        Icon(Icons.close_rounded, size: 18, color: p.textTertiary),
                                  ),
                                )
                              else
                                GestureDetector(
                                  onTap: () async {
                                    final clip = await Clipboard.getData('text/plain');
                                    final text = clip?.text?.trim() ?? '';
                                    if (text.isNotEmpty) {
                                      searchCtrl.text = text;
                                      setModalState(() {});
                                    }
                                  },
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: p.pistachioSoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'چسباندن',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          children: <Widget>[
                            // Inline Add Contact Form
                            if (isAddingNew) ...<Widget>[
                              PBankSurfaceCard(
                                borderRadius: 22,
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Text(
                                      'افزودن مخاطب جدید به پی‌بانک',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: newNameCtrl,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                      decoration: PBankInputDecoration.filled(
                                        p,
                                        hintText: 'نام کامل گیرنده (مثلاً فریدون کریمی)',
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: TextField(
                                        controller: newPhoneCtrl,
                                        keyboardType: TextInputType.phone,
                                        style: TextStyle(
                                          fontFamily: 'JetBrainsMono',
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: p.textPrimary,
                                        ),
                                        decoration: PBankInputDecoration.filled(
                                          p,
                                          hintText: '0799 000 000 یا @username',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    PBankPrimaryPillButton(
                                      height: 46,
                                      fontSize: 13.5,
                                      usePistachio: true,
                                      label: 'ذخیره و انتخاب گیرنده',
                                      onPressed: () {
                                        final n = newNameCtrl.text.trim();
                                        final ph = newPhoneCtrl.text.trim();
                                        if (n.length < 2 || ph.length < 4) return;
                                        widget.onAddContact?.call(n, ph);
                                        _applyCustomRecipient(
                                          name: n,
                                          handle: ph,
                                          subtitle: 'مخاطب جدید · $ph',
                                        );
                                        Navigator.of(sheetCtx).pop();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Smart @username / Phone / IBAN / AfPay Card instant card
                            if (smart.matched) ...<Widget>[
                              PBankSurfaceCard(
                                borderRadius: 20,
                                padding: const EdgeInsets.all(14),
                                onTap: () {
                                  _applyCustomRecipient(
                                    name: smart.suggestedName,
                                    handle: smart.displayLabel,
                                    subtitle: smart.badge,
                                  );
                                  Navigator.of(sheetCtx).pop();
                                },
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: p.pistachioSoft,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        Icons.verified_rounded,
                                        size: 22,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            smart.displayLabel,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: p.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            smart.badge,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: p.pistachioInk,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: activePillBg,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'انتخاب',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: activePillFg,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Filter Tabs (`اعضای پی‌بانک` | `دعوت`)
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: <Widget>[
                                  for (final tab in <(int, String)>[
                                    (
                                      0,
                                      'اعضای پی‌بانک (${AfghanDariFormatters.toDariDigits('${pbankContacts.length}')})'
                                    ),
                                    (
                                      1,
                                      'دعوت (${AfghanDariFormatters.toDariDigits('${inviteContacts.length}')})'
                                    ),
                                  ]) ...<Widget>[
                                    if (tab.$1 > 0) const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () => setModalState(() => contactTab = tab.$1),
                                      child: Container(
                                        height: 44,
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: contactTab == tab.$1 ? activePillBg : p.surface,
                                          borderRadius: BorderRadius.circular(999),
                                          border: contactTab == tab.$1
                                              ? null
                                              : Border.all(color: p.border),
                                        ),
                                        child: Text(
                                          tab.$2,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: contactTab == tab.$1
                                                ? activePillFg
                                                : p.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Contacts Floating Card
                            PBankSurfaceCard(
                              borderRadius: 24,
                              child: filtered.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 28,
                                        horizontal: 16,
                                      ),
                                      child: Text(
                                        'مخاطبی با این مشخصات یافت نشد. می‌توانید @کاربری یا شماره موبایل ۰۷۹ وارد کنید.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 13,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    )
                                  : Column(
                                      children: <Widget>[
                                        for (var i = 0; i < filtered.length; i++) ...<Widget>[
                                          if (i > 0)
                                            Divider(
                                              height: 1,
                                              indent: 72,
                                              color: p.border.withValues(alpha: 0.7),
                                            ),
                                          InkWell(
                                            onTap: contactTab == 0
                                                ? () {
                                                    _applyRecipientEntity(filtered[i]);
                                                    Navigator.of(sheetCtx).pop();
                                                  }
                                                : () {
                                                    setModalState(
                                                      () => invitedIds.add(filtered[i].id),
                                                    );
                                                  },
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 12,
                                              ),
                                              child: Row(
                                                children: <Widget>[
                                                  RefContactCharacterAvatar(
                                                    index: i,
                                                    photoAsset: filtered[i].avatarAsset,
                                                    fallbackName: filtered[i].nameDari,
                                                    size: 44,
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
                                                                filtered[i].nameDari,
                                                                maxLines: 1,
                                                                overflow: TextOverflow.ellipsis,
                                                                style: TextStyle(
                                                                  fontFamily: 'Vazirmatn',
                                                                  fontSize: 14.5,
                                                                  fontWeight: FontWeight.w700,
                                                                  color: p.textPrimary,
                                                                ),
                                                              ),
                                                            ),
                                                            if (filtered[i].isPBankMember) ...<Widget>[
                                                              const SizedBox(width: 5),
                                                              const TelegramVerifiedBadgeSvg(
                                                                size: 14,
                                                              ),
                                                            ],
                                                          ],
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          contactTab == 0
                                                              ? _formatMaskedAccount(filtered[i])
                                                              : AfghanDariFormatters.toDariDigits(
                                                                  filtered[i].phone,
                                                                ),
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
                                                  if (contactTab == 0)
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 7,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: _recipientId == filtered[i].id
                                                            ? activePillBg
                                                            : p.pistachioSoft,
                                                        borderRadius: BorderRadius.circular(999),
                                                      ),
                                                      child: Text(
                                                        _recipientId == filtered[i].id
                                                            ? 'انتخاب‌شده'
                                                            : 'انتخاب',
                                                        style: TextStyle(
                                                          fontFamily: 'Vazirmatn',
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                          color: _recipientId == filtered[i].id
                                                              ? activePillFg
                                                              : p.pistachioInk,
                                                        ),
                                                      ),
                                                    )
                                                  else
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 7,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: invitedIds.contains(filtered[i].id)
                                                            ? p.pistachioSoft
                                                            : p.subtle,
                                                        borderRadius: BorderRadius.circular(999),
                                                      ),
                                                      child: Text(
                                                        invitedIds.contains(filtered[i].id)
                                                            ? 'دعوت شد ✓'
                                                            : 'دعوت',
                                                        style: TextStyle(
                                                          fontFamily: 'Vazirmatn',
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                          color: invitedIds.contains(filtered[i].id)
                                                              ? p.pistachioInk
                                                              : p.textSecondary,
                                                        ),
                                                      ),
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

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: _showReceipt ? _buildReceiptView(p) : _buildSendCanvas(p),
      ),
    );
  }

  Widget _buildSendCanvas(PBankPalette p) {
    final eligibility = _resolveSendEligibility();
    final cop = _evaluateCoPRisk();
    final balance = widget.wallet.balanceAfn;
    final activePresetBg = p.isDark ? p.pistachioFill : const Color(0xFF0F2916);
    final activePresetFg = p.isDark ? p.pistachioOnFill : Colors.white;
    final matchedIdx = widget.beneficiaries.indexWhere(
      (BeneficiaryEntity b) => b.id == _recipientId,
    );

    final Color pillBg;
    final Color pillFg;
    final String pillText;
    final VoidCallback? onTapPill;

    if (balance == 0) {
      pillBg = p.warningSoft;
      pillFg = p.warning;
      pillText = widget.onOpenTopUp != null
          ? 'موجودی: ۰ افغانی · شارژ فوری حساب ←'
          : 'موجودی قابل برداشت: ۰ افغانی';
      onTapPill = widget.onOpenTopUp;
    } else if (_amountNum > balance) {
      final shortage = _amountNum - balance;
      pillBg = p.dangerSoft;
      pillFg = p.danger;
      pillText = widget.onOpenTopUp != null
          ? 'موجودی ناکافی · کمبود ${AfghanDariFormatters.formatWebAfn(shortage)} افغانی · شارژ ←'
          : 'موجودی ناکافی · موجودی: ${AfghanDariFormatters.formatWebAfn(balance)} افغانی';
      onTapPill = widget.onOpenTopUp;
    } else if (_amountNum > 0 && _amountNum < 10) {
      pillBg = p.warningSoft;
      pillFg = p.warning;
      pillText = 'حداقل مبلغ قابل انتقال ۱۰ افغانی است';
      onTapPill = _openAmountKeypadSheet;
    } else {
      pillBg = p.pistachioSoft;
      pillFg = p.pistachioInk;
      pillText = 'موجودی قابل برداشت: ${AfghanDariFormatters.formatWebAfn(balance)} افغانی';
      onTapPill = () {
        HapticFeedback.selectionClick();
        setState(() {
          _amountStr = balance.toString();
          _inlineNoticeDari = null;
        });
      };
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: (constraints.maxHeight - 32).clamp(0.0, 4000.0)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // 1. Minimal 3-Zone Header (`Back | ارسال پول | QR Scan`)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        PBankCircleIconButton(
                          tooltip: 'بازگشت',
                          onTap: () => Navigator.of(context).pop(),
                          child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                        ),
                        Text(
                          'ارسال پول',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        PBankCircleIconButton(
                          tooltip: 'اسکن QR یا لینک پرداخت',
                          onTap: _openQrLinkScannerSheet,
                          child: ScannerViewfinderIconSvg(size: 20, color: p.textPrimary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // 2. `ارسال به` (`Send to`) Floating Recipient Card
                    Padding(
                      padding: const EdgeInsets.only(right: 4, bottom: 8),
                      child: Text(
                        'ارسال به',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    PBankSurfaceCard(
                      borderRadius: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      onTap: _hasRecipient ? _openRecipientPickerSheet : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: _openRecipientPickerSheet,
                            child: Row(
                              children: <Widget>[
                                if (_hasRecipient)
                                  RefContactCharacterAvatar(
                                    index: matchedIdx >= 0 ? matchedIdx : 0,
                                    photoAsset: _recipientAvatar,
                                    fallbackName: _recipientName,
                                    size: 44,
                                  )
                                else
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: p.pistachioSoft,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.person_search_rounded,
                                      size: 22,
                                      color: p.pistachioInk,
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
                                              _hasRecipient ? _recipientName : 'انتخاب گیرنده',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'Vazirmatn',
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: p.textPrimary,
                                              ),
                                            ),
                                          ),
                                          if (_hasRecipient && _recipientVerified) ...<Widget>[
                                            const SizedBox(width: 5),
                                            const TelegramVerifiedBadgeSvg(size: 14),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _hasRecipient
                                            ? _recipientSubtitle
                                            : 'نام کاربری، شماره موبایل یا مخاطب را وارد کنید',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12.5,
                                          color: p.textTertiary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.pistachioSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    _hasRecipient ? 'تغییر' : 'انتخاب',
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
                          ),
                          if (!_hasRecipient) ...<Widget>[
                            const SizedBox(height: 10),
                            Builder(
                              builder: (BuildContext context) {
                                final rawInline = _inlineRecipientCtrl.text.trim();
                                final inlineSmart = _resolveSmartQuery(rawInline);
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Container(
                                      height: 44,
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      decoration: BoxDecoration(
                                        color: p.subtle,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: inlineSmart.matched
                                              ? p.pistachioInk.withValues(alpha: 0.5)
                                              : p.border,
                                        ),
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          Icon(
                                            Icons.alternate_email_rounded,
                                            size: 17,
                                            color: inlineSmart.matched
                                                ? p.pistachioInk
                                                : p.textTertiary,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: _inlineRecipientCtrl,
                                              onChanged: (_) => setState(() {}),
                                              onSubmitted: (String val) {
                                                final s = _resolveSmartQuery(val);
                                                if (s.matched) {
                                                  _inlineRecipientCtrl.clear();
                                                  _applyCustomRecipient(
                                                    name: s.suggestedName,
                                                    handle: s.displayLabel,
                                                    subtitle: s.badge,
                                                  );
                                                }
                                              },
                                              style: TextStyle(
                                                fontFamily: 'Vazirmatn',
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: p.textPrimary,
                                              ),
                                              decoration: InputDecoration(
                                                hintText: 'نام کاربری (@)، شماره ۰۷۹ یا IBAN...',
                                                hintStyle: TextStyle(
                                                  fontFamily: 'Vazirmatn',
                                                  fontSize: 12.5,
                                                  color: p.textTertiary,
                                                ),
                                                border: InputBorder.none,
                                                isDense: true,
                                                contentPadding:
                                                    const EdgeInsets.symmetric(vertical: 10),
                                              ),
                                            ),
                                          ),
                                          if (inlineSmart.matched)
                                            GestureDetector(
                                              onTap: () {
                                                _inlineRecipientCtrl.clear();
                                                _applyCustomRecipient(
                                                  name: inlineSmart.suggestedName,
                                                  handle: inlineSmart.displayLabel,
                                                  subtitle: inlineSmart.badge,
                                                );
                                              },
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFA3E063),
                                                  borderRadius: BorderRadius.circular(999),
                                                ),
                                                child: const Text(
                                                  'تأیید ✓',
                                                  style: TextStyle(
                                                    fontFamily: 'Vazirmatn',
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: Color(0xFF0E2412),
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (inlineSmart.matched) ...<Widget>[
                                      const SizedBox(height: 8),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () {
                                          _inlineRecipientCtrl.clear();
                                          _applyCustomRecipient(
                                            name: inlineSmart.suggestedName,
                                            handle: inlineSmart.displayLabel,
                                            subtitle: inlineSmart.badge,
                                          );
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.pistachioSoft,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: <Widget>[
                                              Flexible(
                                                child: Text(
                                                  '${inlineSmart.suggestedName} · ${inlineSmart.badge}',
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
                                              Icon(
                                                Icons.check_circle_rounded,
                                                size: 16,
                                                color: p.pistachioInk,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                for (var i = 0; i < _quickFaceDefaults.length; i++)
                                  Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        final item = _quickFaceDefaults[i];
                                        widget.onAddContact?.call(item.$1, item.$2);
                                        setState(() {
                                          _recipientId = 'quick_$i';
                                          _recipientName = item.$1;
                                          _recipientHandle = item.$2;
                                          _recipientSubtitle =
                                              'شماره پی‌بانک · ${AfghanDariFormatters.toDariDigits(item.$2)}';
                                          _recipientAvatar = item.$3;
                                          _recipientVerified = true;
                                          _inlineNoticeDari = null;
                                        });
                                      },
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          RefContactCharacterAvatar(
                                            index: i,
                                            photoAsset: _quickFaceDefaults[i].$3,
                                            fallbackName: _quickFaceDefaults[i].$1,
                                            size: 38,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _quickFaceDefaults[i].$1.split(' ').first,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: p.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _openRecipientPickerSheet,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: p.pistachioSoft,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: p.pistachioInk.withValues(alpha: 0.38),
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            Icons.people_outline_rounded,
                                            size: 18,
                                            color: p.pistachioInk,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'مخاطبین',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: p.pistachioInk,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Edge-case CoP Lookalike Handle Shield
                    if (cop != null && cop.hasLookalikeWarning) ...<Widget>[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: p.warningSoft,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.shield_outlined, size: 18, color: p.warning),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cop.assuranceLabelDari,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: p.warning,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // 3. Monumental Centered `مبلغ ارسالی` (`Amount to send`) Floating Card
                    PBankSurfaceCard(
                      borderRadius: 28,
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            'مبلغ ارسالی',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Giant Centered Amount with Muted `؋` + Blinking Emerald Cursor (Tappable -> Keypad)
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _openAmountKeypadSheet,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                              child: Column(
                                children: <Widget>[
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: <Widget>[
                                          Text(
                                            '؋',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 28,
                                              fontWeight: FontWeight.w600,
                                              color: p.textTertiary.withValues(alpha: 0.72),
                                              height: 1.0,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            AfghanDariFormatters.formatWebAfn(_amountNum),
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 48,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: -1.0,
                                              height: 1.08,
                                              color: _amountNum == 0
                                                  ? p.textTertiary
                                                  : (_amountNum > balance && balance > 0
                                                      ? p.danger
                                                      : p.textPrimary),
                                              fontFeatures: const <FontFeature>[
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          FadeTransition(
                                            opacity: Tween<double>(begin: 0.15, end: 1.0)
                                                .animate(_cursorCtrl),
                                            child: Container(
                                              width: 2.5,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: p.pistachioInk,
                                                borderRadius: BorderRadius.circular(2),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.dialpad_rounded,
                                        size: 15,
                                        color: p.pistachioInk,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          _amountNum > 0
                                              ? '${AfghanDariFormatters.numberToDariWords(_amountNum)} افغانی · لمس برای صفحه‌کلید'
                                              : 'برای وارد کردن مبلغ لمس کنید',
                                          textAlign: TextAlign.center,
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
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Centered Soft Sage Availability / Edge-Case Pill
                          Center(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: onTapPill,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: pillBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  pillText,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: pillFg,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),

                          // 4 Quick-Amount Preset Pills (Deep Forest Obsidian `#0F2916` selected!)
                          Row(
                            children: <Widget>[
                              for (var i = 0; i < _quickPresets.length; i++) ...<Widget>[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: _buildAmountPresetPill(
                                    p: p,
                                    amount: _quickPresets[i],
                                    selected: _amountNum == _quickPresets[i],
                                    activeBg: activePresetBg,
                                    activeFg: activePresetFg,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 4. Standalone Floating Optional Note Input Field
                    PBankSurfaceCard(
                      borderRadius: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 19,
                            color: p.textTertiary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _memoCtrl,
                              maxLength: 80,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                              decoration: InputDecoration(
                                counterText: '',
                                hintText: 'افزودن یادداشت (اختیاری)',
                                hintStyle: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: p.textTertiary,
                                ),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 5. Instant Zero-Fee Micro-Trust Line
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.bolt_rounded, size: 17, color: p.pistachioInk),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'انتقال آنی · کارمزد ۰ افغانی · لغو تا ۱۰ ثانیه',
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
                      ],
                    ),
                    if (_inlineNoticeDari != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _inlineNoticeDari!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.danger,
                        ),
                      ),
                    ],
                  ],
                ),

                // 6. Signature Interactive RTL Slide-to-Send Bar
                Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: _SlideToSendTrack(
                    key: const Key('pbank_slide_to_send'),
                    enabled: eligibility.canSend && !_isSending,
                    highlightDisabledAction:
                        eligibility.isInsufficient && widget.onOpenTopUp != null,
                    disabledIcon: eligibility.isInsufficient
                        ? Icons.add_card_rounded
                        : (eligibility.needsRecipient
                            ? Icons.person_outline_rounded
                            : Icons.dialpad_rounded),
                    label: _isSending
                        ? 'در حال تأیید و ارسال...'
                        : eligibility.canSend
                            ? 'بکشید برای ارسال ${AfghanDariFormatters.formatWebAfn(_amountNum)} افغانی'
                            : (eligibility.disabledLabel ?? 'ارسال پول'),
                    onCompleted: _openPreSendConfirmationSheet,
                    onDisabledTap: () {
                      if (eligibility.needsRecipient) {
                        _openRecipientPickerSheet();
                      } else if (eligibility.isInsufficient && widget.onOpenTopUp != null) {
                        widget.onOpenTopUp!.call();
                      } else if (eligibility.needsAmount) {
                        _openAmountKeypadSheet();
                      } else {
                        setState(() => _inlineNoticeDari = eligibility.disabledLabel);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAmountPresetPill({
    required PBankPalette p,
    required int amount,
    required bool selected,
    required Color activeBg,
    required Color activeFg,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _amountStr = amount.toString();
          _inlineNoticeDari = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? activeBg : (p.isDark ? p.subtle : const Color(0xFFF9FAF8)),
          borderRadius: BorderRadius.circular(999),
          border: selected
              ? null
              : Border.all(
                  color: p.isDark ? p.border : p.border.withValues(alpha: 0.85),
                  width: 0.9,
                ),
        ),
        child: Text(
          '${AfghanDariFormatters.formatWebAfn(amount)} ؋',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? activeFg : p.textPrimary,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptView(PBankPalette p) {
    final isRoyalPremiumReceipt =
        widget.wallet.isPremium && widget.premiumSettings.goldenReceiptEnabled;
    final shareSummary =
        '${isRoyalPremiumReceipt ? 'رسید سلطنتی ویژه پی‌بانک پریمیوم' : 'رسید رسمی انتقال پی‌بانک'} | مبلغ: ${AfghanDariFormatters.formatWebAfn(_sentAmountAfn)} افغانی | فرستنده: ${widget.wallet.fullNameDari} (${AfghanDariFormatters.toDariDigits(widget.wallet.phone)}) | گیرنده: $_recipientName | کد پیگیری: $_receiptReference';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              PBankCircleIconButton(
                tooltip: 'بستن',
                onTap: () => Navigator.of(context).pop(),
                child: Icon(Icons.close_rounded, size: 20, color: p.textPrimary),
              ),
              Text(
                _isTransferUndone
                    ? 'انتقال لغو شد'
                    : (isRoyalPremiumReceipt
                        ? 'رسید سلطنتی ویژه پریمیوم'
                        : 'رسید رسمی انتقال'),
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              PBankCircleIconButton(
                tooltip: 'اشتراک‌گذاری رسید',
                onTap: () {
                  Clipboard.setData(ClipboardData(text: shareSummary));
                  setState(() => _copiedShare = true);
                },
                child: Icon(
                  _copiedShare ? Icons.check_rounded : Icons.share_outlined,
                  size: 18,
                  color: _copiedShare ? p.pistachioInk : p.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Hero Status Certificate Card (2026 Quiet-Luxury Edition — Theme-Aware)
          if (isRoyalPremiumReceipt && !_isTransferUndone)
            Builder(
              builder: (_) {
                final visuals = PremiumReceiptThemeVisuals.of(
                  widget.premiumSettings.receiptThemeId,
                );
                final themeMeta = PremiumCatalog.resolveTheme(
                  widget.premiumSettings.receiptThemeId,
                );
                final envMeta = PremiumCatalog.resolveEnvelope(_selectedGiftEnvelopeId);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  decoration: BoxDecoration(
                    gradient: visuals.gradient,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: visuals.borderColor, width: 1.25),
                  ),
                  child: Column(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: visuals.badgeFillColor,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: visuals.borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.workspace_premium_rounded,
                              size: 15,
                              color: visuals.accentColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'رسید ویژه ${themeMeta.titleDari} — قابل مشاهده برای گیرنده',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: visuals.accentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const RefGetPlanCrownBadgeSvg(size: 50),
                      const SizedBox(height: 10),
                      const Text(
                        'انتقال ویژه با گواهی اصالت انجام شد',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFF3F5F2),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${AfghanDariFormatters.formatWebAfn(_sentAmountAfn)} افغانی',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: visuals.accentColor,
                          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${AfghanDariFormatters.numberToDariWords(_sentAmountAfn)} افغانی',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: visuals.secondaryAccentColor,
                        ),
                      ),
                      if (envMeta != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(Icons.card_giftcard_rounded, size: 14, color: visuals.accentColor),
                              const SizedBox(width: 6),
                              Text(
                                'همراه با ${envMeta.titleDari}',
                                style: const TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFF3F5F2),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            )
          else
            PBankSurfaceCard(
              borderRadius: 28,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              child: Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            const PBankBrandAppIconSvg(variantId: 'classic', size: 28),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'گواهی رسمی انتقال پی‌بانک',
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
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _isTransferUndone ? p.warningSoft : p.pistachioSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _isTransferUndone ? 'برگشت‌خورده' : 'تسویه آنی ✓',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: _isTransferUndone ? p.warning : p.pistachioInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: _isTransferUndone ? p.warningSoft : p.pistachioSoft,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: (_isTransferUndone ? p.warning : p.pistachioInk)
                            .withValues(alpha: 0.28),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      _isTransferUndone ? Icons.undo_rounded : Icons.check_rounded,
                      size: 32,
                      color: _isTransferUndone ? p.warning : p.pistachioInk,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isTransferUndone
                        ? 'انتقال به حساب شما برگشت داده شد'
                        : 'انتقال با موفقیت انجام شد',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${AfghanDariFormatters.formatWebAfn(_sentAmountAfn)} افغانی',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: _isTransferUndone ? p.textSecondary : p.pistachioInk,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${AfghanDariFormatters.numberToDariWords(_sentAmountAfn)} افغانی',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Visual Sender -> Recipient Transfer Bridge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.border.withValues(alpha: 0.7)),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'فرستنده',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.wallet.fullNameDari,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 30,
                          height: 30,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: p.pistachioSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 16,
                            color: p.pistachioInk,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              Text(
                                'گیرنده',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _recipientName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // 10-Second Universal Undo Banner
          if (!_isTransferUndone && _undoSecondsLeft > 0) ...<Widget>[
            const SizedBox(height: 14),
            PBankSurfaceCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'پنجره لغو آنی (${AfghanDariFormatters.toDariDigits('$_undoSecondsLeft')} ثانیه باقی‌مانده)',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          _undoTimer?.cancel();
                          widget.onUndoSubmittedTx?.call(_receiptReference);
                          setState(() {
                            _isTransferUndone = true;
                            _undoSecondsLeft = 0;
                          });
                        },
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.dangerSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'لغو انتقال',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.danger,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: _undoSecondsLeft /
                          ValidateP2PTransferUseCase.universalUndoWindowSeconds,
                      minHeight: 5,
                      backgroundColor: p.subtle,
                      valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),

          // Receipt Details Card (Phone numbers ALWAYS shown clearly for verified authenticity)
          PBankSurfaceCard(
            borderRadius: 24,
            child: Column(
              children: <Widget>[
                if (isRoyalPremiumReceipt) ...<Widget>[
                  _receiptDetailRow(
                    p,
                    'نوع گواهی رسید',
                    'رسید سلطنتی ویژه پریمیوم ★',
                    greenValue: true,
                  ),
                  Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.7)),
                ],
                _receiptDetailRow(p, 'فرستنده', widget.wallet.fullNameDari),
                Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.7)),
                _receiptDetailRow(
                  p,
                  'شماره موبایل فرستنده',
                  AfghanDariFormatters.toDariDigits(widget.wallet.phone),
                  ltrValue: true,
                ),
                Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.7)),
                _receiptDetailRow(p, 'گیرنده', _recipientName),
                Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.7)),
                _receiptDetailRow(
                  p,
                  'شناسه گیرنده',
                  _recipientHandle,
                  ltrValue: true,
                ),
                if (_sentMemo.isNotEmpty) ...<Widget>[
                  Divider(
                    height: 1,
                    indent: 18,
                    endIndent: 18,
                    color: p.border.withValues(alpha: 0.7),
                  ),
                  _receiptDetailRow(p, 'یادداشت', _sentMemo),
                ],
                Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.7)),
                _receiptDetailRow(p, 'کارمزد انتقال', '۰ افغانی', greenValue: true),
                Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.7)),
                _receiptDetailRow(p, 'عقد شرعی', 'حواله بانکی اسلامی'),
                Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.7)),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _receiptReference));
                    setState(() => _copiedRef = true);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'کد رهگیری',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13.5,
                            color: p.textSecondary,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                _receiptReference,
                                style: TextStyle(
                                  fontFamily: 'JetBrainsMono',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              _copiedRef ? Icons.check_rounded : Icons.copy_rounded,
                              size: 15,
                              color: _copiedRef ? p.pistachioInk : p.textTertiary,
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
          const SizedBox(height: 18),

          Row(
            children: <Widget>[
              Expanded(
                child: PBankPrimaryPillButton(
                  height: 52,
                  usePistachio: false,
                  label: 'ارسال مجدد',
                  onPressed: () {
                    _undoTimer?.cancel();
                    setState(() {
                      _showReceipt = false;
                      _copiedRef = false;
                      _copiedShare = false;
                      _memoCtrl.clear();
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PBankPrimaryPillButton(
                  height: 52,
                  usePistachio: true,
                  label: 'بازگشت به خانه',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _receiptDetailRow(
    PBankPalette p,
    String label,
    String value, {
    bool ltrValue = false,
    bool greenValue = false,
  }) {
    final val = Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: ltrValue ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: greenValue ? p.pistachioInk : p.textPrimary,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13.5, color: p.textSecondary),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: ltrValue ? Directionality(textDirection: TextDirection.ltr, child: val) : val,
          ),
        ],
      ),
    );
  }
}

/// Interactive RTL-aware `Slide to send` Pistachio-Emerald Track (`بکشید برای ارسال ... افغانی`).
class _SlideToSendTrack extends StatefulWidget {
  const _SlideToSendTrack({
    super.key,
    required this.enabled,
    required this.label,
    required this.onCompleted,
    this.onDisabledTap,
    this.highlightDisabledAction = false,
    this.disabledIcon,
  });

  final bool enabled;
  final String label;
  final VoidCallback onCompleted;
  final VoidCallback? onDisabledTap;
  final bool highlightDisabledAction;
  final IconData? disabledIcon;

  @override
  State<_SlideToSendTrack> createState() => _SlideToSendTrackState();
}

class _SlideToSendTrackState extends State<_SlideToSendTrack>
    with SingleTickerProviderStateMixin {
  double _progress = 0.0;
  double _downGlobalX = 0.0;
  bool _isDragging = false;
  bool _completedOnce = false;
  late final AnimationController _snapCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  Animation<double>? _snapAnim;

  @override
  void initState() {
    super.initState();
    _snapCtrl.addListener(_handleSnapTick);
  }

  void _handleSnapTick() {
    if (mounted && _snapAnim != null) {
      setState(() => _progress = _snapAnim!.value);
    }
  }

  @override
  void dispose() {
    _snapCtrl.removeListener(_handleSnapTick);
    _snapCtrl.dispose();
    super.dispose();
  }

  void _animateTo(double target, {VoidCallback? onEnd}) {
    _snapAnim = Tween<double>(begin: _progress, end: target).animate(
      CurvedAnimation(parent: _snapCtrl, curve: Curves.easeOutCubic),
    );
    _snapCtrl.forward(from: 0.0).whenComplete(() {
      if (mounted) onEnd?.call();
    });
  }

  void _nudgeHint() {
    if (!widget.enabled || _isDragging) return;
    HapticFeedback.lightImpact();
    _animateTo(0.16, onEnd: () {
      if (mounted && !_isDragging) {
        _animateTo(0.0);
      }
    });
  }

  void _fireCompletion() {
    if (_completedOnce) return;
    _completedOnce = true;
    HapticFeedback.mediumImpact();
    setState(() => _progress = 1.0);
    widget.onCompleted();
    // Smoothly reset track after triggering confirmation modal so it is never stuck if user edits
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (mounted) {
        _completedOnce = false;
        _animateTo(0.0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    const double trackHeight = 60.0;
    const double thumbSize = 52.0;
    const double pad = 4.0;

    if (!widget.enabled) {
      final isActionable = widget.highlightDisabledAction;
      return Semantics(
        button: true,
        label: widget.label,
        child: Material(
          color: isActionable ? p.pistachioSoft : p.subtle,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: widget.onDisabledTap,
            child: Container(
              height: trackHeight,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isActionable
                      ? p.pistachioInk.withValues(alpha: 0.35)
                      : p.border,
                ),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (widget.disabledIcon != null) ...<Widget>[
                    Icon(
                      widget.disabledIcon,
                      size: 19,
                      color: isActionable ? p.pistachioInk : p.textSecondary,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isActionable ? p.pistachioInk : p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    const trackGradient = LinearGradient(
      begin: Alignment.centerRight,
      end: Alignment.centerLeft,
      colors: <Color>[Color(0xFFA6EE76), Color(0xFF84D650)],
    );
    const labelColor = Color(0xFF0A1F0E);
    const thumbBg = Color(0xFF0B1F0E);
    const thumbIconColor = Color(0xFFA6EE76);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final maxTravel = (constraints.maxWidth - thumbSize - (pad * 2)).clamp(1.0, 2000.0);
        final offset = _progress * maxTravel;
        final labelOpacity = (1.0 - (_progress * 1.45)).clamp(0.0, 1.0);

        return Semantics(
          slider: true,
          button: true,
          label: widget.label,
          onTap: _fireCompletion,
          onIncrease: _fireCompletion,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (PointerDownEvent event) {
              _snapCtrl.stop();
              _downGlobalX = event.position.dx;
              _isDragging = true;
              _completedOnce = false;
            },
            onPointerMove: (PointerMoveEvent event) {
              if (!_isDragging || _completedOnce) return;
              final signedDx = isRtl
                  ? (_downGlobalX - event.position.dx)
                  : (event.position.dx - _downGlobalX);
              final travel = signedDx >= 0
                  ? signedDx
                  : (event.position.dx - _downGlobalX).abs();
              final next = (travel / maxTravel).clamp(0.0, 1.0);
              setState(() => _progress = next);
            },
            onPointerUp: (PointerUpEvent event) {
              if (!_isDragging) return;
              _isDragging = false;
              if (_completedOnce) return;
              final moved = (event.position.dx - _downGlobalX).abs();
              if (_progress >= 0.42) {
                _fireCompletion();
              } else if (moved < 8.0) {
                _nudgeHint();
              } else {
                _animateTo(0.0);
              }
            },
            onPointerCancel: (_) {
              _isDragging = false;
              if (!_completedOnce) {
                _animateTo(0.0);
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (_) {},
              child: Container(
                width: double.infinity,
                height: trackHeight,
                decoration: BoxDecoration(
                  gradient: trackGradient,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: const Color(0xFF69BC32),
                    width: 1.1,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: p.isDark ? const Color(0x2EA6EE76) : const Color(0x366BC037),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  alignment: Alignment.center,
                  children: <Widget>[
                    // Progressive active trail behind the thumb
                    if (_progress > 0.01)
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: isRtl ? 0 : null,
                        left: isRtl ? null : 0,
                        width: pad + thumbSize + offset,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0x220B1F0E),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 62),
                        child: Opacity(
                          opacity: labelOpacity,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: labelColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                isRtl
                                    ? Icons.keyboard_double_arrow_left_rounded
                                    : Icons.keyboard_double_arrow_right_rounded,
                                size: 19,
                                color: labelColor.withValues(alpha: 0.85),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: pad,
                      right: isRtl ? pad + offset : null,
                      left: isRtl ? null : pad + offset,
                      child: GestureDetector(
                        onTap: () {
                          if (!widget.enabled || _completedOnce) return;
                          _animateTo(1.0, onEnd: _fireCompletion);
                        },
                        child: Container(
                          key: const Key('pbank_slide_thumb'),
                          width: thumbSize,
                          height: thumbSize,
                          decoration: BoxDecoration(
                            color: thumbBg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0x55A6EE76),
                              width: 1.2,
                            ),
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x330E1711),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            _progress >= 0.42
                                ? Icons.check_rounded
                                : (isRtl
                                    ? Icons.keyboard_double_arrow_left_rounded
                                    : Icons.keyboard_double_arrow_right_rounded),
                            size: 24,
                            color: thumbIconColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Full-Screen Receive, AfPay Top-Up & QR Scanner Sheet (`'qr'` | `'topup'` | `'scanner'`).
class ReceiveMoneySheet extends StatefulWidget {
  const ReceiveMoneySheet({
    super.key,
    required this.wallet,
    this.premiumSettings = const PremiumSettingsEntity(),
    this.initialMode = 'qr',
    this.onTopUpAccount,
    this.onReceiveInstantDemo,
  });

  final WalletAccountEntity wallet;
  final PremiumSettingsEntity premiumSettings;
  final String initialMode; // 'qr' | 'topup' | 'scanner'
  final void Function(int amountAfn, String sourceMask)? onTopUpAccount;
  final void Function(int amountAfn, String senderLabel)? onReceiveInstantDemo;

  @override
  State<ReceiveMoneySheet> createState() => _ReceiveMoneySheetState();
}

class _ReceiveMoneySheetState extends State<ReceiveMoneySheet> {
  late String _mode = widget.initialMode;
  int _requestedAmountAfn = 0;
  String? _copiedField;
  int _splitFriendsCount = 1;

  // AfPay Card Top-Up state
  final TextEditingController _topUpAmtCtrl = TextEditingController(text: '1000');
  final TextEditingController _afpayCardCtrl = TextEditingController();
  final TextEditingController _scanLinkCtrl = TextEditingController();
  String? _topUpError;
  String? _scanFeedback;

  @override
  void dispose() {
    _topUpAmtCtrl.dispose();
    _afpayCardCtrl.dispose();
    _scanLinkCtrl.dispose();
    super.dispose();
  }

  String get _cleanUsername =>
      widget.wallet.pbankAlias.replaceFirst(RegExp(r'^@'), '').isEmpty
          ? 'pioneer_af'
          : widget.wallet.pbankAlias.replaceFirst(RegExp(r'^@'), '');

  String get _qrPayload => EmvCoSignedQrCodec.encodePBankQr(
        username: _cleanUsername,
        iban: widget.wallet.afghanIban,
        amountAfn: _requestedAmountAfn,
      );

  String get _shareUrl => _requestedAmountAfn > 0
      ? 'https://pay.pbank.af/send?to=@$_cleanUsername&amount=$_requestedAmountAfn'
      : 'https://pay.pbank.af/send?to=@$_cleanUsername';

  void _copy(String key, String value) {
    Clipboard.setData(ClipboardData(text: value)).catchError((_) {});
    setState(() => _copiedField = key);
  }

  void _openSetAmountSheet() {
    final ctrl = TextEditingController(
      text: _requestedAmountAfn > 0 ? _requestedAmountAfn.toString() : '',
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final p = PBankPalette.of(ctx);
        final activePresetBg = p.isDark ? p.pistachioFill : const Color(0xFF0F2916);
        final activePresetFg = p.isDark ? p.pistachioOnFill : Colors.white;
        return StatefulBuilder(
          builder: (BuildContext sCtx, StateSetter setModalState) {
            final draftAmt =
                int.tryParse(AfghanDariFormatters.toEnglishDigits(ctrl.text.trim())) ?? 0;
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(sCtx).viewInsets.bottom),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(top: BorderSide(color: p.border)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'تعیین مبلغ دریافت',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 16,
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
                      const SizedBox(height: 14),
                      TextField(
                        controller: ctrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (_) => setModalState(() {}),
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: '۰',
                          border: InputBorder.none,
                        ),
                      ),
                      Text(
                        draftAmt > 0
                            ? '${AfghanDariFormatters.numberToDariWords(draftAmt)} افغانی'
                            : 'بدون مبلغ (فرستنده مبلغ را تعیین می‌کند)',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          for (final preset in const <int>[500, 1000, 2500, 5000]) ...<Widget>[
                            if (preset != 500) const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setModalState(() => ctrl.text = preset.toString()),
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: draftAmt == preset ? activePresetBg : p.subtle,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    AfghanDariFormatters.formatWebAfn(preset),
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: draftAmt == preset ? activePresetFg : p.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                      PBankPrimaryPillButton(
                        height: 54,
                        usePistachio: true,
                        label: draftAmt > 0
                            ? 'اعمال ${AfghanDariFormatters.formatWebAfn(draftAmt)} افغانی روی QR'
                            : 'تنظیم به حالت مبلغ آزاد',
                        onPressed: () {
                          setState(() => _requestedAmountAfn = draftAmt);
                          Navigator.of(sCtx).pop();
                        },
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

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final isScanner = _mode == 'scanner';
    final bg = isScanner ? const Color(0xFF0B0D0C) : p.canvas;
    final headerTitle = switch (_mode) {
      'topup' => 'افزایش موجودی حساب',
      'scanner' => 'اسکن کد QR',
      _ => 'دریافت پول',
    };

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Pure Minimal 3-Zone Header (Back | Centered Title | Share) — zero tab switcher clutter
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  PBankCircleIconButton(
                    backgroundColor: isScanner ? Colors.white10 : p.surface,
                    borderColor: isScanner ? Colors.white12 : p.border,
                    onTap: () => Navigator.of(context).pop(),
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: isScanner ? Colors.white : p.textPrimary,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      headerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isScanner ? Colors.white : p.textPrimary,
                      ),
                    ),
                  ),
                  if (_mode == 'qr')
                    PBankCircleIconButton(
                      tooltip: 'اشتراک‌گذاری لینک دریافت',
                      onTap: () => _copy('link', _shareUrl),
                      child: Icon(
                        _copiedField == 'link' ? Icons.check_rounded : Icons.ios_share_rounded,
                        size: 19,
                        color: _copiedField == 'link' ? p.pistachioInk : p.textPrimary,
                      ),
                    )
                  else
                    const SizedBox(width: 44, height: 44),
                ],
              ),
              const SizedBox(height: 16),

              Expanded(
                child: switch (_mode) {
                  'topup' => _buildTopUpBody(p),
                  'scanner' => _buildScannerBody(),
                  _ => _buildQrBody(p),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQrBody(PBankPalette p) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Minimalist QR Identity Card
          PBankSurfaceCard(
            borderRadius: 28,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              children: <Widget>[
                // Compact User Identity Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    PremiumAvatarAura(
                      isPremium: widget.wallet.isPremium,
                      auraColorId: widget.premiumSettings.auraColorId,
                      sizePreset: 'sm',
                      showCornerBlueTick: false,
                      cutoutBackgroundColor: p.surface,
                      child: UserAvatarRender(
                        avatarAsset: widget.wallet.avatarAsset,
                        fallbackName: widget.wallet.fullNameDari,
                        size: 40,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        widget.wallet.fullNameDari,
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
                    if (widget.wallet.isKycVerified || widget.wallet.isPremium) ...<Widget>[
                      const SizedBox(width: 6),
                      const TelegramVerifiedBadgeSvg(size: 16),
                    ],
                  ],
                ),
                const SizedBox(height: 16),

                // Framed Jewel-Grade QR Code (Branded VIP Frame for Premium Members)
                Builder(
                  builder: (_) {
                    final isVipQr = widget.wallet.isPremium;
                    final visuals = PremiumReceiptThemeVisuals.of(
                      widget.premiumSettings.receiptThemeId,
                    );
                    final themeMeta = PremiumCatalog.resolveTheme(
                      widget.premiumSettings.receiptThemeId,
                    );
                    return Container(
                      padding: EdgeInsets.fromLTRB(14, isVipQr ? 12 : 12, 14, 12),
                      decoration: BoxDecoration(
                        color: isVipQr
                            ? null
                            : (p.isDark ? const Color(0xFF171D19) : const Color(0xFFF7F8F5)),
                        gradient: isVipQr ? visuals.gradient : null,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: isVipQr
                              ? visuals.borderColor
                              : (p.isDark ? p.border : const Color(0xFFE1E6DE)),
                          width: isVipQr ? 1.4 : 1.0,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (isVipQr) ...<Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 14,
                                  color: visuals.accentColor,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'QR اختصاصی پریمیوم — ${themeMeta.titleDari}',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: visuals.accentColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                          Container(
                            padding: isVipQr ? const EdgeInsets.all(6) : EdgeInsets.zero,
                            decoration: isVipQr
                                ? BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                  )
                                : null,
                            child: PBankQrCodeGraphic(payload: _qrPayload, size: 196),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),

                // Single-Row Minimal Amount Strip
                if (_requestedAmountAfn == 0)
                  Row(
                    children: <Widget>[
                      for (final preset in const <int>[100, 250, 500]) ...<Widget>[
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _requestedAmountAfn = preset);
                            },
                            child: Container(
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: p.subtle,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: p.border),
                              ),
                              child: Text(
                                '${AfghanDariFormatters.formatWebAfn(preset)} ؋',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        flex: 2,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: _openSetAmountSheet,
                          child: Container(
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: p.pistachioSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: p.pistachioInk.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(Icons.add_rounded, size: 16, color: p.pistachioInk),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'مبلغ دلخواه',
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
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${AfghanDariFormatters.formatWebAfn(_requestedAmountAfn)} افغانی',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${AfghanDariFormatters.numberToDariWords(_requestedAmountAfn)} افغانی',
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.pistachioInk,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: _openSetAmountSheet,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    child: Text(
                                      'تغییر',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(' · ', style: TextStyle(color: p.textTertiary)),
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => setState(() {
                                    _requestedAmountAfn = 0;
                                    _splitFriendsCount = 1;
                                  }),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    child: Text(
                                      'حذف',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          runSpacing: 6,
                          children: <int>[1, 2, 3, 4].map((int n) {
                            final active = _splitFriendsCount == n;
                            final shares = CashflowRunwayPredictor.splitExactAfn(
                              totalAfn: _requestedAmountAfn,
                              participants: n,
                            );
                            final label = n == 1
                                ? 'تکی'
                                : 'تقسیم ${AfghanDariFormatters.toDariDigits('$n')} نفر (${AfghanDariFormatters.formatWebAfn(shares.first)} افغانی)';
                            return GestureDetector(
                              onTap: () => setState(() => _splitFriendsCount = n),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: active ? p.pistachioSoft : p.surface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: active ? p.pistachioInk.withValues(alpha: 0.35) : p.border,
                                  ),
                                ),
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 11.5,
                                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                                    color: active ? p.pistachioInk : p.textSecondary,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Minimal 3-Row Direct Receive Credentials (Username, Mobile Number, Afghan IBAN)
          PBankSurfaceCard(
            borderRadius: 24,
            child: Column(
              children: <Widget>[
                _minimalCredentialRow(
                  p: p,
                  fieldKey: 'user',
                  label: 'نام کاربری',
                  value: '@$_cleanUsername',
                  copyText: '@$_cleanUsername',
                  isMonospace: true,
                ),
                Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.65)),
                _minimalCredentialRow(
                  p: p,
                  fieldKey: 'phone',
                  label: 'شماره موبایل',
                  value: AfghanDariFormatters.toDariDigits(widget.wallet.phone),
                  copyText: widget.wallet.phone,
                  isMonospace: false,
                ),
                Divider(height: 1, indent: 18, endIndent: 18, color: p.border.withValues(alpha: 0.65)),
                _minimalCredentialRow(
                  p: p,
                  fieldKey: 'iban',
                  label: 'شماره حساب افغانی (IBAN)',
                  value: widget.wallet.afghanIban,
                  copyText: widget.wallet.afghanIban,
                  isMonospace: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Single Primary Share CTA
          PBankPrimaryPillButton(
            height: 52,
            usePistachio: true,
            icon: _copiedField == 'link' ? Icons.check_rounded : Icons.ios_share_rounded,
            label: _copiedField == 'link'
                ? 'لینک دریافت پول کپی شد ✓'
                : 'اشتراک‌گذاری لینک و کد QR دریافت',
            onPressed: () => _copy('link', _shareUrl),
          ),
        ],
      ),
    );
  }

  Widget _minimalCredentialRow({
    required PBankPalette p,
    required String fieldKey,
    required String label,
    required String value,
    required String copyText,
    required bool isMonospace,
  }) {
    final copied = _copiedField == fieldKey;
    return InkWell(
      onTap: () => _copy(fieldKey, copyText),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: isMonospace ? 'JetBrainsMono' : 'Vazirmatn',
                        fontSize: isMonospace ? 13.5 : 14,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: copied ? p.pistachioSoft : p.subtle,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                copied ? 'کپی شد' : 'کپی',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: copied ? p.pistachioInk : p.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopUpBody(PBankPalette p) {
    final topUpAmt =
        int.tryParse(AfghanDariFormatters.toEnglishDigits(_topUpAmtCtrl.text.trim())) ?? 0;
    final activePresetBg = p.isDark ? p.pistachioFill : const Color(0xFF0F2916);
    final activePresetFg = p.isDark ? p.pistachioOnFill : Colors.white;

    return ListView(
      children: <Widget>[
        PBankSurfaceCard(
          borderRadius: 28,
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      'مبلغ شارژ حساب افغانی',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'کارمزد: ۰ افغانی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.pistachioInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _topUpAmtCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  onChanged: (_) => setState(() => _topUpError = null),
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 40,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    hintText: '1000',
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              Text(
                topUpAmt > 0
                    ? '${AfghanDariFormatters.numberToDariWords(topUpAmt)} افغانی'
                    : 'مبلغ مورد نظر خود را وارد کنید',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  for (final preset in const <int>[500, 1000, 2500, 5000]) ...<Widget>[
                    if (preset != 500) const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _topUpAmtCtrl.text = preset.toString();
                          _topUpError = null;
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: topUpAmt == preset
                                ? activePresetBg
                                : (p.isDark ? p.subtle : const Color(0xFFF9FAF8)),
                            borderRadius: BorderRadius.circular(999),
                            border: topUpAmt == preset
                                ? null
                                : Border.all(
                                    color: p.isDark ? p.border : p.border.withValues(alpha: 0.85),
                                  ),
                          ),
                          child: Text(
                            AfghanDariFormatters.formatWebAfn(preset),
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: topUpAmt == preset ? activePresetFg : p.textPrimary,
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
        const SizedBox(height: 12),
        PBankSurfaceCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'شماره کارت مبدأ (عضو شبکه ملی AfPay)',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _afpayCardCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() => _topUpError = null),
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: p.textPrimary,
                  ),
                  decoration: PBankInputDecoration.filled(
                    p,
                    hintText: '9704 •••• •••• •••• (اختیاری در انتقال مستقیم)',
                    radius: 14,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'مبلغ بلافاصله از طریق سوئیچ ملی پرداخت افغانستان (APS) بدون کارمزد به حساب پی‌بانک شما افزوده می‌شود.',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  height: 1.55,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (_topUpError != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _topUpError!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: p.danger,
            ),
          ),
        ],
        const SizedBox(height: 16),
        PBankPrimaryPillButton(
          height: 54,
          usePistachio: true,
          icon: Icons.check_circle_outline_rounded,
          label: 'افزایش موجودی · ${AfghanDariFormatters.formatWebAfn(topUpAmt)} افغانی',
          onPressed: topUpAmt < 50
              ? null
              : () {
                  final rawDigits = AfghanDariFormatters.toEnglishDigits(_afpayCardCtrl.text)
                      .replaceAll(RegExp(r'\D'), '');
                  if (rawDigits.isNotEmpty && rawDigits.length < 12) {
                    setState(
                      () => _topUpError =
                          'شماره کارت AfPay معتبر وارد کنید یا کادر را خالی بگذارید.',
                    );
                    return;
                  }
                  final mask = rawDigits.length >= 4
                      ? 'AfPay •••• ${rawDigits.substring(rawDigits.length - 4)}'
                      : 'AfPay Direct';
                  if (widget.onTopUpAccount != null) {
                    widget.onTopUpAccount!(topUpAmt, mask);
                  } else {
                    widget.onReceiveInstantDemo?.call(topUpAmt, 'شارژ مستقیم با کارت AfPay');
                  }
                  Navigator.of(context).pop();
                },
        ),
      ],
    );
  }

  Widget _buildScannerBody() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const SizedBox(height: 6),
                  Column(
                    children: <Widget>[
                      Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          color: const Color(0xFF141816),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(color: Colors.white10),
                        ),
                        alignment: Alignment.center,
                        child: SizedBox(
                          width: 172,
                          height: 172,
                          child: Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              const Positioned(
                                top: 0,
                                right: 0,
                                child: _ScannerCornerBracket(top: true, right: true),
                              ),
                              const Positioned(
                                top: 0,
                                left: 0,
                                child: _ScannerCornerBracket(top: true, right: false),
                              ),
                              const Positioned(
                                bottom: 0,
                                right: 0,
                                child: _ScannerCornerBracket(top: false, right: true),
                              ),
                              const Positioned(
                                bottom: 0,
                                left: 0,
                                child: _ScannerCornerBracket(top: false, right: false),
                              ),
                              Container(
                                height: 2,
                                width: double.infinity,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: <Color>[
                                      Colors.transparent,
                                      Color(0xFFA8E66B),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'کد QR را در کادر قرار دهید',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFF3F5F2),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'اسکن بارکد فروشگاهی یا لینک دریافت کاربران پی‌بانک بدون کارمزد',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            color: Color(0xFF9EA9A1),
                          ),
                        ),
                      ),
                      if (_scanFeedback != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          _scanFeedback!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFA8E66B),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const SizedBox(height: 14),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _scanLinkCtrl,
                          style: const TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 12.5,
                            color: Colors.white,
                          ),
                          decoration: InputDecoration(
                            hintText: 'https://pay.pbank.af/send?to=...',
                            hintStyle: const TextStyle(color: Color(0xFF7A867E), fontSize: 12),
                            filled: true,
                            fillColor: const Color(0xFF141816),
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFA8E66B), width: 1.5),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            var raw = _scanLinkCtrl.text.trim();
                            if (raw.isEmpty) {
                              final clip = await Clipboard.getData('text/plain');
                              raw = clip?.text?.trim() ?? '';
                              if (raw.isNotEmpty) {
                                _scanLinkCtrl.text = raw;
                              }
                            }
                            if (raw.isEmpty) {
                              setState(
                                () => _scanFeedback =
                                    'لینک پرداخت را وارد کنید یا در کلیپ‌بورد کپی نمایید.',
                              );
                              return;
                            }
                            setState(() => _scanFeedback = 'لینک پرداخت شناسایی شد ✓');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFA8E66B),
                            foregroundColor: const Color(0xFF0B1F0E),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.content_paste_go_rounded, size: 18),
                          label: const Text(
                            'بررسی لینک یا کد پرداخت',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => setState(() => _mode = 'qr'),
                        child: const Text(
                          'نمایش کد QR من',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9EA9A1),
                          ),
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
  }
}

class _ScannerCornerBracket extends StatelessWidget {
  const _ScannerCornerBracket({required this.top, required this.right});

  final bool top;
  final bool right;

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: Color(0xFFA8E66B), width: 3.5);
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.only(
          topRight: top && right ? const Radius.circular(16) : Radius.zero,
          topLeft: top && !right ? const Radius.circular(16) : Radius.zero,
          bottomRight: !top && right ? const Radius.circular(16) : Radius.zero,
          bottomLeft: !top && !right ? const Radius.circular(16) : Radius.zero,
        ),
        border: Border(
          top: top ? side : BorderSide.none,
          bottom: !top ? side : BorderSide.none,
          right: right ? side : BorderSide.none,
          left: !right ? side : BorderSide.none,
        ),
      ),
    );
  }
}
