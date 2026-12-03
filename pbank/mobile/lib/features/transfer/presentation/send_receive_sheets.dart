import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/security/native_security_bridge.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/transfer_usecase.dart';

enum _SendStep { recipient, amount, review, receipt }

/// 1:1 Full-Screen `src/components/SendModal.tsx` (Recipient -> Amount -> Review -> Receipt + 10s Undo).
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
    this.premiumSettings = const PremiumSettingsEntity(),
    this.hidePhoneInReceipts = false,
  });

  final WalletAccountEntity wallet;
  final void Function(int amountAfn, String recipientName, String recipientAlias, String memo)
      onSubmitted;
  final List<BeneficiaryEntity> beneficiaries;
  final BeneficiaryEntity? initialRecipient;
  final ValueChanged<String>? onUndoSubmittedTx;
  final void Function(String nameDari, String phone)? onAddContact;
  final ValueChanged<String>? onBoostBeneficiaryToFirst;
  final PremiumSettingsEntity premiumSettings;
  final bool hidePhoneInReceipts;

  @override
  State<SendMoneySheet> createState() => _SendMoneySheetState();
}

class _SendMoneySheetState extends State<SendMoneySheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _memoCtrl = TextEditingController();
  final TextEditingController _newNameCtrl = TextEditingController();
  final TextEditingController _newPhoneCtrl = TextEditingController();
  final ValidateP2PTransferUseCase _validator = const ValidateP2PTransferUseCase();

  late _SendStep _step =
      widget.initialRecipient != null ? _SendStep.amount : _SendStep.recipient;
  late String _recipientId = widget.initialRecipient?.id ?? '';
  late String _recipientName = widget.initialRecipient?.nameDari ?? '';
  late String _recipientHandle =
      widget.initialRecipient?.phone ?? widget.initialRecipient?.username ?? '';
  late String? _recipientAvatar = widget.initialRecipient?.avatarAsset;
  String _amountStr = '500';
  String? _errorDari;
  bool _isAddingNew = false;
  bool _isSelectingFive = false;
  bool _showNoteField = false;
  int _contactTab = 0; // 0 = PBank (7), 1 = Invite (4)
  final Set<String> _invitedIds = <String>{};

  Timer? _undoTimer;
  int _undoSecondsLeft = 0;
  bool _isTransferUndone = false;
  bool _copiedRef = false;
  bool _copiedShare = false;
  String _receiptReference = 'PB-849201';

  @override
  void dispose() {
    _undoTimer?.cancel();
    _searchCtrl.dispose();
    _memoCtrl.dispose();
    _newNameCtrl.dispose();
    _newPhoneCtrl.dispose();
    super.dispose();
  }

  int get _amountNum => int.tryParse(_amountStr) ?? 0;

  void _selectContact(BeneficiaryEntity c) {
    widget.onBoostBeneficiaryToFirst?.call(c.id);
    setState(() {
      _recipientId = c.id;
      _recipientName = c.nameDari;
      _recipientHandle = c.phone;
      _recipientAvatar = c.avatarAsset;
      _errorDari = null;
      _step = _SendStep.amount;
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

  void _onDigit(String d) {
    final current = _amountStr == '0' ? '' : _amountStr;
    if (current.length >= 7) return;
    setState(() {
      _amountStr = '$current$d';
      _errorDari = null;
    });
  }

  void _onBackspace() {
    if (_amountStr.isEmpty || _amountStr == '0') return;
    setState(() {
      _amountStr = _amountStr.length <= 1 ? '0' : _amountStr.substring(0, _amountStr.length - 1);
      _errorDari = null;
    });
  }

  void _advanceToReview() {
    if (_amountNum < 10) {
      setState(() => _errorDari = 'حداقل مبلغ قابل انتقال ۱۰ افغانی است.');
      return;
    }
    final verdict = _validator.execute(
      sender: widget.wallet,
      recipientHandleOrPhone: _recipientHandle.isEmpty ? '@pioneer' : _recipientHandle,
      amountAfn: _amountNum,
    );
    if (!verdict.isValid) {
      setState(() => _errorDari = verdict.errorDari);
      return;
    }
    setState(() {
      _errorDari = null;
      _step = _SendStep.review;
    });
  }

  Future<void> _confirmAndSend() async {
    final bioOk = await NativeSecurityBridge.instance.authenticateBiometric(
      'تأیید ارسال پول در پی‌بانک',
    );
    if (!bioOk || !mounted) return;
    await NativeSecurityBridge.instance.triggerHaptic('success');

    final refNum = (DateTime.now().millisecondsSinceEpoch % 900000) + 100000;
    _receiptReference = 'PB-$refNum';
    widget.onSubmitted(
      _amountNum,
      _recipientName,
      _recipientHandle,
      _memoCtrl.text.trim(),
    );

    setState(() {
      _step = _SendStep.receipt;
      _isTransferUndone = false;
      _undoSecondsLeft = 10;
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

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: switch (_step) {
            _SendStep.recipient => _buildRecipientStep(p),
            _SendStep.amount || _SendStep.review || _SendStep.receipt => LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: IntrinsicHeight(
                        child: switch (_step) {
                          _SendStep.amount => _buildAmountStep(p),
                          _SendStep.review => _buildReviewStep(p),
                          _ => _buildReceiptStep(p),
                        },
                      ),
                    ),
                  );
                },
              ),
          },
        ),
      ),
    );
  }

  Widget _buildRecipientStep(PBankPalette p) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final smart = _resolveSmartQuery(_searchCtrl.text);
    final pbankMembers = widget.beneficiaries
        .where((BeneficiaryEntity b) => b.isPBankMember)
        .toList()
      ..sort((BeneficiaryEntity a, BeneficiaryEntity b) {
        final t = b.lastInteractionAt.compareTo(a.lastInteractionAt);
        return t != 0 ? t : b.interactionScore.compareTo(a.interactionScore);
      });
    final nonPBankContacts =
        widget.beneficiaries.where((BeneficiaryEntity b) => !b.isPBankMember).toList();

    final filteredMembers = pbankMembers.where((BeneficiaryEntity b) {
      if (q.isEmpty) return true;
      return b.nameDari.toLowerCase().contains(q) ||
          b.phone.contains(q) ||
          (b.username?.toLowerCase().contains(q) ?? false);
    }).toList();

    final topFive = pbankMembers.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. Minimal 3-Zone Top Bar
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            PBankCircleIconButton(
              onTap: () => Navigator.of(context).pop(),
              child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
            ),
            Text(
              'ارسال پول',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: p.textPrimary,
              ),
            ),
            PBankCircleIconButton(
              backgroundColor: _isAddingNew ? p.pistachioFill : p.surface,
              onTap: () => setState(() => _isAddingNew = !_isAddingNew),
              child: Icon(
                _isAddingNew ? Icons.close_rounded : Icons.person_add_alt_1_outlined,
                size: 18,
                color: _isAddingNew ? p.pistachioOnFill : p.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        Expanded(
          child: ListView(
            children: <Widget>[
              if (_isAddingNew) ...<Widget>[
                PBankSurfaceCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'مخاطب جدید',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _newNameCtrl,
                        decoration: InputDecoration(
                          hintText: 'نام و تخلص (مثلاً: حامد شیرزاد)',
                          filled: true,
                          fillColor: p.subtle,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _newPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            hintText: '0799 123 456',
                            filled: true,
                            fillColor: p.subtle,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      PBankPrimaryPillButton(
                        height: 48,
                        usePistachio: true,
                        label: 'ذخیره مخاطب',
                        onPressed: () {
                          final n = _newNameCtrl.text.trim();
                          final ph = _newPhoneCtrl.text.trim();
                          if (n.isNotEmpty && ph.length >= 9) {
                            widget.onAddContact?.call(n, ph);
                            _newNameCtrl.clear();
                            _newPhoneCtrl.clear();
                            setState(() => _isAddingNew = false);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 2. Unified Pill Search Bar + 1-Tap Paste
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: 4),
                    Icon(Icons.search_rounded, size: 18, color: p.textTertiary),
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
                        decoration: const InputDecoration(
                          hintText: 'نام، شماره موبایل یا شناسه...',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_searchCtrl.text.isEmpty)
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () async {
                          final data = await Clipboard.getData('text/plain');
                          if (data?.text?.trim().isNotEmpty ?? false) {
                            setState(() => _searchCtrl.text = data!.text!.trim());
                          }
                        },
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: p.subtle,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(Icons.content_paste_rounded, size: 14, color: p.pistachioInk),
                              const SizedBox(width: 4),
                              Text(
                                'چسباندن',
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
                      )
                    else
                      InkWell(
                        onTap: () => setState(_searchCtrl.clear),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(color: p.subtle, shape: BoxShape.circle),
                          child: Icon(Icons.close_rounded, size: 14, color: p.textPrimary),
                        ),
                      ),
                  ],
                ),
              ),

              if (smart.matched) ...<Widget>[
                const SizedBox(height: 10),
                PBankSurfaceCard(
                  borderRadius: 22,
                  padding: const EdgeInsets.all(14),
                  onTap: () {
                    setState(() {
                      _recipientId = 'smart';
                      _recipientName = smart.suggestedName;
                      _recipientHandle = _searchCtrl.text.trim();
                      _recipientAvatar = null;
                      _step = _SendStep.amount;
                    });
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                smart.displayLabel,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              smart.badge,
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
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.pistachioFill,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'ادامه',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioOnFill,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 3. Frameless Quick-Send Top 5 Row (only when contacts exist)
              if (topFive.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'ارسال سریع',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: p.textSecondary,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _isSelectingFive = !_isSelectingFive),
                      child: Text(
                        _isSelectingFive ? 'ذخیره چینش' : 'چینش',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: p.pistachioInk,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    for (var i = 0; i < topFive.length; i++)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _selectContact(topFive[i]),
                          child: Column(
                            children: <Widget>[
                              PremiumAvatarAura(
                                isPremium: widget.premiumSettings.premiumContactIds
                                    .contains(topFive[i].id),
                                auraColorId: widget.premiumSettings.auraColorId,
                                sizePreset: 'sm',
                                showCornerBlueTick: widget.premiumSettings.premiumContactIds
                                    .contains(topFive[i].id),
                                isOnline: topFive[i].isOnline,
                                showOnlineDot: widget.wallet.isPremium,
                                cutoutBackgroundColor: p.canvas,
                                child: RefContactCharacterAvatar(
                                  index: i,
                                  photoAsset: topFive[i].avatarAsset,
                                  fallbackName: topFive[i].nameDari,
                                  size: 46,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                topFive[i].nameDari.split(' ').first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              const SizedBox(height: 16),

              // 4. Segmented Control (`مخاطبین پی‌بانک` | `دعوت دوستان`)
              if (nonPBankContacts.isNotEmpty) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _contactTab = 0),
                          child: Container(
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _contactTab == 0 ? p.surface : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'پی‌بانک (${AfghanDariFormatters.toDariDigits(pbankMembers.length.toString())})',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _contactTab == 0 ? p.textPrimary : p.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _contactTab = 1),
                          child: Container(
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _contactTab == 1 ? p.surface : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'دعوت (${AfghanDariFormatters.toDariDigits(nonPBankContacts.length.toString())})',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _contactTab == 1 ? p.textPrimary : p.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 5. Contacts List Card
              PBankSurfaceCard(
                borderRadius: 24,
                child: _contactTab == 0
                    ? Column(
                        children: <Widget>[
                          if (filteredMembers.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                              child: Column(
                                children: <Widget>[
                                  Icon(
                                    Icons.person_add_alt_1_outlined,
                                    size: 30,
                                    color: p.pistachioInk,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    pbankMembers.isEmpty
                                        ? 'ارسال فوری به هر شماره موبایل یا نام کاربری'
                                        : 'مخاطبی با این مشخصات پیدا نشد',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    pbankMembers.isEmpty
                                        ? 'شماره موبایل (مثلاً ۰۷۹۹...) یا @نام‌کاربری گیرنده را در نوار جستجوی بالا وارد کنید یا با دکمه بالا مخاطب دائمی بسازید.'
                                        : 'نام، شماره موبایل یا شناسه واردشده را بررسی کنید.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 12.5,
                                      height: 1.55,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                  if (pbankMembers.isEmpty && !_isAddingNew) ...<Widget>[
                                    const SizedBox(height: 14),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(999),
                                      onTap: () => setState(() => _isAddingNew = true),
                                      child: Container(
                                        height: 38,
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        decoration: BoxDecoration(
                                          color: p.pistachioSoft,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(Icons.add_rounded, size: 16, color: p.pistachioInk),
                                            const SizedBox(width: 4),
                                            Text(
                                              'افزودن مخاطب جدید',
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
                                    ),
                                  ],
                                ],
                              ),
                            )
                          else
                            for (var i = 0; i < filteredMembers.length; i++) ...<Widget>[
                              if (i > 0) Divider(height: 1, color: p.border),
                              InkWell(
                                onTap: () {
                                  if (_isSelectingFive) {
                                    widget.onBoostBeneficiaryToFirst?.call(filteredMembers[i].id);
                                  } else {
                                    _selectContact(filteredMembers[i]);
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  child: Row(
                                    children: <Widget>[
                                      PremiumAvatarAura(
                                        isPremium: widget.premiumSettings.premiumContactIds
                                            .contains(filteredMembers[i].id),
                                        auraColorId: widget.premiumSettings.auraColorId,
                                        sizePreset: 'sm',
                                        showCornerBlueTick: false,
                                        isOnline: filteredMembers[i].isOnline,
                                        showOnlineDot: widget.wallet.isPremium,
                                        cutoutBackgroundColor: p.surface,
                                        child: RefContactCharacterAvatar(
                                          index: i,
                                          photoAsset: filteredMembers[i].avatarAsset,
                                          fallbackName: filteredMembers[i].nameDari,
                                          size: 44,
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
                                                    filteredMembers[i].nameDari,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontFamily: 'Vazirmatn',
                                                      fontSize: 15,
                                                      fontWeight: FontWeight.w800,
                                                      color: p.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                if (widget.premiumSettings.premiumContactIds
                                                    .contains(filteredMembers[i].id)) ...<Widget>[
                                                  const SizedBox(width: 5),
                                                  const TelegramVerifiedBadgeSvg(size: 15),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Directionality(
                                              textDirection: TextDirection.ltr,
                                              child: Text(
                                                AfghanDariFormatters.groupDigitsLtr(
                                                  filteredMembers[i].phone,
                                                  persianDigits: true,
                                                ),
                                                style: TextStyle(
                                                  fontFamily: 'Vazirmatn',
                                                  fontSize: 12.5,
                                                  color: p.textSecondary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (_isSelectingFive)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: i == 0 ? p.pistachioSoft : p.subtle,
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            i == 0 ? 'نفر اول ✓' : 'انتقال به اول',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: i == 0 ? p.pistachioInk : p.textPrimary,
                                            ),
                                          ),
                                        )
                                      else
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 20,
                                          color: p.textTertiary,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                        ],
                      )
                    : Column(
                        children: <Widget>[
                          for (var i = 0; i < nonPBankContacts.length; i++) ...<Widget>[
                            if (i > 0) Divider(height: 1, color: p.border),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              child: Row(
                                children: <Widget>[
                                  RefContactCharacterAvatar(
                                    index: i + 5,
                                    photoAsset: nonPBankContacts[i].avatarAsset,
                                    fallbackName: nonPBankContacts[i].nameDari,
                                    size: 44,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          nonPBankContacts[i].nameDari,
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            AfghanDariFormatters.toDariDigits(
                                              nonPBankContacts[i].phone,
                                            ),
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 12.5,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () => setState(
                                      () => _invitedIds.add(nonPBankContacts[i].id),
                                    ),
                                    child: Container(
                                      height: 36,
                                      padding: const EdgeInsets.symmetric(horizontal: 14),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: _invitedIds.contains(nonPBankContacts[i].id)
                                            ? p.pistachioSoft
                                            : p.pistachioFill,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        _invitedIds.contains(nonPBankContacts[i].id)
                                            ? 'دعوت شد ✓'
                                            : 'دعوت (+۱۵ ؋)',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: _invitedIds.contains(nonPBankContacts[i].id)
                                              ? p.pistachioInk
                                              : p.pistachioOnFill,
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
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAmountStep(PBankPalette p) {
    final digitsLen = _amountStr.length;
    final amountFontSize = digitsLen <= 4
        ? 52.0
        : digitsLen <= 6
            ? 44.0
            : 38.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Top Bar
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            PBankCircleIconButton(
              onTap: () => setState(() => _step = _SendStep.recipient),
              child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() => _step = _SendStep.recipient),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                constraints: const BoxConstraints(maxWidth: 230),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    UserAvatarRender(
                      avatarAsset: _recipientAvatar,
                      fallbackName: _recipientName,
                      size: 26,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _recipientName,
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
                    const SizedBox(width: 5),
                    const TelegramVerifiedBadgeSvg(size: 14),
                  ],
                ),
              ),
            ),
            PBankCircleIconButton(
              onTap: () => Navigator.of(context).pop(),
              child: Icon(Icons.close_rounded, size: 18, color: p.textPrimary),
            ),
          ],
        ),

        const Spacer(),

        // Centered Hero Amount Display
        Column(
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  AfghanDariFormatters.formatWebAfn(_amountNum),
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: amountFontSize,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                    height: 1.0,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'افغانی',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: p.pistachioInk,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _amountNum > 0
                  ? '${AfghanDariFormatters.numberToDariWords(_amountNum)} افغانی'
                  : 'مبلغ انتقال را وارد کنید',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  'موجودی: ${AfghanDariFormatters.formatWebAfn(widget.wallet.balanceAfn)} افغانی · ',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12.5,
                    color: p.textSecondary,
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() {
                    _amountStr = widget.wallet.balanceAfn.toString();
                    _errorDari = null;
                  }),
                  child: Text(
                    'کل موجودی',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                ),
              ],
            ),
            if (_errorDari != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _errorDari!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.danger,
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (!_showNoteField)
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => setState(() => _showNoteField = true),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.add_rounded, size: 15, color: p.pistachioInk),
                      const SizedBox(width: 4),
                      Text(
                        'یادداشت',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: TextField(
                  controller: _memoCtrl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'بابت... (اختیاری)',
                    filled: true,
                    fillColor: p.surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(color: p.pistachioInk.withValues(alpha: 0.35)),
                    ),
                  ),
                ),
              ),
          ],
        ),

        const Spacer(),

        // 4 Quick Preset Chips (`۲۰۰`, `۵۰۰`, `۱,۰۰۰`, `۵,۰۰۰`)
        Row(
          children: <Widget>[
            for (var i = 0; i < 4; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Builder(
                  builder: (_) {
                    final preset = const <int>[200, 500, 1000, 5000][i];
                    final active = _amountNum == preset;
                    return GestureDetector(
                      onTap: () => setState(() {
                        _amountStr = preset.toString();
                        _errorDari = null;
                      }),
                      child: Container(
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? p.textPrimary : p.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: active ? null : Border.all(color: p.border),
                        ),
                        child: Text(
                          AfghanDariFormatters.formatWebAfn(preset),
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: active ? p.canvas : p.textSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),

        // Frameless Persian Keypad
        PBankNumericKeypad(
          onDigit: _onDigit,
          onBackspace: _onBackspace,
          leftActionLabel: 'پاک',
          onLeftAction: () => setState(() => _amountStr = '0'),
          usePersianLabels: true,
          frameless: true,
        ),
        const SizedBox(height: 10),

        PBankPrimaryPillButton(
          height: 54,
          usePistachio: true,
          label: 'ادامه',
          onPressed: _amountNum >= 10 ? _advanceToReview : null,
        ),
      ],
    );
  }

  Widget _buildReviewStep(PBankPalette p) {
    final afterBalance = (widget.wallet.balanceAfn - _amountNum).clamp(0, 999999999);
    final senderPhonePreview = AfghanDariFormatters.formatPhoneForReceipt(
      widget.wallet.phone,
      hideForPrivacy: widget.wallet.isPremium && widget.hidePhoneInReceipts,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            PBankCircleIconButton(
              onTap: () => setState(() => _step = _SendStep.amount),
              child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
            ),
            Text(
              'تأیید ارسال پول',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: p.textPrimary,
              ),
            ),
            PBankCircleIconButton(
              onTap: () => Navigator.of(context).pop(),
              child: Icon(Icons.close_rounded, size: 18, color: p.textPrimary),
            ),
          ],
        ),
        const SizedBox(height: 22),

        // Recipient + Amount Hero
        Column(
          children: <Widget>[
            PremiumAvatarAura(
              isPremium: widget.premiumSettings.premiumContactIds.contains(_recipientId),
              auraColorId: widget.premiumSettings.auraColorId,
              sizePreset: 'md',
              cutoutBackgroundColor: p.canvas,
              child: UserAvatarRender(
                avatarAsset: _recipientAvatar,
                fallbackName: _recipientName,
                size: 56,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  _recipientName,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                const TelegramVerifiedBadgeSvg(size: 16),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  AfghanDariFormatters.formatWebAfn(_amountNum),
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 44,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'افغانی',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.pistachioInk,
                  ),
                ),
              ],
            ),
            Text(
              '${AfghanDariFormatters.numberToDariWords(_amountNum)} افغانی',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        // Show anti-impersonation warning ONLY when a lookalike handle is detected
        Builder(
          builder: (_) {
            final cop = CoPFraudShieldEngine.evaluateTransfer(
              typedHandleOrPhone: _recipientHandle,
              amountAfn: _amountNum,
              walletBalanceAfn: widget.wallet.balanceAfn,
              trustedContacts: widget.beneficiaries
                  .map((BeneficiaryEntity b) => (b.nameDari, b.username ?? '', b.phone))
                  .toList(),
            );
            if (!cop.hasLookalikeWarning) {
              return const SizedBox.shrink();
            }
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: p.dangerRed.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.dangerRed),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.warning_amber_rounded, size: 18, color: p.dangerRed),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cop.assuranceLabelDari,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: p.dangerRed,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),

        // Architectural Details Card
        PBankSurfaceCard(
          borderRadius: 24,
          child: Column(
            children: <Widget>[
              _detailRow(p, 'کارمزد', '۰ افغانی (رایگان)', greenValue: true),
              Divider(height: 1, color: p.border),
              _detailRow(p, 'بررسی امنیتی حساب', 'تأییدشده ✓', greenValue: true),
              Divider(height: 1, color: p.border),
              _detailRow(
                p,
                'موجودی پس از ارسال',
                '${AfghanDariFormatters.formatWebAfn(afterBalance)} افغانی',
              ),
              Divider(height: 1, color: p.border),
              _detailRow(p, 'شماره شما در رسید', senderPhonePreview, ltrValue: true),
              if (_memoCtrl.text.trim().isNotEmpty) ...<Widget>[
                Divider(height: 1, color: p.border),
                _detailRow(p, 'یادداشت', _memoCtrl.text.trim()),
              ],
            ],
          ),
        ),

        const Spacer(),

        PBankPrimaryPillButton(
          height: 56,
          usePistachio: true,
          icon: Icons.verified_user_outlined,
          label: 'تأیید و ارسال ${AfghanDariFormatters.formatWebAfn(_amountNum)} افغانی',
          onPressed: _confirmAndSend,
        ),
        const SizedBox(height: 10),
        Text(
          'تا ۱۰ ثانیه پس از ارسال امکان لغو رایگان دارید.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: p.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildReceiptStep(PBankPalette p) {
    if (_isTransferUndone) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Spacer(),
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: p.pistachioSoft, shape: BoxShape.circle),
              child: Icon(Icons.undo_rounded, size: 34, color: p.pistachioInk),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'انتقال لغو شد',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '+${AfghanDariFormatters.formatWebAfn(_amountNum)} افغانی',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: p.pistachioInk,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'مبلغ کامل فوراً به موجودی حساب شما بازگردانده شد.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 14,
              color: p.textSecondary,
            ),
          ),
          const Spacer(),
          PBankPrimaryPillButton(
            height: 54,
            usePistachio: true,
            label: 'بازگشت به خانه',
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 10),
          PBankPrimaryPillButton(
            height: 48,
            usePistachio: false,
            label: 'ویرایش مبلغ و ارسال دوباره',
            onPressed: () => setState(() {
              _isTransferUndone = false;
              _step = _SendStep.amount;
            }),
          ),
        ],
      );
    }

    final senderPhonePreview = AfghanDariFormatters.formatPhoneForReceipt(
      widget.wallet.phone,
      hideForPrivacy: widget.wallet.isPremium && widget.hidePhoneInReceipts,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Spacer(),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: p.pistachioFill, shape: BoxShape.circle),
            child: Icon(Icons.check_rounded, size: 34, color: p.pistachioOnFill),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'ارسال شد',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: p.pistachioInk,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text(
              AfghanDariFormatters.formatWebAfn(_amountNum),
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 42,
                fontWeight: FontWeight.w900,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'افغانی',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
        Text(
          'به حساب $_recipientName نشست.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 16),

        if (_undoSecondsLeft > 0) ...<Widget>[
          PBankPlatinumCard(
            borderRadius: 20,
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'لغو رایگان انتقال',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            '${AfghanDariFormatters.toDariDigits(_undoSecondsLeft.toString())} ثانیه فرصت باقی‌مانده',
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              color: Color(0xFFA8E66B),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: 38,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            _undoTimer?.cancel();
                            widget.onUndoSubmittedTx?.call(_receiptReference);
                            setState(() {
                              _undoSecondsLeft = 0;
                              _isTransferUndone = true;
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFA3E063),
                            foregroundColor: const Color(0xFF0E2412),
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.undo_rounded, size: 15),
                          label: const Text(
                            'لغو فوری',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                LinearProgressIndicator(
                  value: _undoSecondsLeft / 10.0,
                  minHeight: 3,
                  backgroundColor: Colors.white12,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFA8E66B)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        PBankSurfaceCard(
          borderRadius: 24,
          child: Column(
            children: <Widget>[
              _detailRow(p, 'گیرنده', _recipientName),
              Divider(height: 1, color: p.border),
              _detailRow(p, 'کارمزد', '۰ افغانی', greenValue: true),
              Divider(height: 1, color: p.border),
              _detailRow(p, 'شماره فرستنده', senderPhonePreview, ltrValue: true),
              Divider(height: 1, color: p.border),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: _receiptReference));
                  setState(() => _copiedRef = true);
                },
                child: _detailRow(
                  p,
                  'کد پیگیری',
                  _copiedRef ? '$_receiptReference ✓' : _receiptReference,
                  ltrValue: true,
                  greenValue: _copiedRef,
                ),
              ),
            ],
          ),
        ),

        const Spacer(),
        PBankPrimaryPillButton(
          height: 54,
          usePistachio: true,
          label: 'بازگشت به خانه',
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 10),
        PBankPrimaryPillButton(
          height: 48,
          usePistachio: false,
          icon: _copiedShare ? Icons.check_rounded : Icons.share_outlined,
          label: _copiedShare ? 'رسید کپی شد' : 'اشتراک‌گذاری رسید',
          onPressed: () {
            Clipboard.setData(
              ClipboardData(
                text:
                    'رسید رسمی پی‌بانک | مبلغ: ${AfghanDariFormatters.formatWebAfn(_amountNum)} افغانی | گیرنده: $_recipientName | کد پیگیری: $_receiptReference',
              ),
            );
            setState(() => _copiedShare = true);
          },
        ),
      ],
    );
  }

  Widget _detailRow(
    PBankPalette p,
    String label,
    String value, {
    bool greenValue = false,
    bool ltrValue = false,
  }) {
    final val = Text(
      value,
      style: TextStyle(
        fontFamily: ltrValue ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 13.5,
        fontWeight: FontWeight.w800,
        color: greenValue ? p.pistachioInk : p.textPrimary,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13.5, color: p.textSecondary),
          ),
          ltrValue ? Directionality(textDirection: TextDirection.ltr, child: val) : val,
        ],
      ),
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
    Clipboard.setData(ClipboardData(text: value));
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
                      const SizedBox(height: 14),
                      TextField(
                        controller: ctrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (_) => setModalState(() {}),
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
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
                                  height: 38,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: draftAmt == preset ? p.textPrimary : p.subtle,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    AfghanDariFormatters.formatWebAfn(preset),
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: draftAmt == preset ? p.canvas : p.textSecondary,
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

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Top 3-Zone Header (`دریافت` | `افزایش موجودی` | `اسکن`)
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
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isScanner ? Colors.white10 : p.subtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            _modeTabPill(
                              p: p,
                              id: 'qr',
                              label: 'دریافت',
                              isScannerTheme: isScanner,
                            ),
                            _modeTabPill(
                              p: p,
                              id: 'topup',
                              label: 'افزایش موجودی',
                              isScannerTheme: isScanner,
                            ),
                            _modeTabPill(
                              p: p,
                              id: 'scanner',
                              label: 'اسکن',
                              isScannerTheme: isScanner,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!isScanner)
                    PBankCircleIconButton(
                      onTap: () => _copy('link', _shareUrl),
                      child: Icon(
                        _copiedField == 'link' ? Icons.check_rounded : Icons.share_outlined,
                        size: 18,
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

  Widget _modeTabPill({
    required PBankPalette p,
    required String id,
    required String label,
    required bool isScannerTheme,
  }) {
    final active = _mode == id;
    final bg = active
        ? (isScannerTheme ? const Color(0xFFA8E66B) : p.surface)
        : Colors.transparent;
    final fg = active
        ? (isScannerTheme ? const Color(0xFF0B1F0E) : p.textPrimary)
        : (isScannerTheme ? const Color(0xFF9EA9A1) : p.textSecondary);
    return GestureDetector(
      onTap: () => setState(() => _mode = id),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: fg,
          ),
        ),
      ),
    );
  }

  Widget _buildQrBody(PBankPalette p) {
    return ListView(
      children: <Widget>[
        PBankSurfaceCard(
          borderRadius: 28,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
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
                  size: 46,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    widget.wallet.fullNameDari,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                  if (widget.wallet.isKycVerified) ...<Widget>[
                    const SizedBox(width: 6),
                    const TelegramVerifiedBadgeSvg(size: 16),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              InkWell(
                onTap: () => _copy('user', '@$_cleanUsername'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '@$_cleanUsername',
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _copiedField == 'user' ? Icons.check_rounded : Icons.copy_rounded,
                      size: 13,
                      color: _copiedField == 'user' ? p.pistachioInk : p.textTertiary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              PBankQrCodeGraphic(payload: _qrPayload, size: 196),
              const SizedBox(height: 14),
              if (_requestedAmountAfn == 0)
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _openSetAmountSheet,
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.add_rounded, size: 16, color: p.pistachioInk),
                        const SizedBox(width: 6),
                        Text(
                          'تعیین مبلغ مشخص',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Column(
                  children: <Widget>[
                    Text(
                      '${AfghanDariFormatters.formatWebAfn(_requestedAmountAfn)} افغانی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      '${AfghanDariFormatters.numberToDariWords(_requestedAmountAfn)} افغانی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        GestureDetector(
                          onTap: _openSetAmountSheet,
                          child: Text(
                            'تغییر مبلغ',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: p.pistachioInk,
                            ),
                          ),
                        ),
                        Text('  |  ', style: TextStyle(color: p.textTertiary)),
                        GestureDetector(
                          onTap: () => setState(() {
                            _requestedAmountAfn = 0;
                            _splitFriendsCount = 1;
                          }),
                          child: Text(
                            'حذف مبلغ',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      children: <int>[1, 2, 3, 4].map((int n) {
                        final active = _splitFriendsCount == n;
                        final shares = CashflowRunwayPredictor.splitExactAfn(
                          totalAfn: _requestedAmountAfn,
                          participants: n,
                        );
                        final label = n == 1
                            ? 'تکی'
                            : 'تقسیم ${AfghanDariFormatters.toPersianDigits('$n')} نفر (${AfghanDariFormatters.formatWebAfn(shares.first)} ؋)';
                        return GestureDetector(
                          onTap: () => setState(() => _splitFriendsCount = n),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: active ? p.pistachioSoft : p.subtle,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11,
                                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                                color: active ? p.pistachioInk : p.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2-Row Account Details Card
        PBankSurfaceCard(
          borderRadius: 22,
          child: Column(
            children: <Widget>[
              InkWell(
                onTap: () => _copy('iban', widget.wallet.afghanIban),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'شماره حساب (IBAN)',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  widget.wallet.afghanIban,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'JetBrainsMono',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              _copiedField == 'iban' ? Icons.check_rounded : Icons.copy_rounded,
                              size: 15,
                              color: _copiedField == 'iban' ? p.pistachioInk : p.textTertiary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: p.border),
              InkWell(
                onTap: () => _copy('phone', widget.wallet.phone),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'شماره موبایل',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              AfghanDariFormatters.toDariDigits(widget.wallet.phone),
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            _copiedField == 'phone' ? Icons.check_rounded : Icons.copy_rounded,
                            size: 15,
                            color: _copiedField == 'phone' ? p.pistachioInk : p.textTertiary,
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
        const SizedBox(height: 14),

        PBankPrimaryPillButton(
          height: 52,
          usePistachio: true,
          icon: _copiedField == 'link' ? Icons.check_rounded : Icons.share_outlined,
          label: _copiedField == 'link' ? 'لینک دریافت کپی شد' : 'اشتراک‌گذاری لینک دریافت',
          onPressed: () => _copy('link', _shareUrl),
        ),
        const SizedBox(height: 10),
        PBankPrimaryPillButton(
          height: 48,
          usePistachio: false,
          icon: Icons.add_card_rounded,
          label: 'افزایش موجودی با کارت بانکی (AfPay)',
          onPressed: () => setState(() => _mode = 'topup'),
        ),
      ],
    );
  }

  Widget _buildTopUpBody(PBankPalette p) {
    final topUpAmt =
        int.tryParse(AfghanDariFormatters.toEnglishDigits(_topUpAmtCtrl.text.trim())) ?? 0;

    return ListView(
      children: <Widget>[
        PBankSurfaceCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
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
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'کارمزد: ۰ افغانی',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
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
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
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
              const SizedBox(height: 14),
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
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: topUpAmt == preset ? p.textPrimary : p.subtle,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            AfghanDariFormatters.formatWebAfn(preset),
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: topUpAmt == preset ? p.canvas : p.textSecondary,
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
                  fontWeight: FontWeight.w800,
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
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: p.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: '9704 •••• •••• •••• (اختیاری در انتقال مستقیم)',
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
                      () => _topUpError = 'شماره کارت AfPay معتبر وارد کنید یا کادر را خالی بگذارید.',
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
                          fontWeight: FontWeight.w900,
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
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Colors.white12),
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
                                () => _scanFeedback = 'لینک پرداخت را وارد کنید یا در کلیپ‌بورد کپی نمایید.',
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
                              fontWeight: FontWeight.w900,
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
